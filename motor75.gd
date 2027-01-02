extends RefCounted

const TARGET=28
const GAP=38.
const SHAPE=[0,1,2,3,3,1,2,0]
const ENGINE=6
const DOOR=7
const GLASS=8
const BUMPER=9

# Use the road tangent and right shoulder. Reserve the faction convoy lanes.
func sites(w,seed_value):
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value+47078
	var reserved=[w.car_pos]
	for n in w.city.avenues.camps.size():
		var start=w.city.avenues.camps[n]+Vector2(10 if n<2 else -10,10)
		reserved.append(start)
	var candidates=[]
	for road in w.routes:
		for j in range(3+rng.randi_range(0,5),road.size()-3,6):
			var dir=road[j-2].direction_to(road[j+2])
			if dir.is_zero_approx(): continue
			if rng.randi()%2: dir=-dir
			var p=road[j]+Vector2(-dir.y,dir.x)*2.12
			if w.room_at(p)!=null or w.SITES.any(func(s):return p.distance_to(s)<21.): continue
			if w.origins.any(func(s):return p.distance_to(s)<5.): continue
			var gap=INF
			for q in reserved: gap=minf(gap,p.distance_to(q))
			if gap<GAP: continue
			candidates.append([p,dir,gap,rng.randf_range(.84,1.)])
	var result=[]
	while result.size()<TARGET and not candidates.is_empty():
		var best=-1
		var score=0.
		for i in candidates.size():
			var c=candidates[i]
			if c[2]>=GAP and c[2]*c[3]>score:
				score=c[2]*c[3]
				best=i
		if best<0: break
		var row=candidates.pop_at(best)
		var p=row[0]
		var dir=row[1]
		var yaw=atan2(-dir.x,-dir.y)
		if not accessible(w,p,yaw): continue
		result.append([p,yaw])
		for c in candidates: c[2]=minf(c[2],p.distance_to(c[0]))
	return result

func accessible(w,p,yaw,skip=-1):
	for x in [-1.43,1.43]:
		for z in [-.22,.57]:
			if not w.floor_clear(p+Vector2(x,z).rotated(-yaw)): return false
	for j in range(-4,9):
		if not w.truck_clear(p+Vector2(0,-.5*j).rotated(-yaw),yaw,true,true,skip): return false
	return true

func scatter(w,f):
	var i=0
	for row in sites(w,w.run_seed):
		var k=1+i%7
		f.park(w,k,row[0],row[1],f.HP[k])
		f.parked.back().cargo=[70.,false,false,2 if k==1 else 0,2 if k==3 else 0,1 if k==2 else 0]
		i+=1

func details(w,node,k):
	match k:
		4:
			for i in 3:
				w.block(node,Vector3(0,1.76,.03+i*.35),Vector3(1.12,.16,.29),"505437")
			for x in [-.58,.58]:
				w.block(node,Vector3(x,1.99,.68),Vector3(.035,.62,.035),"212920")
		5:
			for x in [-1,1]:
				w.block(node,Vector3(x*.28,1.32,0),Vector3(.54,.121,.20),"c02c38" if x<0 else "2876cd")
				w.block(node,Vector3(x*.824,.61,0),Vector3(.018,.18,1.61),"e9ebde")
		6:
			for x in [-.54,.54]:
				w.block(node,Vector3(x,1.89,.27),Vector3(.058,.08,1.84),"24303a")
		7:
			for z in [.41,.87,1.34]:
				w.block(node,Vector3(0,1.12,z),Vector3(1.4,.57,.412),"836744")
				w.block(node,Vector3(0,1.42,z),Vector3(.096,.043,.43),"393830")

func state(car):
	if car.size()==6: car.append_array([100,100,100,false])
	return car

func hit(w,amount,source):
	var c=state(w.ops.car)
	var n=maxi(1,roundi(amount*(.7 if c[2] else 1.)))
	if source=="impact":
		if c[BUMPER]: n=maxi(1,roundi(n*.55))
		c[ENGINE]=maxi(0,c[ENGINE]-n*2)
		c[GLASS]=maxi(0,c[GLASS]-n)
	else:
		c[DOOR]=maxi(0,c[DOOR]-n*3)
		c[GLASS]=maxi(0,c[GLASS]-n*2)
		if c[DOOR]==0 or c[GLASS]==0: n+=2
	return n

func service(c):
	state(c)
	for i in range(ENGINE,GLASS+1): c[i]=mini(100,c[i]+40)

func needs(c):
	return c.size()==10 and mini(c[ENGINE],mini(c[DOOR],c[GLASS]))<100

func bumper(w,node,c):
	if c.size()<10 or not c[BUMPER] or node.has_node("Guard75"): return
	var guard=Node3D.new()
	guard.name="Guard75"
	node.add_child(guard)
	for x in [-.46,.46]:
		w.block(guard,Vector3(x,.54,-1.57),Vector3(.074,.56,.084),"272c30")
	for y in [.36,.70]:
		w.block(guard,Vector3(0,y,-1.59),Vector3(1.55,.068,.065),"92999a")

func upgrade(w,ops,action):
	var c=state(ops.car)
	if action==22:
		if c[BUMPER]: return "ติดกันชนแล้ว"
		if w.parts<3: return "ต้องใช้อะไหล่ 3 ชิ้น"
		w.parts-=3
		c[BUMPER]=true
		bumper(w,w.truck,c)
		return "ติดกันชน • ลดความเสียหายเมื่อชน 45%"
	var fuel=ops.plan.get("can75",0.)
	var amount=minf(25.-fuel,c[0]) if action==23 else -minf(fuel,100.-c[0])
	c[0]=clampf(c[0]-amount,0.,100.)
	ops.plan["can75"]=clampf(fuel+amount,0.,25.)
	return "ถังพกพา %.1f / 25 • น้ำมันรถ %.1f%%"%[ops.plan.can75,c[0]]

# Board in order of arrival, with one approach lane per door.
func board(w,g,dt):
	var cabin=w.fleet.cabin
	if not cabin.free_seat(w) or w.velocity.length()>.35: return false
	var seat=1+w.guards.filter(func(a):return a.in_car and not a.life.has("trip") and a.hp>0).size()
	var waiting=w.guards.filter(func(a):return a.order=="follow" and not a.in_car and not a.life.has("trip") and a.hp>0 and a.p.distance_to(w.car_pos)<7.)
	if waiting.is_empty() or waiting[0]!=g: return false
	if seat>3: return false
	var side=1 if seat==2 else -1
	var target=Vector2(side*1.43,-.22 if seat==1 else .61)
	var bed=seat>=2 and SHAPE[w.fleet.kind]==0
	if bed: target.y=1.34
	var yaw=w.truck.rotation.y
	var local=(g.p-w.car_pos).rotated(yaw)
	var point=w.car_pos+target.rotated(-yaw)
	g.task="ปีนขึ้นกระบะ" if bed else "ขึ้นรถ • "+["คนขับ","หน้าซ้าย","หลังขวา","หลังซ้าย"][seat]
	if g.p.distance_to(point)<.24 and w.can_board(g.p):
		g.in_car=true
		g.body.visible=false
		g["seat75"]=seat
		return true
	if local.x*side<1.26:
		var z=2.17 if local.y>=0 else -2.17
		var x=1.43*side
		if absf(local.y)<1.91 and local.x*side<0: x=-x
		point=w.car_pos+Vector2(x,z).rotated(-yaw)
	w.go_to(g,point,dt,3.6,.09)
	return true
