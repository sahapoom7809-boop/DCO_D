extends RefCounted

var supplies={}
var boundary={}
var limit_radius=0.
var last_camp
var home_addons={}
var yard_nodes=[]
const EXTRA=["ครัวสนาม","แปลงสมุนไพร","จุดสังเกตการณ์","โรงเลื่อย","หอเก็บน้ำ","โรงเย็บผ้า","เต็นท์นอน","เต็นท์พยาบาล"]
const DESC=["อาหาร +2 ต่อรอบ","ยาแก้เชื้อ +1 ต่อรอบ","ระยะยิงยาม +4 ม.","อะไหล่ +3 ต่อรอบ","น้ำ +4 ต่อรอบ","ผ้าพันแผล +2 ต่อรอบ","เตียงนอน +2 • ต้องมีห้องนอน","เตียงรักษา +1 • ต้องมีห้องพยาบาล"]
const COST=[3,4,5,5,3,4,4,6]
const BUNK=6
const MEDICAL=7

func snapshot(w):
	w.relay_online=true
	w.boxes.clear()
	for p in w.caches:
		var c=w.caches[p]
		if c.items.erase("Power cell"): c.items.Parts=2
		c.face.set_meta("origin_z",c.face.position.z)
		supplies[p]=c.duplicate(true)

func refill(w):
	w.searching=null
	w.scavenging.progress.clear()
	for p in supplies:
		var c=supplies[p].duplicate(true)
		if w.caches.has(p) and w.caches[p].has("closed_z"): c.closed_z=w.caches[p].closed_z
		elif c.face.has_meta("origin_z"): c.closed_z=c.face.get_meta("origin_z")
		w.scavenging.pull(c,0.)
		w.caches[p]=c
	for g in w.guards: g.visited.clear()
	w.bonds.news(w,"วันที่ %d • ของตามบ้านเติมใหม่แล้ว"%w.defense.day)

func refresh(w):
	last_camp=w.camp
	limit_radius=0.
	if w.camp==w.HOME: return
	for q in w.forts[w.camp].outline: limit_radius=maxf(limit_radius,q.length()+6.)

func buffer(w,p):
	return w.camp!=w.HOME and (p.distance_squared_to(w.camp)<limit_radius*limit_radius or w.ops.outposts.covers(w,p))

func shot(w,a,b):
	if w.camp==w.HOME or not w.homestead.inside(w,w.camp,a) or w.homestead.inside(w,w.camp,b): return w.clear_line(a,b)
	var n=ceili(a.distance_to(b)*8.)
	for i in range(1,n):
		var q=a.lerp(b,float(i)/n)
		if w.inside_car(q,.01): return false
		if not w.clear_at(q) and boundary.get(Vector2i(q.round()))!=w.camp: return false
	return true

const BONUS_TEXT=["อาหาร +2","ชุดยา +2","อะไหล่ +4","ไรเฟิล +12 นัดจากคลังทหาร","อาหาร +4","อะไหล่ +2 และน้ำ +2","ไรเฟิล +18 นัด ลูกซอง +6 นัด","อะไหล่ +4 อาหาร +2","ชุดยา +2 ยาแก้เชื้อ +1","ลูกซอง +8 อะไหล่ +2","อาหาร +5 น้ำ +3","อะไหล่ +6 ไรเฟิล +8"]
func bonus(w,site):
	return BONUS_TEXT[w.SITES.find(site)]+" / รอบ"

func shortage(w):
	return maxi(0,w.tenure.population(w)-beds(w))

func harvest(w):
	if shortage(w)>0:
		for g in w.members():
			if w.supply.on_site(w,g): g.life.mood=maxf(0.,g.life.mood-2.)
		w.bonds.news(w,"ขาดเตียง %d ที่ • ขวัญคนในฐานลด 2 • เพิ่มเต็นท์นอนในลาน"%shortage(w))
	var gifts=[{"Food":2},{"Medkit":2},{"Parts":4},{"Rifle rounds":12},{"Food":4},{"Parts":2,"Water":2},{"Rifle rounds":18,"Shells":6},{"Parts":4,"Food":2},{"Medkit":2,"Cure":1},{"Shells":8,"Parts":2},{"Food":5,"Water":3},{"Parts":6,"Rifle rounds":8}][w.SITES.find(w.camp)]
	for k in gifts: w.supply.store(w,k,gifts[k])
	if 3 in addons(w): w.supply.store(w,"Parts",3)
	if 4 in addons(w): w.supply.store(w,"Water",4)
	if 5 in addons(w): w.supply.store(w,"Bandage",2)

func capacity(w,site):
	var outline=w.forts[site].outline
	var area=0.
	for i in outline.size(): area+=outline[i].cross(outline[(i+1)%outline.size()])
	var yard=3
	for threshold in [300,350,390,440,600]:
		if absf(area)*.5>=threshold: yard+=1
	return [w.rooms.INDOOR.size(),yard]

func slots(w):
	return capacity(w,w.camp)

func counts(w):
	var count=[0,addons(w).size()]
	for k in w.command.pending(w): count[0 if k in w.rooms.INDOOR else 1]+=1
	return count

func full(w,k):
	var idx=0 if k in w.rooms.INDOOR else 1
	return counts(w)[idx]>=slots(w)[idx]

func summary(w):
	var n=counts(w)
	var mx=slots(w)
	return "ห้อง %d/%d   ลาน %d/%d"%[n[0],mx[0],n[1],mx[1]]

func addons(w):
	return home_addons.get(w.camp,[])

func beds(w):
	return (2 if w.camp in w.loft.rooms else 0)+(2*w.level(2)+2*addons(w).count(BUNK) if w.level(2)>0 else 0)

func salvage(w,k):
	if w.camp==w.HOME or not w.homestead.inside(w,w.camp,w.player): return "กลับเข้าฐานก่อน"
	if w.homestead.alarm: return "รอให้ฐานปลอดภัย"
	if k not in addons(w): return "ยังไม่ได้สร้าง"
	if k==BUNK and sleeping(w)>beds(w)-2: return "เตียงนอนในห้องไม่พอ • รอสมาชิกตื่นก่อน"
	if k==MEDICAL and w.recovery_team.occupied(w)>w.level(0): return "เตียงรักษาในห้องไม่พอ • รอผู้ป่วยหายก่อน"
	home_addons[w.camp].erase(k)
	var refund=floori(COST[k]*.5)
	w.supply.store(w,"Parts",refund)
	decorate(w)
	return "รื้อ"+EXTRA[k]+"แล้ว • คืนพื้นที่ 1 ช่องและอะไหล่ %d ชิ้น"%refund

func build(w,k):
	if w.camp==w.HOME or not w.homestead.inside(w,w.camp,w.player): return "กลับเข้าฐานก่อน"
	if w.homestead.alarm: return "รอให้ฐานปลอดภัย"
	if k!=BUNK and k in addons(w): return "สร้างแล้ว"
	if k==BUNK and w.level(2)==0: return "สร้างห้องนอนก่อนตั้งเต็นท์นอน"
	if k==MEDICAL and w.level(0)==0: return "สร้างห้องพยาบาลก่อนตั้งเต็นท์พยาบาล"
	if full(w,1): return "ลานเต็ม • "+summary(w)
	if w.stash.get("Parts",0)<COST[k]: return "ฝากอะไหล่ในคลังก่อน"
	w.supply.withdraw(w,"Parts",COST[k])
	if not home_addons.has(w.camp): home_addons[w.camp]=[]
	home_addons[w.camp].append(k)
	decorate(w)
	return "สร้าง"+EXTRA[k]+"แล้ว • "+DESC[k]

func decorate(w):
	for node in yard_nodes: node.queue_free()
	yard_nodes.clear()
	if w.camp==w.HOME: return
	for k in addons(w):
		var t=Node3D.new()
		w.add_child(t)
		yard_nodes.append(t)
		var pt=w.camp
		var best=-INF
		var f=w.forts[w.camp]
		for x in range(-16,17):
			for y in range(-15,12):
				if abs(x)<3 or (abs(x)<=8 and y>=-6 and y<3): continue
				var q=w.camp+Vector2(x,y)
				if not w.homestead.inside(w,w.camp,q) or not w.clear_at(q): continue
				var dist=INF
				for a in [1,4]: dist=minf(dist,q.distance_to(w.rooms.position(w,w.camp,a)))
				for a in w.construction.limit(w,w.camp): dist=minf(dist,q.distance_to(w.construction.anchor(w,w.camp,a)))
				for node in yard_nodes:
					if node!=t: dist=minf(dist,q.distance_to(Vector2(node.position.x,node.position.z)))
				for a in f.outline.size()-1: dist=minf(dist,Geometry2D.get_closest_point_to_segment(q-w.camp,f.outline[a],f.outline[a+1]).distance_to(q-w.camp))
				if dist>best:
					pt=q
					best=dist
		t.position=w.pos(pt,.08)
		if k in [BUNK,MEDICAL]:
			tent(w,t,k==MEDICAL)
			continue
		w.block(t,Vector3(0,.2,0),Vector3(1.24,.4,.68),"564438")
		if k==0:
			w.block(t,Vector3(0,.51,0),Vector3(1.36,.16,.76),"949e99")
			w.drum(t,Vector3(0,.79,0),.27,.41,"424f55")
			w.drum(t,Vector3(0,1.,0),.29,.05,"c2c5ad")
		elif k==1:
			for j in 6: w.oval(t,Vector3(-.44+.17*j,.53,0),Vector3(.22,.42,.5),"61904d")
		elif k==3:
			for i in 4: w.drum(t,Vector3(-.45+i*.3,.61,0),.135,.83,"ae7748").rotation.x=PI/2
		elif k==4:
			w.drum(t,Vector3(0,1.,0),.51,1.27,"396674")
			w.drum(t,Vector3(0,1.66,0),.54,.09,"b2c5be")
		elif k==5:
			for i in 4: w.block(t,Vector3(0,.46+.13*i,0),Vector3(1.,.12,.61),"e7e0c4" if i%2 else "4b8c7c")
		else:
			w.block(t,Vector3(0,1.6,0),Vector3(.14,3.,.14),"6f827f")
			for j in [-1,1]: w.block(t,Vector3(.24*j,2.9,0),Vector3(.43,.27,.24),"f3d38b")

func tent(w,t,medical):
	var canvas="cbded8" if medical else "627d52"
	for side in [-1,1]:
		w.block(t,Vector3(side*.85,.57,0),Vector3(.06,1.14,2.25),canvas)
		w.block(t,Vector3(side*.45,1.4,0),Vector3(1.15,.08,2.45),canvas).rotation.z=-side*.55
		w.block(t,Vector3(side*.85,.6,1.1),Vector3(.09,1.2,.09),"453c35")
	w.block(t,Vector3(0,.58,-1.1),Vector3(1.7,1.16,.06),canvas)
	for x in ([0.] if medical else [-.4,.4]):
		w.block(t,Vector3(x,.17,0),Vector3(.65,.27,1.82),"42616a")
		w.block(t,Vector3(x,.36,-.65),Vector3(.54,.12,.37),"efe4c9")
	if medical:
		w.block(t,Vector3(0,1.32,1.14),Vector3(.61,.61,.05),"ffffff")
		for size in [Vector3(.43,.12,.03),Vector3(.12,.43,.03)]:
			w.block(t,Vector3(0,1.32,1.18),size,"168476")

func rest(w):
	if w.homestead.alarm or beds(w)<=sleeping(w):
		w.notice="ต้องสร้างห้องนอนก่อน" if beds(w)==0 else "เตียงเต็มหรือฐานยังไม่ปลอดภัย"
		w.notice_time=3.
		return
	if w.rooms.at_station(w,w.player,2) and w.activities.allowed(w):
		w.activities.start(w,7)
		return
	w.notice="ใช้บันไดหลังซ้ายขึ้นชั้น 2 แล้วแตะนอนพักข้างเตียง" if w.camp in w.loft.rooms else "ไปที่ปลายเตียงแล้วแตะ นอนพัก [F]"
	w.notice_time=2.
	if w.auto_save: w.checkpoint()

func sleeping(w):
	return int(w.activities.active==7)+w.guards.filter(func(g):return g.joined and g.life.job==6).size()

func can_sleep(w):
	return sleeping(w)<beds(w)

# For side and rear attacks, find walkable cells across the same fence.
func crossing(w,dir,offset):
	var axis=dir.orthogonal()
	for skew in [0,1,-1,2,-2,3,-3,4,-4,5,-5]:
		var base=w.camp+axis*(offset+skew)
		for n in range(19,2,-1):
			var edge=base+dir*n
			if boundary.get(Vector2i(edge))!=w.camp: continue
			var outside=edge+dir*2.
			var inside=edge-dir*2.
			if not w.homestead.inside(w,w.camp,inside) or w.homestead.inside(w,w.camp,outside): continue
			if not w.floor_clear(inside) or not w.floor_clear(outside) or w.occupied_by_actor(inside,null): continue
			if w.nav.get_point_path(Vector2i(w.camp),Vector2i(inside)).is_empty(): continue
			return [outside,inside]
	return []

func attack(w,e,dt):
	if not e.has("cross"): return false
	var pair=e.cross
	var point=pair[0]
	if e.p.distance_to(point)>1.1:
		var before=e.p
		e.delay-=dt
		if e.delay<=0 or e.p.distance_to(e.target)<.16:
			e.delay=.4
			e.target=w.next_step(e.p,point)
		var d=e.p.direction_to(e.target)
		e.p=w.move_actor(e.p,d*minf(dt*1.8*w.outbreak.speed(w,e),e.p.distance_to(e.target)),e.body)
		e.body.position=w.pos(e.p)
		e.body.rotation.y=atan2(-d.x,-d.y)
		w.infected.advance(w,e,dt,before.distance_to(e.p),false)
		e.stuck=0. if before.distance_to(e.p)>.0001 else e.get("stuck",0.)+dt
		if e.stuck>5.: e.erase("cross")
		return true
	var dst=pair[1]
	if not w.floor_clear(dst) or w.occupied_by_actor(dst,e.body):
		e.erase("cross")
		return false
	e.climbing=e.get("climbing",0.)+dt*w.defense.wire.climb_rate(w,point.lerp(dst,.5))*(1.4 if e.get("variant",0) in [1,6] else 1.)
	var phase=clampf((e.climbing-1.7)/1.5,0.,1.)
	e.body.position=w.pos(e.p.lerp(dst,phase),2.42*sin(PI*phase))
	e.body.rotation.y=atan2(e.p.x-dst.x,e.p.y-dst.y)
	w.infected.advance(w,e,dt,0.,true)
	if phase>=1.:
		e.p=dst
		e.erase("cross")
		e.memory=12.
		e.last=w.camp
		e.mode="search"
		e.delay=0.
	return true
