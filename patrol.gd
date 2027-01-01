extends RefCounted

const STANCE=["โจมตี","ตั้งรับ","หลบหนี"]
const GOODS=["กระสุน","ยา","อาหาร"]
var stance=1
var panel=false
var selected=0
var vehicle=false
var note=""
var car_away=false

func following(g):
	return g.joined and g.hp>0 and g.order=="follow" and not g.in_car

func button(w,i):
	return Rect2(w.hud.size.x*.5-202+i*136,w.hud.size.y-176,132,53)

func controls(w,e=null):
	if w.driving or w.map_open or w.managing or w.team_open or w.pack or w.opened!=null or w.waiting or w.journey.choosing or not w.guards.any(following): return false
	for i in 3:
		var r=button(w,i)
		if e==null:
			var active=stance==i
			w.hud.draw_rect(r,Color(["98432b","236953","365681"][i] if active else "0a1d23ed"))
			w.hud.draw_rect(r,Color("ffce80" if active else "577678"),false,2.)
			w.hud.draw_string(w.ui_font,r.position+Vector2(0,34),STANCE[i],HORIZONTAL_ALIGNMENT_CENTER,r.size.x,21,Color.WHITE)
		elif (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F1+i) or ((e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed and r.has_point(e.position)):
			stance=i
			for g in w.guards:
				if following(g):
					g.repath=0.
					if i==2:
						g.beam=0.
						g.punch=0.
			w.notice="ทีมติดตาม • "+STANCE[i]
			w.notice_time=1.6
			if w.auto_save: w.checkpoint()
			w.hud.queue_redraw()
			return true
	return false

func move_first(w,g,dt,foe):
	if not following(g): return false
	if w.driving or stance==2 or (stance==1 and g.p.distance_to(w.player)>4.5):
		w.combat_pose(g.body,false,dt)
		if stance==2 and not w.driving and foe!=null and g.p.distance_to(foe.p)<3.5 and g.p.distance_to(w.player)<6.:
			g.task="หลบหนี"
			if w.instincts.retreat(w,g,foe.p,dt): return true
		w.orders(g,dt)
		return true
	if foe==null: return false
	if stance==0 and g.p.distance_to(foe.p)>(5.8 if g.ammo else 1.1):
		g.task="เข้าจู่โจม"
		w.go_to(g,foe.p,dt,4.8,4.9 if g.ammo else .9)
		return true
	if stance==1 and g.ammo==0 and foe.p.distance_to(w.player)>2.4 and g.p.distance_to(foe.p)>1.1:
		w.orders(g,dt)
		return true
	return false

func rect(w,i):
	var p=w.hud.size*.5
	if i==-1: return Rect2(p+Vector2(-545,-247),Vector2(255,49))
	if i==-2: return Rect2(p+Vector2(260,155),Vector2(275,60))
	if i<3: return Rect2(p+Vector2(-538+i*364,232),Vector2(350,66))
	return Rect2(p+Vector2(-538+(i-3)%2*548,-184+int((i-3)/2)*62),Vector2(532,57))

func eligible(w,g):
	return w.supply.on_site(w,g) and not w.recovery_team.infected(g.bio) and g.hp>=40 and not g.life.has("trip") and not w.homestead.alarm and w.bonds.partner(w,g)==null

func send(w,g,k,by_car):
	if not eligible(w,g): return "ต้องพร้อมที่ฐาน • ไม่ติดเชื้อ ชีวิต 40 ขึ้นไป และไม่ติดภารกิจคู่"
	if by_car:
		if car_away or w.driving or w.car_pos.distance_to(w.camp)>28.: return "จอดรถคันที่ใช้อยู่ในระยะ 28 ม. จากฐานก่อน"
		if w.fleet.hp<=0 or w.ops.car[1] or w.ops.car[0]<5.: return "ซ่อมรถและเติมน้ำมันอย่างน้อย 5% ก่อน"
		w.ops.car[0]-=5.
		car_away=true
		w.truck.hide()
		w.refresh_vehicle()
	w.end_shift(g)
	g.order="trip"
	g.life.trip={"kind":k,"car":by_car,"time":300. if by_car else 360.,"load":0,"progress":0.}
	g.body.hide()
	g.in_car=true
	g.task="หา"+GOODS[k]
	if w.auto_save: w.checkpoint()
	return "ส่ง "+g.title+" ไปหา"+GOODS[k]+(" โดยรถ" if by_car else " เดินเท้า")

func tick(w,g,dt):
	var trip=g.life.trip
	var cap=10 if trip.car else 5
	var step=(32. if trip.car else 76.)*(1.-.04*w.rank_of(g.life.sense))
	var mins=minf(trip.time,dt*w.GAME_MINUTES_PER_SECOND)
	trip.time=maxf(0.,trip.time-mins)
	trip.progress+=mins
	while trip.progress>=step and trip.load<cap:
		trip.progress-=step
		trip.load+=1
	g.task=GOODS[trip.kind]+" %d/%d"%[trip.load,cap]
	if trip.time>0 and trip.load<cap: return
	var q=w.free_place(w.camp+Vector2(0,2),g.body)
	if q==null: return
	var n=trip.load
	match trip.kind:
		0:
			w.supply.store(w,"Rifle rounds",ceili(n*2.4))
			w.supply.store(w,"Pistol rounds",floori(n*1.6))
		1:
			w.supply.store(w,"Medkit",ceili(n*.4))
			w.supply.store(w,"Cure",ceili(n*.2))
		2: w.supply.store(w,"Food",n)
	if trip.car:
		car_away=false
		w.truck.show()
		w.refresh_vehicle()
	g.p=q
	g.body.position=w.pos(q)
	g.body.show()
	g.in_car=false
	g.order="base"
	g.goal=w.camp
	g.next=g.p
	g.repath=0.
	g.task="ส่งของเข้าคลัง"
	g.life.erase("trip")
	w.skills.award(w,1,2,g)
	w.bonds.news(w,g.title+" ส่ง"+GOODS[trip.kind]+"เข้าคลัง • "+reward(trip.kind,trip.car,n))
	if w.auto_save: w.checkpoint()

func reward(k,car,actual=-1):
	var n=actual if actual>=0 else 10 if car else 5
	return ["กระสุน %d นัด"%(4*n),"ยา %d • แก้เชื้อ %d"%[ceili(n*.4),ceili(n*.2)],"อาหาร %d มื้อ"%n][k]

func input(w,e,tap,key):
	if not panel and (w.skills.shown or w.bonds.shown or w.ops.shown or w.recovery_team.shown or w.supply.shown or w.crossings.shown): return false
	if key==KEY_L or tap and rect(w,-1).has_point(e.position):
		panel=not panel
		note=""
		w.hud.queue_redraw()
		return true
	if not panel: return false
	var team=w.members()
	if tap:
		if rect(w,-2).has_point(e.position): vehicle=not vehicle
		for j in team.size():
			if rect(w,j+3).has_point(e.position):
				selected=j
				note=""
		for k in 3:
			if rect(w,k).has_point(e.position) and selected<team.size(): note=send(w,team[selected],k,vehicle)
		w.hud.queue_redraw()
	return true

func draw(w):
	var team=w.members()
	var p=w.hud.size*.5
	w.chip(rect(w,-1),"กลับหน้าชุมชน")
	w.label_at(p+Vector2(-537,-271),"ออกหาเสบียง  /  เลือกสมาชิก  •  วิธีเดินทาง  •  สิ่งที่ต้องการ",25,Color("ffcb81"))
	w.label_at(p+Vector2(-265,-214),"คลัง • กระสุน %d   ยา %d   แก้เชื้อ %d   อาหาร %d"%[w.supply.stored(w),w.stash.get("Medkit",0),w.stash.get("Cure",0),w.stash.get("Food",0)],19,Color("a7e6c9"))
	for j in team.size():
		var g=team[j]
		var r=rect(w,j+3)
		w.hud.draw_rect(r,Color("285952" if j==selected else "1b3339"))
		var txt="พร้อม" if eligible(w,g) else "ไม่พร้อม"
		if g.life.has("trip"): txt=GOODS[g.life.trip.kind]+(" • รถ" if g.life.trip.car else " • เดิน")+" %d/%d • "%[g.life.trip.load,10 if g.life.trip.car else 5]+w.construction.duration_text(g.life.trip.time)
		w.journey.chat.fit(w,r.position+Vector2(14,36),g.title+"    /    "+txt,503,20,Color.WHITE)
	if team.is_empty(): w.label_at(p+Vector2(-538,-88),"ชวนผู้รอดชีวิตเข้าทีมและพากลับฐานก่อน",22,Color.WHITE)
	w.chip(rect(w,-2),"รถ • 5 ชม. / 10 ช่อง" if vehicle else "เดิน • 6 ชม. / 5 ช่อง")
	w.journey.chat.fit(w,p+Vector2(-536,191),note if note!="" else "กลับเมื่อครบเวลาหรือเต็ม • รถใช้น้ำมัน 5% • ผลตอบแทนสูงสุดต่อเที่ยว",775,19,Color("ffce8f"))
	for k in 3: w.chip(rect(w,k),reward(k,vehicle))
