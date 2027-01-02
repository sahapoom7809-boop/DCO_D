extends RefCounted

var surveyed = []
var threats = []
var intruders = []
var alarm = false
var cooldown = 0.

func inside(w,site,p):
	return p.distance_squared_to(site)<529. and Geometry2D.is_point_in_polygon(p-site,w.forts[site].outline)

func count(w,site):
	var n = 0
	for e in w.enemies:
		if e.hp>0 and inside(w,site,e.p): n += 1
	return n

func approach_clear(w,site):
	var door = w.gate(site)
	for e in w.enemies:
		if e.hp>0 and e.p.distance_to(door)<5.8 and not inside(w,site,e.p): return false
	return true

func at_table(w,site):
	var q = w.player-site
	return not w.driving and q.y>-.7 and q.y<1.46 and absf(q.x)<1.52 and w.clear_line(w.player,site)

func prepare(w,site):
	if site in surveyed or site==w.camp: return
	var f = w.forts[site]
	var need = mini(f.slots-1,w.defense.day)-count(w,site)
	# Keep the entrance clear, with one occupant in the house and others in the yard.
	var points = [Vector2(1,0),Vector2(-3,2),Vector2(3,-2),Vector2(-3,-3),Vector2(4,3)]
	for i in 42:
		points.append(Vector2.from_angle(i*2.4)*(2.+float(i%5)*.87))
	for v in points:
		if need<=0: break
		var p = (site+v).round()
		if p.distance_to(w.player)<2.9 or p.distance_to(w.gate(site))<3. or not inside(w,site,p): continue
		if not w.floor_clear(p) or w.occupied_by_actor(p,null): continue
		if w.nav.get_point_path(Vector2i(site),Vector2i(p)).is_empty(): continue
		var n = w.enemies.size()
		w.spawn(p)
		if w.enemies.size()>n: need -= 1
	if need<=0: surveyed.append(site)

func near_wall(w,p,limit):
	if p.distance_squared_to(w.camp)>pow(23.+limit,2): return false
	var polygon=w.forts[w.camp].outline
	var q=p-w.camp
	for i in polygon.size():
		if Geometry2D.get_closest_point_to_segment(q,polygon[i-1],polygon[i]).distance_squared_to(q)<=limit*limit: return true
	return false

# Rebuild from live threats, so a dead target never holds a post.
var posts={}
var sectors=[0,0,0,0]
const DIRECTIONS=["เหนือ","ตะวันออก","ใต้","ตะวันตก"]

func sector(delta):
	if absf(delta.x)>absf(delta.y): return 1 if delta.x>0 else 3
	return 2 if delta.y>0 else 0

func deploy(w):
	posts.clear()
	sectors.fill(0)
	var waiting=[]
	for e in threats:
		if e.hp>0:
			sectors[sector(e.p-w.camp)]+=1
			waiting.append(e)
	if waiting.is_empty() or not intruders.is_empty(): return
	var available=w.members().filter(func(g):return g.order=="base" and w.supply.on_site(w,g) and not g.life.has("trip") and not g.get("tower",false) and not w.recovery_team.coma(g))
	var assigned=[0,0,0,0]
	var covered=[]
	while not available.is_empty():
		var score=INF
		var guard=null
		var foe=null
		for e in waiting:
			var side=sector(e.p-w.camp)
			var priority=(100. if assigned[side]>0 else 0.)+50.*assigned[side]/sectors[side]+e.p.distance_to(w.camp)
			if e.get("variant",0)==3: priority-=4.
			for g in available:
				var cost=priority+g.p.distance_to(e.p)+12.*int(e in covered)+30.*int(not w.supply.ready(w,g))
				if cost<score:
					score=cost
					guard=g
					foe=e
		posts[guard.id]=foe
		covered.append(foe)
		available.erase(guard)
		assigned[sector(foe.p-w.camp)]+=1

func report():
	var labels=PackedStringArray()
	if not intruders.is_empty(): labels.append("ในฐาน %d"%intruders.size())
	for i in 4:
		if sectors[i]>0: labels.append(DIRECTIONS[i]+" %d"%sectors[i])
	return " • ".join(labels)

func tick(w,dt):
	w.outskirts.tick(w)
	for site in w.forts:
		if w.player.distance_squared_to(site)<400. and site not in surveyed: prepare(w,site)
	cooldown -= dt
	if cooldown>0.: return
	cooldown = .18
	threats.clear()
	intruders.clear()
	alarm = false
	posts.clear()
	sectors.fill(0)
	if w.camp==w.HOME: return
	for e in w.enemies:
		if e.hp<=0: continue
		if inside(w,w.camp,e.p): intruders.append(e)
		elif near_wall(w,e.p,7.) or e in w.defense.horde: threats.append(e)
	deploy(w)
	alarm = not intruders.is_empty() or not threats.is_empty() or w.defense.countdown>=0.

func called(w,g):
	if not g.joined or w.camp==w.HOME or g.p.distance_to(w.camp)>24.: return false
	if not alarm:
		if g.order!="base" or not w.patrol.can_shoot(g) or not inside(w,w.camp,g.p): return false
		var reach=14.+.4*w.rank_of(g.life.shots)+.75*w.skills.effect(0,0,g)+(4. if 2 in w.daily.addons(w) else 0.)
		return w.enemies.any(func(e):return e.hp>0 and e.p.distance_squared_to(g.p)<=reach*reach and w.daily.shot(w,g.p,e.p))
	return g.order=="base" or (g.order in ["follow","wait","scout"] and inside(w,w.camp,g.p))

func respond(w,g,dt):
	if g.life.job>=0: w.end_shift(g)
	if g.ammo==0 and w.supply.automatic and not w.patrol.melee(g): w.supply.issue(w,g)
	var target = null
	var best = INF
	for e in intruders:
		if e.hp>0 and e.p.distance_squared_to(g.p)<best:
			best = e.p.distance_squared_to(g.p)
			target = e.p
	var door = w.gate(w.camp)
	if target==null and w.patrol.can_shoot(g):
		var enemy=null
		for e in threats:
			if e.hp>0 and g.p.distance_squared_to(e.p)<best:
				best=g.p.distance_squared_to(e.p)
				enemy=e
		var assigned=posts.get(g.id)
		if assigned!=null and assigned.hp>0: enemy=assigned
		if enemy!=null:
			g.cover_time=g.get("cover_time",0.)-dt
			if g.get("cover_enemy")!=enemy.p.round() or g.cover_time<=0.:
				g.cover_time=1.
				g.cover_enemy=enemy.p.round()
				g.erase("cover_at")
				var reserved=[]
				for peer in w.members():
					if peer!=g and posts.has(peer.id) and peer.has("cover_at"): reserved.append(peer.cover_at)
				for radius in [3.,5.,8.,11.,13.]:
					for angle in [0.,.35,-.35,.72,-.72,1.12,-1.12]:
						var at=(enemy.p+enemy.p.direction_to(w.camp).rotated(angle)*radius).round()
						if at in reserved: continue
						if inside(w,w.camp,at) and w.floor_clear(at) and not w.occupied_by_actor(at,g.body) and w.daily.shot(w,at,enemy.p):
							g.cover_at=at
							break
					if g.has("cover_at"): break
			target=g.get("cover_at")
	if target==null:
		var lane = [0.,-1.,1.][g.id%3]
		target = door+Vector2(lane,-1.6-floorf(g.id/3.)*1.2)
		if not w.floor_clear(target): target = door+Vector2.UP*2.
	g.task = "คุ้มกันแนวรั้ว" if intruders.is_empty() and best<INF else "สกัดในฐาน" if best<INF else "ตั้งรับที่ประตู"
	w.combat_pose(g.body,w.patrol.can_shoot(g),dt)
	if w.townsfolk.travel(w,g,target,dt,4.45,.68):
		g.body.rotation.y = PI
	return true

func house(w,i):
	var site = w.SITES[i]
	i=w.rooms.style(i)
	var f = w.forts[site]
	var tone = w.rooms.ROOF[i]
	var roof = Node3D.new()
	w.add_child(roof)
	roof.position = w.pos(site)
	f.roof = roof
	var width = f.width
	var rise = [.68,.35,.22,.19,.87,.32][i]
	for side in [-1,1]:
		var slope = -side*atan2(rise,2.34)
		var plate = w.block(roof,Vector3(0,2.21+rise*.5,side*1.17),Vector3(width*2+.67,.12,sqrt(2.34*2.34+rise*rise)),tone)
		plate.rotation.x = -slope
		for rib in range(-width*3,width*3+1):
			w.block(plate,Vector3(rib*.33,.073,0),Vector3(.035,.034,2.37),"3e4540")
		w.block(roof,Vector3(0,2.17,side*2.34),Vector3(width*2+.73,.19,.1),"373934")
	w.block(roof,Vector3(0,2.24+rise,0),Vector3(width*2+.74,.12,.24),"484841")
	w.block(roof,Vector3(-1.19,2.82,-.78),Vector3(.4,1.13,.49),"53544b")
	w.block(roof,Vector3(-1.19,3.4,-.78),Vector3(.52,.12,.6),"333536")
	for z in 15:
		w.prop(w.pos(site+Vector2(0,(z-7)*.26),.058),Vector3(width*2.,.059,.252),"84694f" if z%3 else "806247")
	# Wall fittings stay within the depth of the rear wall.
	var board = w.block(w,w.pos(site+Vector2(.36,-1.86),1.53),Vector3(1.59,.91,.05),"533d2b")
	w.block(board,Vector3(0,0,.04),Vector3(1.53,.83,.02),"33483e")
	for j in 6:
		var sheet = w.block(board,Vector3(-.599+j*.238,.11*sin(j*3.7),.065),Vector3(.205,.34+.09*sin(j),.012),"d7c593" if j%2 else "c7cdc4")
		sheet.rotation.z=.12*sin(i+j*1.31)
		w.block(sheet,Vector3(0,.11,.02),Vector3(.03,.03,.025),"bf5037")
	for side in [-1,1]:
		if width<3: continue
		var cabinet = w.block(w,w.pos(site+Vector2((width-.58)*side,-1.76),.93),Vector3(.74,1.74,.39),tone)
		for h in [-.39,.39]:
			w.block(cabinet,Vector3(0,h,.21),Vector3(.68,.74,.04),"474e44" if i%2 else "5b635a")
			w.block(cabinet,Vector3(.22*side,h,.255),Vector3(.04,.16,.045),"d0b275")
			for n in 3:
				w.block(cabinet,Vector3(0,h+.18+n*.055,.24),Vector3(.35,.018,.012),"252d2c")
	var desk = Node3D.new()
	w.add_child(desk)
	desk.position = w.pos(site+Vector2.UP)
	f.desk = desk
	w.grid.set_point_solid(Vector2i(site+Vector2.UP))
	w.block(desk,Vector3(0,.88,0),Vector3(1.32,.1,.79),"855231")
	for x in [-.51,.51]:
		w.block(desk,Vector3(x,.48,0),Vector3(.145,.79,.68),"38423e")
		w.block(desk,Vector3(x,.83,0),Vector3(.23,.09,.83),"9c874d")
	w.block(desk,Vector3(-.12,.94,.03),Vector3(.78,.02,.57),"e0d8ad").rotation.y=.12
	for j in 4:
		w.block(desk,Vector3(-.32+j*.13,.957,.08*sin(j)),Vector3(.03,.013,.34),"9e593f").rotation.y=j*.55
	w.block(desk,Vector3(.48,1.035,0),Vector3(.34,.21,.34),"273835")
	w.block(desk,Vector3(.49,1.065,.176),Vector3(.21,.065,.012),"89d8b2")
	w.block(desk,Vector3(.59,1.36,-.1),Vector3(.013,.57,.013),"414943")
	w.block(desk,Vector3(-.56,1.25,-.22),Vector3(.041,.65,.041),"655836")
	w.drum(desk,Vector3(-.56,1.53,-.22),.18,.19,"dbab59",.1)

	w.rooms.geometry(w,w.SITES.find(site))
	# Upper wall courses belong to the removable roof, so overhead cutaways stay open.
	roof.position.y+=1.18
	for s in [-1,1]:
		for j in 10:
			var h=rise*(1.-(j+.5)/10.)
			w.block(roof,Vector3(s*width,2.17+h*.5,(j+.5)*.234),Vector3(.14,h+.1,.245),w.rooms.WALL[i])
			w.block(roof,Vector3(s*width,2.17+h*.5,-(j+.5)*.234),Vector3(.14,h+.1,.245),w.rooms.WALL[i])
	# Use the exact same wall plan on both sides of the cutaway seam.
	for run in f.runs77:
		var mid=(run[0]+run[1])*.5
		var length=run[0].distance_to(run[1])+.25
		w.block(roof,Vector3(mid.x,1.47,mid.y),Vector3(length,1.49,.24),w.rooms.WALL[i]).rotation=run[2]
		w.block(roof,Vector3(mid.x,.794,mid.y),Vector3(length,.14,.28),"504638").rotation=run[2]
	for x in [-2,2,6]:
		w.block(roof,Vector3(x,2.145,-2.),Vector3(.31,.38,.31),"504638")
	for section in [[4.,-6.,4.25,.29],[0.,-5.,4.25,.28]]:
		w.block(roof,Vector3(section[0],2.27,section[1]),Vector3(section[2],section[3],.24),w.rooms.WALL[i])
	for x in [-2,2,6]:
		var depth=4. if x>0 else 3.
		var trim=w.block(roof,Vector3(x,2.212,-2.-depth*.5),Vector3(.242,.33,depth+.18),w.rooms.WALL[i])
		trim.rotation.x=.08

func roofs(w):
	for site in w.forts: w.rooms.expose(w,site)

# The post belongs to the threatened side, not to a particular NPC.
func position_guard(w,g,dt):
	var enemy=posts.get(g.id)
	if enemy==null or enemy.hp<=0 or not intruders.is_empty(): return false
	var armed=w.patrol.can_shoot(g)
	var facing=sector(enemy.p-w.camp)
	var key=[facing,armed]
	var seat=g.get("ramp83",{})
	if seat.is_empty() or seat.key!=key or not w.floor_clear(seat.goal):
		var options=[]
		for deck in w.traverse.decks:
			if deck.panel.distance_to(w.camp)<22. and sector(deck.axis)==facing: options.append(deck)
		if facing==2:
			for sign_x in [-1,1]:
				options.append({"panel":w.gate(w.camp)+Vector2(3*sign_x,0),"axis":Vector2.DOWN,"high":false})
		var best=INF
		seat={}
		for deck in options:
			for offset in [0.,-.77,.77]:
				var q=deck.panel-deck.axis*(1.14 if armed else 3.08)+deck.axis.orthogonal()*offset
				if not inside(w,w.camp,q) or not w.floor_clear(q): continue
				var reserved=false
				for peer in w.members():
					if peer==g or not posts.has(peer.id) or not peer.has("ramp83"): continue
					if peer.ramp83.goal.distance_to(q)<.72: reserved=true
				if reserved: continue
				var cost=q.distance_to(enemy.p)+absf(offset)+.05*g.p.distance_to(q)
				if armed and not w.daily.shot(w,q,enemy.p): cost+=12.
				if cost<best:
					best=cost
					seat={"key":key,"goal":q,"deck":deck}
		if seat.is_empty(): return false
		g.ramp83=seat
		g.cover_at=seat.goal
	var d=seat.deck
	g.task="ขึ้นจุดยิง • "+DIRECTIONS[facing] if armed else "รอสกัด • "+DIRECTIONS[facing]
	var arrived=w.townsfolk.travel(w,g,seat.goal,dt,4.45,.32)
	var delta=g.p-d.panel
	var rise=0.
	if armed and absf(delta.dot(d.axis.orthogonal()))<1.1 and delta.dot(d.axis)<0.:
		rise=clampf((delta.dot(d.axis)+2.77)/1.45,0.,1.)*(3.24 if d.high else 1.36)
	g.body.position=w.pos(g.p,rise)
	if arrived:
		g.body.rotation.y=atan2(g.p.x-enemy.p.x,g.p.y-enemy.p.y)
		w.combat_pose(g.body,armed,dt)
	return true
