extends RefCounted

const AMMO = "Rifle rounds"
const CAPACITY = 12
var shown = false
var automatic = true

var note = ""

func store(w,key,amount):
	if amount>0: w.stash[key] = w.stash.get(key,0)+amount

func produce(w,amount):
	store(w,AMMO,amount)

func stored(w):
	return maxi(0,int(w.stash.get(AMMO,0)))+maxi(0,int(w.stash.get("Pistol rounds",0)))

func on_site(w,g):
	return w.camp!=w.HOME and g.joined and g.hp>0 and not g.in_car and not g.life.has("trip") and Geometry2D.is_point_in_polygon(g.p-w.camp,w.forts[w.camp].outline)

func ready(w,g):
	return g.ammo>0 or (automatic and stored(w)>0)

func issue(w,g):
	if not on_site(w,g): return 0
	var amount = mini(stored(w),CAPACITY-g.ammo)
	if amount<=0: return 0
	var first=withdraw(w,AMMO,amount)
	withdraw(w,"Pistol rounds",amount-first)
	g.ammo += amount
	return amount

func resupply(w,g):
	if g.ammo>0: return true
	if automatic and issue(w,g)>0:
		g.fire = maxf(g.fire,1.45)
		g.rearming = true
		g.task = "บรรจุกระสุน"
		return true
	w.end_shift(g)
	g.task = "กระสุนหมด • เฝ้าประตู"
	w.notice = g.title+" กระสุนหมด • ลงจากป้อม"
	w.notice_time = 2.6
	return false

func button(w,id):
	var p = w.hud.size/2
	match id:
		-4: return Rect2(p+Vector2(4,-308),Vector2(355,55))
		-3: return w.hub.tab(w,3) if not shown else Rect2(p+Vector2(-230,-308),Vector2(196,55))
		-2: return Rect2(p+Vector2(4,-238),Vector2(252,54))
		-1: return Rect2(p+Vector2(267,-238),Vector2(282,54))
	return Rect2(p+Vector2(-549,-141+id*35),Vector2(1098,33))

func handle(w,e,key,tap):
	if w.skills.shown: return false
	if key==KEY_B or (tap and button(w,-3).has_point(e.position)):
		shown = not shown
		note = ""
		w.hud.queue_redraw()
		return true
	if not shown: return false
	if key==KEY_K:
		shown = false
		return false
	var changed = false
	if key==KEY_A or (tap and button(w,-1).has_point(e.position)):
		automatic = not automatic
		note = "ทีมจะเบิกกระสุนจากคลังเมื่อกระสุนหมด" if automatic else "หยุดเบิกอัตโนมัติแล้ว"
		changed = true
	elif key==KEY_F or (tap and button(w,-2).has_point(e.position)):
		var amount = mini(CAPACITY,w.reserve[1])
		if not w.near_store(): note = "เดินไปที่โต๊ะจัดการฐานก่อนฝากกระสุน"
		elif amount<=0: note = "ไม่มีกระสุนไรเฟิลสำรองในกระเป๋า"
		else:
			w.reserve[1] -= amount
			store(w,AMMO,amount)
			note = "ฝากกระสุนไรเฟิล %d นัดเข้าคลังฐาน"%amount
			changed = true
	else:
		var roster = w.members()
		for i in roster.size():
			if key!=KEY_1+i and not (tap and button(w,i).has_point(e.position)): continue
			var g = roster[i]
			if not on_site(w,g): note = "สมาชิกต้องอยู่ในฐานและพร้อมปฏิบัติงาน"
			elif g.ammo>=CAPACITY: note = "กระสุนเต็มแล้ว"
			elif stored(w)==0: note = "คลังว่าง • ฝากกระสุนไรเฟิลที่โต๊ะจัดการฐาน"
			else:
				note = "จ่ายให้ "+g.title+"  %d นัด"%issue(w,g)
				changed = true
			break
	if changed and w.auto_save: w.checkpoint()
	w.hud.queue_redraw()
	return true

func draw(w,p):
	var mint = Color("98dfc0")
	var sand = Color("f5cb84")
	w.label_at(p+Vector2(-542,-270),"คลังปืนพกและไรเฟิล",26,sand)
	w.label_at(button(w,-4).position+Vector2(10,34),"ผลผลิตทั้งหมดเข้าคลังฐาน",18,mint)
	w.label_at(p+Vector2(-540,-204),"คลัง  %d นัด      พกไรเฟิล  %d"%[stored(w),w.reserve[1]],22,mint)
	w.chip(button(w,-2),"[F] ฝากสูงสุด 12 นัด")
	w.chip(button(w,-1),"[A] ทีมเบิกเอง • "+("เปิด" if automatic else "ปิด"))
	for pair in [[-538,"สมาชิก"],[-238,"ตำแหน่ง"],[70,"กระสุน"],[392,"เบิกจากคลัง"]]:
		w.label_at(p+Vector2(pair[0],-152),pair[1],17,Color("a5bfc4"))
	var roster = w.members()
	if roster.is_empty(): w.label_at(p+Vector2(-250,12),"ชวนผู้รอดชีวิตเข้าชุมชนก่อนจัดสรรกระสุน",22,mint)
	for i in roster.size():
		var g = roster[i]
		var r = button(w,i)
		var q = r.position+Vector2(12,23)
		var tint = Color("ff9378") if g.ammo<=3 else mint
		w.hud.draw_rect(r,Color("1c343a" if i%2==0 else "162b31"))
		w.label_at(q,"%d   %s"%[i+1,g.title],19,Color.WHITE)
		var status = "ในฐาน" if on_site(w,g) else "นอกฐาน"
		if g.hp<=0: status = "บาดเจ็บหนัก"
		elif g.get("tower",false): status = ("ป้อม " if g.active else "ไปป้อม ")+str(g.post+1)
		w.label_at(q+Vector2(300,0),status,18,mint)
		w.label_at(q+Vector2(607,0),"%d / 12"%g.ammo,18,tint)
		for j in CAPACITY:
			w.hud.draw_rect(Rect2(q+Vector2(696+j*12,-15),Vector2(8,16)),tint if j<g.ammo else Color("385259"))
		var amount = mini(stored(w),CAPACITY-g.ammo)
		var action = "นอกพื้นที่" if not on_site(w,g) else "เต็ม" if g.ammo>=CAPACITY else "คลังว่าง" if amount<=0 else "+%d นัด"%amount
		w.label_at(q+Vector2(932,0),action,18,sand)
	w.label_at(p+Vector2(-538,310),note if note!="" else "แตะแถวเพื่อจ่ายกระสุน • ยามที่กระสุนหมดจะลงจากป้อมหากเบิกไม่ได้",17,sand)

func withdraw(w,key,n):
	var qty=mini(n,w.stash.get(key,0))
	if qty<=0: return 0
	w.stash[key]-=qty
	if w.stash[key]==0: w.stash.erase(key)
	return qty

func prepare(w,g,dt):
	if not g.joined: return
	var life=g.life
	var home=on_site(w,g)
	if home and not w.patrol.melee(g) and automatic and g.ammo<CAPACITY and (g.ammo==0 or (g.fire<=0. and not w.homestead.alarm)) and stored(w)>0:
		issue(w,g)
		g.fire=.7
	for tag in ["ration","bandage"]:
		var item="Food" if tag=="ration" else "Bandage"
		if home and g.order=="follow" and not life.get(tag,false) and withdraw(w,item,1)>0:
			life[tag]=true
		if home and g.order!="follow" and life.get(tag,false):
			store(w,item,1)
			life[tag]=false
	if g.order!="follow": return
	life.food=maxf(0.,life.food-.07*dt)
	if life.food<35 and life.get("ration",false):
		life.food+=45
		life.ration=false
	if g.hp<=48 and g.hp<w.recovery_team.cap(w,g) and life.get("bandage",false):
		g.hp=mini(w.recovery_team.cap(w,g),g.hp+18)
		life.bandage=false
