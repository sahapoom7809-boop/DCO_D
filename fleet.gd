extends RefCounted

# All variants share the same wheelbase and collision envelope.
const NAMES = ["รถกระบะ","รถเก๋ง","รถตู้กู้ชีพ","รถออฟโรด"]
const HP = [145,90,125,185]
const SPEED = [12.,15.4,10.8,11.6]
const ACCEL = [12.,15.6,9.,10.9]
const PAINT = ["be5d28","41727a","dad4bb","687047"]
var kind = 0
var hp = HP[0]
var parked = []

func body(w,i,pt,angle):
	var t = Node3D.new()
	w.add_child(t)
	t.position = w.pos(pt)
	t.rotation.y = angle
	var tint = PAINT[i]
	var glass = "1a353e"
	var trim = "292e2e"
	var high = [1.36,1.20,1.79,1.55][i]
	var depth = [1.24,1.76,2.52,2.13][i]
	var start = [-.94,-.87,-1.18,-.89][i]
	var center = start+depth*.5
	w.block(t,Vector3(0,.51,0),Vector3(1.53,.51,2.91),tint)
	w.block(t,Vector3(0,.29,0),Vector3(1.42,.19,2.82),trim)
	w.block(t,Vector3(0,(high+.69)*.5,center),Vector3(1.34,high-.69,depth),glass)
	w.block(t,Vector3(0,high,center),Vector3(1.48,.10,depth+.06),tint)
	var rake = [.22,.41,.11,.21][i]
	w.block(t,Vector3(0,(high+.68)*.5,start-.06),Vector3(1.345,high-.66,.19),glass).rotation.x = rake
	for side in [-1,1]:
		var x = side*.696
		for z in [start-.06,start+depth-.05,center]:
			w.block(t,Vector3(x,(high+.69)*.5,z),Vector3(.082,high-.64,.081),tint).rotation.x = rake if z<start else 0.
		w.block(t,Vector3(side*.79,.93,start+.07),Vector3(.20,.11,.14),trim)
		w.block(t,Vector3(side*.779,.59,start+.82),Vector3(.044,.045,.21),"b8b3a1")
		w.block(t,Vector3(.56*side,.566,-1.466),Vector3(.31,.178,.06),"f9eac1")
		w.block(t,Vector3(.62*side,.54,1.464),Vector3(.23,.23,.05),"c72c24")
		for z in [-.95,.95]:
			w.block(t,Vector3(.738*side,.724,z),Vector3(.21,.098,.84),trim)
			w.wheel(side*.73,z,.344,.252,"161e21",t)
			w.wheel(side*.864,z,.196,.04,"919895",t)
			w.wheel(side*.893,z,.108,.04,"414948",t)
		if i==0:
			w.block(t,Vector3(side*.698,.89,.89),Vector3(.13,.29,1.10),tint)
		if i==2:
			w.block(t,Vector3(side*.692,1.21,.58),Vector3(.105,1.04,1.5),tint)
			w.block(t,Vector3(side*.774,.62,0),Vector3(.04,.15,2.83),"ab342a")
			for dim in [Vector3(.045,.56,.16),Vector3(.045,.16,.56)]:
				w.block(t,Vector3(side*.751,1.22,.54),dim,"ae362b")
		if i==3:
			w.block(t,Vector3(x*.83,high+.13,center),Vector3(.08,.11,depth),trim)
			w.block(t,Vector3(x,.66,-1.52),Vector3(.07,.6,.09),trim)
	for side in [-1,1]:
		w.block(t,Vector3(0,.314,1.501*side),Vector3(1.64,.144,.14),"666968")
	for j in range(-3,4):
		w.block(t,Vector3(j*.1,.535,-1.466),Vector3(.071,.197,.072),trim)
		if i==0: w.block(t,Vector3(j*.18,.78,.884),Vector3(.17,.08,.97),"393938")
	if i==0: w.block(t,Vector3(0,.904,1.389),Vector3(1.46,.27,.11),tint)
	if i==1:
		w.block(t,Vector3(0,.96,1.03),Vector3(1.354,.51,.15),glass).rotation.x = -.47
		w.block(t,Vector3(0,.79,1.33),Vector3(1.51,.08,.35),tint)
	if i==2:
		for j in [-1,1]: w.block(t,Vector3(j*.33,high+.098,-.91),Vector3(.64,.135,.26),"3979b2" if j<0 else "c03226")
		for dim in [Vector3(.79,.045,.21),Vector3(.21,.045,.79)]: w.block(t,Vector3(0,high+.07,.29),dim,"b63328")
	if i==3:
		for j in 5: w.block(t,Vector3(0,high+.116,start+.21+j*.43),Vector3(1.26,.06,.067),trim)
		w.drum(t,Vector3(0,1.,1.403),.35,.23,trim).rotation.x = PI/2
		w.drum(t,Vector3(0,1.,1.52),.17,.04,"8e9389").rotation.x = PI/2
	return t

func park(w,i,pt,yaw,life):
	parked.append({"p":pt,"yaw":yaw,"kind":i,"hp":life,"node":body(w,i,pt,yaw)})

func setup(w,data):
	if not data.is_empty():
		kind = data[0]
		hp = data[1]
		for entry in data[2]: park(w,entry[0],entry[1],entry[2],entry[3])
	else:
		var rng = RandomNumberGenerator.new()
		rng.seed = w.run_seed+47078
		var index = 0
		for town in [w.car_pos]+w.TOWNS+w.city.HUBS:
			for j in 72:
				var q = (town+Vector2.from_angle(j*2.4)*rng.randf_range(7.,17.)).round()
				if q.distance_to(w.car_pos)<6 or w.room_at(q)!=null or w.SITES.any(func(s):return q.distance_to(s)<16): continue
				if w.origins.any(func(s):return s.distance_to(q)<3.5): continue
				if not w.highway.has(Vector2i(q)) and not w.city.HUBS.has(town): continue
				var yaw = PI*.5 if j%2 else 0.
				if not w.truck_clear(q,yaw) or parked.any(func(c):return q.distance_to(c.p)<5): continue
				var i = 1+index%3
				park(w,i,q,yaw,HP[i])
				index += 1
				break
	w.truck.free()
	w.truck = body(w,kind,w.car_pos,-PI/2)

func save():
	return [kind,hp,parked.map(func(c):return [c.kind,c.p,c.yaw,c.hp])]

func swap(w,index):
	if index<0 or w.driving: return
	var next = parked[index]
	parked[index] = {"p":w.car_pos,"yaw":w.truck.rotation.y,"node":w.truck,"kind":kind,"hp":hp}
	w.truck = next.node
	w.car_pos = next.p
	kind = next.kind
	hp = next.hp
	w.refresh_vehicle()

func obstacle(w,p,pad):
	for c in parked:
		if p.distance_squared_to(c.p)<(2.+pad)*(2.+pad) and w.vehicle_gap(p,c.p,c.yaw)<pad: return true
	return false

func collides(w,at,angle):
	for c in parked:
		var d = c.p-at
		if d.length_squared()>15.: continue
		var clear = false
		for yaw in [angle,c.yaw]:
			var v = d.rotated(yaw).abs()
			var cs = absf(cos(angle-c.yaw))
			var sn = absf(sin(angle-c.yaw))
			var h = w.TRUCK_HALF
			if v.x>=h.x*(1.+cs)+h.y*sn or v.y>=h.y*(1.+cs)+h.x*sn:
				clear = true
				break
		if not clear: return true
	return false

func nearest(w):
	var best = -2
	var distance = .91
	for j in range(-1,parked.size()):
		var p = w.car_pos if j<0 else parked[j].p
		if p.distance_squared_to(w.player)>9: continue
		var yaw = w.truck.rotation.y if j<0 else parked[j].yaw
		var gap = w.vehicle_gap(w.player,p,yaw)
		if gap>=distance: continue
		var local = (w.player-p).rotated(yaw)
		var edge = local.clamp(-w.TRUCK_HALF,w.TRUCK_HALF)
		if gap>.01 and not w.clear_line(w.player,p+edge.rotated(-yaw)): continue
		distance = gap
		best = j
	return best

func damage(w,n):
	if hp<=0: return
	hp = maxi(0,hp-n)
	if hp==0:
		w.velocity = Vector2.ZERO
		w.notice = "รถเสีย • ลงรถหรือใช้อะไหล่ซ่อม"
		w.notice_time = 4.

func repair(w):
	if not w.driving or hp>=HP[kind]: return
	if w.velocity.length()>.1: w.notice = "จอดรถก่อนซ่อม"
	elif w.parts<1: w.notice = "ต้องใช้อะไหล่ 1 ชิ้น"
	else:
		w.parts -= 1
		hp = mini(HP[kind],hp+30+10*w.level(2))
		w.notice = "ซ่อมแล้ว • สภาพรถ %d / %d"%[hp,HP[kind]]
		if w.auto_save: w.checkpoint()
	w.notice_time = 2.5
	w.hud.queue_redraw()

func draw(w):
	var pt = w.reload_rect().position
	var tint = Color("ffb068") if hp>HP[kind]*.28 else Color("ff7565")
	w.hud.draw_rect(w.weapon_button(),Color("101d22ec"))
	w.label_at(pt+Vector2(12,-44),NAMES[kind]+"  %d / %d"%[hp,HP[kind]],19,tint)
	w.hud.draw_rect(Rect2(pt+Vector2(12,-24),Vector2(222,8)),Color("39494c"))
	w.hud.draw_rect(Rect2(pt+Vector2(12,-24),Vector2(222.*hp/HP[kind],8)),tint)
	if hp<HP[kind]: w.chip(w.reload_rect(),"ซ่อมรถ  •  1 อะไหล่ [R]")
