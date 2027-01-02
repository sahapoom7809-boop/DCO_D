extends RefCounted

# Keep old grid addresses and guard indices for saves predating these districts.
var expanded=true
var streets=[]
var cleared=[]
var discovered=[]
var alerted=[]
const NEW_PEOPLE=["มินตรา","ภาคิน","ดารา"]

func save():
	return {"expanded":expanded,"cleared":cleared,"discovered":discovered,"active65":active,"alert65":alerted,"safe65":safe_until}

func valid(d):
	if not d is Dictionary or not d.get("expanded") is bool: return false
	if not d.get("cleared") is Array: return false
	var safe=d.get("safe65",{})
	if not safe is Dictionary or safe.size()>512: return false
	for p in safe:
		if not p is Vector2 or not p.is_finite() or not safe[p] is int or safe[p]<0 or p not in d.get("cleared",[]): return false
	for key in ["cleared","discovered","active65","alert65"]:
		var a=d.get(key,[] if key.ends_with("65") else null)
		if not a is Array or a.size()>(512 if key=="cleared" else 18): return false
		for p in a:
			if not p is Vector2 or not p.is_finite() or a.count(p)>1: return false
	for p in d.get("active65",[]):
		if p in d.cleared: return false
	for p in d.get("alert65",[]):
		if p not in d.get("active65",[]): return false
	return true

func extend(w):
	if not expanded: return
	# Stagger the frontages along independent side roads off the arterial streets.
	var roads=[
		[Vector2(80,-166),Vector2(102,-158),Vector2(122,-159),Vector2(148,-171)],
		[Vector2(156,30),Vector2(166,53),Vector2(187,72),Vector2(211,74)],
		[Vector2(-37,186),Vector2(-58,177),Vector2(-80,188),Vector2(-103,186)],
		[Vector2(-236,-30),Vector2(-231,-54),Vector2(-212,-73),Vector2(-185,-82)]]
	roads.append_array([
		[Vector2(40,-226),Vector2(53,-246),Vector2(78,-246),Vector2(99,-242)],
		[Vector2(236,10),Vector2(252,29),Vector2(275,35),Vector2(295,31)],
		[Vector2(40,226),Vector2(50,249),Vector2(72,245),Vector2(94,242)],
		[Vector2(-236,-10),Vector2(-256,-15),Vector2(-278,-22),Vector2(-300,-18)]])
	for branch in roads.size():
		var n=branch%4
		var path=roads[branch]
		w.make_road(path,false)
		for j in range(1,path.size()):
			for side in [-1,1]:
				var site=path[j]+Vector2(0,side*(12+j))
				var kind=0 if side<0 else [2,6,0][j-1]
				if site.length()>w.shore(site.angle())-13 or not w.city.vacant(w,site,7 if kind==6 else 6): continue
				# Reserve one address per approach road independently of the town floor list.
				if j==1:
					var x=330 if side==(1 if branch%2==0 else -1) else 354
					var upstairs=Vector2(x if branch<4 else -x,[224,268,-224,-268][n])
					w.city.build(w,site,kind,n,true,2,upstairs)
				else: w.city.build(w,site,kind,n,true)
				streets.append(site)
				var entry=site+Vector2(0,w.city.FORM[kind][1]+1)
				var lane=site+Vector2(9,0)
				if side<0: w.make_road([entry,path[j]],false)
				else: w.make_road([entry,Vector2(lane.x,entry.y),lane,Vector2(lane.x,path[j].y),path[j]],false)

func newcomers(w):
	if not expanded: return
	for j in NEW_PEOPLE.size():
		var b=w.people[j+1].duplicate(true)
		var used=w.people.map(func(person):return person.face)
		b.face=range(24).filter(func(i):return i not in used).back()
		b.height=w.tailor.cast.SHAPE[b.face][0]
		b.name=NEW_PEOPLE[j]
		b.job=[1,4,2][j]
		b.roll=(w.run_seed+157*j)%997
		b.erase("origin_id")
		preload("res://character79.gd").reconcile(b,false)
		w.people.append(b)
		var p=w.city.HUBS[j]+Vector2(0,10)
		for site in streets:
			if w.city.buildings[site].district==j and w.city.buildings[site].kind==6:
				p=site+Vector2(0,7)
				break
		var spot=w.free_place(p)
		w.add_guard(spot if spot!=null else p,b.name)

# Use one nest per address, shared by all floors. Keep the first infection
# locations of older saves, then use the entire residential map each dawn.
var homes={}
var active=[]
var safe_until={}
var last_day=0

func catalogue(w):
	homes.clear()
	for p in w.roofs:
		if w.residential(p): homes[p]=p+Vector2.DOWN*2
	for p in w.city.buildings:
		var b=w.city.buildings[p]
		if p not in w.city.landmarks and b.kind in [0,1,2,7]:
			homes[p]=p+Vector2(0,b.z-1)

func infect(w,p):
	if not homes.has(p) or p in active or p in w.tenure.nests: return false
	active.append(p)
	cleared.erase(p)
	safe_until.erase(p)
	w.tenure.build_nest(w,p,homes[p])
	return true

func clean(w,p):
	active.erase(p)
	alerted.erase(p)
	if p not in cleared: cleared.append(p)
	safe_until[p]=w.defense.day+3

func eligible(w,p):
	return homes.has(p) and p not in active and w.defense.day>=safe_until.get(p,0) and not w.daily.buffer(w,p) and w.city.surface(w.player).distance_to(p)>14.

func spread(w,initial=false):
	var day=w.defense.day
	if not initial and day<=last_day: return
	last_day=day
	if day<4: return
	var pool=homes.keys().filter(func(p):return eligible(w,p))
	var rng=RandomNumberGenerator.new()
	rng.seed=int(w.run_seed)*7919+day*313
	var count=2 if active.is_empty() else mini(1+int(day/5),4)
	var added=0
	var sources=active.duplicate()
	while not pool.is_empty() and added<count and active.size()<18:
		var p=null if initial else w.climate.neighbour(pool,sources)
		if p==null: p=pool[rng.randi_range(0,pool.size()-1)]
		pool.erase(p)
		if infect(w,p): added+=1
	if not initial and added>0:
		w.bonds.news(w,"วันที่ %d • พบการติดเชื้อใหม่ %d หลัง • รวม %d หลัง"%[day,added,active.size()])

func populate(w,data):
	catalogue(w)
	cleared=data.get("cleared",[]).duplicate()
	discovered=data.get("discovered",[]).duplicate()
	last_day=w.defense.day
	if last_day<4: return
	if data.has("active65"):
		safe_until=data.get("safe65",{}).duplicate()
		for p in data.active65: infect(w,p)
		for p in data.get("alert65",[]):
			if p in active: alerted.append(p)
		return
	if data.is_empty():
		spread(w,true)
		return
	for p in cleared: safe_until[p]=last_day+3
	var selected={}
	for site in streets+w.city.buildings.keys():
		var b=w.city.buildings[site]
		if site in w.city.landmarks or b.kind not in [0,1,2] or b.height!=1 or b.district in selected: continue
		if w.SITES.any(func(p):return site.distance_to(p)<36.): continue
		selected[b.district]=true
		if site not in cleared: infect(w,site)

func tick(w):
	if w.driving or w.city.upstairs(w.player): return
	w.coastlands.visit(w,w.city.room(w.player))
	for p in w.SITES+w.city.avenues.camps:
		if p not in discovered and w.player.distance_to(p)<(16. if p in w.SITES else 11.):
			discovered.append(p)
			w.bonds.news(w,"พบ "+(w.shelters[p] if p in w.SITES else w.city.avenues.GROUPS[w.city.avenues.camps.find(p)]))
	for p in w.tenure.nests:
		if p in w.forts or p in alerted or w.player.distance_to(p)>11.: continue
		if w.daily.buffer(w,p): continue
		var count=mini(12,6+int(w.defense.day/3))
		if w.enemies.size()+count>128: continue
		var placed=0
		for i in count*3:
			var q=w.free_place(p+Vector2.from_angle(2.4*i)*(1.6 if i<4 else 4.))
			if q==null or q.distance_to(w.player)<2.2 or w.daily.buffer(w,q): continue
			w.spawn(q,0,3 if placed==0 else -1,true)
			placed+=1
			if placed>=count: break
		if placed==0: continue
		alerted.append(p)
		w.notice="บ้านติดเชื้อ • ระวังปากหวีด ทุบหรือยิงรังให้พัง"
		w.notice_time=5.
