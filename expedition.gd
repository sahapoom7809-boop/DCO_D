extends RefCounted

const LABELS = ["กระสุน","ยา","อาหาร"]
const ITEMS = [["Pistol rounds","Rifle rounds","Shells"],["Medkit"],["Food"]]
const LOAD = [12,1,3]
var selected = null
var message = ""

func vehicles(w):
	var list = []
	if not w.driving: list.append({"p":w.car_pos,"node":w.truck,"hp":w.fleet.hp,"yaw":w.truck.rotation.y,"kind":w.fleet.kind})
	for c in w.fleet.parked:
		if not c.has("owner"): list.append(c)
	return list

func available(w):
	var best = null
	for c in vehicles(w):
		if not c.node.visible or c.hp<=0 or c.p.distance_to(w.camp)>22.: continue
		if best==null or c.p.distance_to(w.camp)<best.p.distance_to(w.camp): best = c
	return best

func find_car(w,trip):
	for c in vehicles(w):
		if c.p==trip.car: return c
	return null

func resume(w):
	for g in w.guards:
		if not g.life.has("trip"): continue
		var c = find_car(w,g.life.trip)
		if c!=null: c.node.visible = false

func depart(w,g,kind,drive):
	if w.camp==w.HOME: return "ยึดฐานที่ธงก่อนส่งทีม"
	if not g.joined or g.hp<=0 or g.in_car or g.life.has("trip"): return "สมาชิกยังไม่พร้อม"
	if g.p.distance_to(w.camp)>16.: return "สั่งกลับฐานก่อน แล้วรอให้สมาชิกมาถึงฐาน"
	var c = available(w) if drive else null
	if drive and c==null: return "ต้องมีรถที่ใช้ได้จอดในระยะ 22 ม. จากธง"
	w.end_shift(g)
	g.life.trip = {"kind":kind,"time":24. if drive else 36.,"car":c.p if drive else null,"start":w.camp}
	g.order = "expedition"
	g.in_car = true # Off the local simulation, including on foot.
	g.body.visible = false
	g.task = "ออกหา"+LABELS[kind]
	if drive:
		c.node.visible = false
		w.parked_stamp = -1
		w.refresh_vehicle()
	if w.auto_save: w.checkpoint()
	return ""

# The trip is timed off-screen. Take real stock once, on return, so
# orders sharing a destination never claim the same item twice.
func gather(w,trip):
	var kind = trip.kind
	var remaining = LOAD[kind]*(3 if trip.car!=null else 1)
	var total = 0
	var points = []
	for pt in w.caches:
		var box = w.caches[pt]
		if pt==w.searching or pt==w.opened or w.city.upstairs(pt): continue
		if ITEMS[kind].any(func(key):return box.items.get(key,0)>0): points.append(pt)
	points.sort_custom(func(a,b):return a.distance_squared_to(trip.start)<b.distance_squared_to(trip.start))
	for pt in points:
		var box = w.caches[pt]
		if not box.seen:
			w.open_drawer(pt)
			box.seen = true
		for key in ITEMS[kind]:
			var amount = mini(remaining,box.items.get(key,0))
			if amount<=0: continue
			box.items[key] -= amount
			if box.items[key]<=0: box.items.erase(key)
			match key:
				"Food": w.meals += amount
				"Medkit": w.kits += amount
				"Shells": w.stock.counts.Shells += amount
				_: w.reserve[int(key=="Rifle rounds")] += amount
			total += amount
			remaining -= amount
			if remaining==0: return total
	return total

func tick(w,g,dt):
	var trip = g.life.trip
	trip.time = maxf(0.,trip.time-dt)
	g.task = ("ขับรถหา" if trip.car!=null else "เดินหา")+LABELS[trip.kind]+" • %d วิ."%ceili(trip.time)
	if trip.time>0: return
	var c = find_car(w,trip)
	if c!=null:
		if w.vehicle_gap(w.player,c.p,c.yaw)<w.RADIUS or not w.truck_clear(c.p,c.yaw,true,true,w.fleet.parked.find(c)):
			g.task = "รอที่จอดรถว่าง"
			return
		c.node.visible = true
		w.parked_stamp = -1
		w.refresh_vehicle()
	var at = w.free_place(w.camp,g.body)
	if at==null:
		if c!=null:
			c.node.visible = false
			w.parked_stamp = -1
			w.refresh_vehicle()
		return
	var amount = gather(w,trip)
	g.life.erase("trip")
	g.in_car = false
	g.p = at
	g.body.position = w.pos(at)
	g.body.visible = true
	w.skills.award(w,1,1,g)
	w.give_order(g,"base")
	w.notice = g.title+" • "+LABELS[trip.kind]+" +%d"%amount if amount else g.title+" • ไม่พบ"+LABELS[trip.kind]+" ลองใหม่พรุ่งนี้"
	w.notice_time = 4.

func button(w,i):
	var p = w.hud.size*.5
	if i>=6: return Rect2(p+Vector2(-395+(i-6)*401,138),Vector2(389,62))
	return Rect2(p+Vector2(-395+(i%3)*268,-55+floori(i/3.)*83),Vector2(256,69))

func open(w,g):
	selected = g
	w.team_open = true
	w.skills.shown = false
	message = ""
	w.hud.queue_redraw()

func input(w,e,key,tap):
	if key in [KEY_ESCAPE,KEY_C]: selected = null
	else:
		for i in 8:
			if key!=KEY_1+i and not (tap and button(w,i).has_point(e.position)): continue
			if i==7: selected = null
			elif i==6:
				if not selected.in_car and selected.hp>0:
					w.give_order(selected,"base" if w.camp!=w.HOME else "scout")
					selected = null
			else:
				message = depart(w,selected,i%3,i>=3)
				if message=="": selected = null
			break
	w.hud.queue_redraw()
	return true

func draw(w):
	var p = w.hud.size*.5
	var c = available(w)
	w.hud.draw_rect(Rect2(Vector2.ZERO,w.hud.size),Color("050c11dc"))
	w.hud.draw_rect(Rect2(p-Vector2(424,240),Vector2(848,480)),Color("162a30"))
	w.label_at(p+Vector2(-394,-182),selected.title+"   /   ออกหาเสบียง",27,Color("ffc977"))
	w.label_at(p+Vector2(-394,-132),"เดิน 36 วินาที   •   รถ 24 วินาที ขนได้ 3 เท่า   •   "+(w.fleet.NAMES[c.kind] if c!=null else "ไม่มีรถใกล้ฐาน"),19,Color.WHITE)
	w.label_at(p+Vector2(-394,-83),"จำนวนสูงสุดต่อเที่ยว ขึ้นอยู่กับของที่ยังเหลือในตู้",17,Color("a5d9cb"))
	for i in 6: w.chip(button(w,i),("เดิน • " if i<3 else "รถ • ")+LABELS[i%3]+" ×%d"%(LOAD[i%3]*(1 if i<3 else 3)))
	w.chip(button(w,6),"กลับฐานและทำงาน" if w.camp!=w.HOME else "เดินสำรวจทั่วไป")
	w.chip(button(w,7),"ย้อนกลับ")
	w.label_at(p+Vector2(-394,125),message,18,Color("ffb083"))
