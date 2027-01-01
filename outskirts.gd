extends RefCounted

# Keep old grid addresses and guard indices for saves predating these districts.
var expanded=true
var streets=[]
var cleared=[]
var discovered=[]
var alerted=[]
const NEW_PEOPLE=["มินตรา","ภาคิน","ดารา"]

func save():
	return {"expanded":expanded,"cleared":cleared,"discovered":discovered}

func valid(d):
	if not d is Dictionary or not d.get("expanded") is bool: return false
	for key in ["cleared","discovered"]:
		var a=d.get(key)
		if not a is Array or a.size()>16: return false
		for p in a:
			if not p is Vector2 or not p.is_finite() or a.count(p)>1: return false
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
				w.city.build(w,site,kind,n,true)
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
		w.people.append(b)
		var p=w.city.HUBS[j]+Vector2(0,10)
		for site in streets:
			if w.city.buildings[site].district==j and w.city.buildings[site].kind==6:
				p=site+Vector2(0,7)
				break
		var spot=w.free_place(p)
		w.add_guard(spot if spot!=null else p,b.name)

func populate(w,data):
	cleared=data.get("cleared",[])
	discovered=data.get("discovered",[])
	var selected={}
	for site in streets+w.city.buildings.keys():
		var b=w.city.buildings[site]
		if site in w.city.landmarks or b.kind not in [0,1,2] or b.height!=1 or b.district in selected: continue
		if w.SITES.any(func(p):return site.distance_to(p)<36.): continue
		selected[b.district]=true
		if site not in cleared: w.tenure.build_nest(w,site,site+Vector2(0,b.z-1))

func tick(w):
	if w.driving or w.city.upstairs(w.player): return
	w.coastlands.visit(w,w.city.room(w.player))
	for p in w.SITES+w.city.avenues.camps:
		if p not in discovered and w.player.distance_to(p)<(16. if p in w.SITES else 11.):
			discovered.append(p)
			w.bonds.news(w,"พบ "+(w.shelters[p] if p in w.SITES else w.city.avenues.GROUPS[w.city.avenues.camps.find(p)]))
	for p in w.tenure.nests:
		if p in w.forts or p in alerted or w.player.distance_to(p)>11.: continue
		alerted.append(p)
		w.notice="บ้านติดเชื้อ • กำจัดซอมบี้แล้วทำลายรังใกล้ประตู"
		w.notice_time=5.
		for i in mini(4,1+int(w.defense.day/4)):
			w.spawn(p+Vector2(0,-i))
