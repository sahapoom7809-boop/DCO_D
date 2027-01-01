extends RefCounted

# All variants share the same wheelbase and collision envelope.
const NAMES = ["รถกระบะ","รถเก๋ง","รถตู้กู้ชีพ","รถออฟโรด"]
const HP = [145,90,125,185]
const SPEED = [12.,15.4,10.8,11.6]
const ACCEL = [12.,15.6,9.,10.9]
const PAINT = ["be5d28","41727a","dad4bb","687047"]
const FUEL=[.071,.046,.079,.087]
const TURN=[2.14,2.62,1.98,2.36]
const CARGO=[36,18,28,24]
const TRAIT=["กระบะ • ขนได้ 36 ชิ้น","เก๋ง • เร็วและประหยัดน้ำมัน","กู้ชีพ • ใช้ยาใกล้รถ ฟื้นเพิ่ม 20","ออฟโรด • ลดความเสียหาย 25%"]
var cabin=preload("res://cabin.gd").new()
var kind = 0
var hp = HP[0]
var parked = []

var shop = preload("res://coachwork.gd").new()
var headlight = SpotLight3D.new()
var beam = Vector4.ZERO
var strength = 0.

func body(w,i,pt,angle):
	var node = shop.vehicle(i,PAINT[i])
	w.add_child(node)
	node.position = w.pos(pt)
	node.rotation.y = angle
	return node

func turn_wheels(w,dist):
	for axle in [w.truck.get_child(0),w.truck.get_child(1)]:
		axle.rotation.x -= dist/.319

func illuminate(w,dark,wet):
	shop.material.set_shader_parameter("wet",wet)
	headlight.visible = w.driving and hp>0 and dark>.05
	strength = dark if headlight.visible else 0.
	if not headlight.visible: return
	var direction = Vector2.UP.rotated(-w.truck.rotation.y)
	var start = w.car_pos+direction*1.52
	# The ground mesh can exceed the mobile renderer's per-object
	# light budget. Project both beams in road space up to the first wall.
	var reach = 10.
	for i in 20:
		var p = start+direction*(.25+i*.5)
		if not w.clear_at(p) or obstacle(w,p,.01):
			reach = .25+i*.5
			break
	beam = Vector4(start.x,start.y,direction.x*reach,direction.y*reach)
	headlight.position = w.truck.position+Basis(Vector3.UP,w.truck.rotation.y)*Vector3(0,.634,-1.58)
	headlight.rotation = Vector3(-.125,w.truck.rotation.y,0)
	headlight.light_energy = dark*7.3

func park(w,i,pt,yaw,life):
	parked.append({"p":pt,"yaw":yaw,"kind":i,"hp":life,"node":body(w,i,pt,yaw)})

func setup(w,data):
	w.add_child(headlight)
	headlight.spot_range = 14.
	headlight.spot_angle = 32.
	headlight.spot_angle_attenuation = .91
	headlight.light_color = Color("ffe9be")
	headlight.visible = false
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
				# Only abandoned vehicles in new games. Cargo follows the vehicle on swap.
				parked.back().cargo=[70.,false,false,2 if i==1 else 0,2 if i==3 else 0,1 if i==2 else 0]
				index += 1
				break
	w.truck.free()
	w.truck = body(w,kind,w.car_pos,-PI/2)

func save():
	return [kind,hp,parked.map(func(c):return [c.kind,c.p,c.yaw,c.hp])]

func swap(w,index):
	if w.patrol.car_away or index<0 or w.driving or parked[index].has("owner"): return
	var next = parked[index]
	var old=w.ops.car
	w.ops.car=next.get("cargo",[70.,false,false,0,0,0])
	parked[index] = {"cargo":old,"p":w.car_pos,"yaw":w.truck.rotation.y,"node":w.truck,"kind":kind,"hp":hp}
	w.truck = next.node
	w.car_pos = next.p
	kind = next.kind
	hp = next.hp
	w.refresh_vehicle()

func obstacle(w,p,pad):
	for c in parked:
		if p.distance_squared_to(c.p)<(2.+pad)*(2.+pad) and w.vehicle_gap(p,c.p,c.yaw)<pad: return true
	return false

func collides(w,at,angle,skip=-1):
	for i in range(-1 if skip>=0 else 0,parked.size()):
		if i==skip: continue
		var c = parked[i] if i>=0 else {"p":w.car_pos,"yaw":w.truck.rotation.y}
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
	if w.patrol.car_away: return -2
	var best = -2
	var distance = .91
	for j in range(-1,parked.size()):
		if j>=0 and parked[j].has("owner"): continue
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
	if kind==3: n=maxi(1,roundi(n*.75))
	hp = maxi(0,hp-(maxi(1,roundi(.7*n)) if w.ops.car[2] else n))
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
		hp = mini(HP[kind],hp+30+10*w.level(4))
		if w.people[0].job in [1,6,8]: w.skills.work(w,4,2)
		w.notice = "ซ่อมแล้ว • สภาพรถ %d / %d"%[hp,HP[kind]]
		if w.auto_save: w.checkpoint()
	w.notice_time = 2.5
	w.hud.queue_redraw()

func draw(w):
	var pt = w.reload_rect().position
	w.label_at(pt+Vector2(12,-71),"น้ำมัน %d%%  "%ceili(w.ops.car[0])+("ยางแตก" if w.ops.car[1] else "เกราะ" if w.ops.car[2] else ""),17,Color("ffcd86"))
	var tint = Color("ffb068") if hp>HP[kind]*.28 else Color("ff7565")
	w.hud.draw_rect(w.weapon_button(),Color("101d22ec"))
	w.label_at(pt+Vector2(12,-44),NAMES[kind]+"  %d / %d"%[hp,HP[kind]],19,tint)
	w.hud.draw_rect(Rect2(pt+Vector2(12,-24),Vector2(222,8)),Color("39494c"))
	w.hud.draw_rect(Rect2(pt+Vector2(12,-24),Vector2(222.*hp/HP[kind],8)),tint)
	if hp<HP[kind]: w.chip(w.reload_rect(),"ซ่อมรถ  •  1 อะไหล่ [R]")
