extends RefCounted

const LEAD=["ผู้บัญชาการ","ผู้ดูแลชุมชน","นักพัฒนา","นักการทูต","พ่อค้า","นักวิจัย"]
const PERK=["กระสุนไรเฟิล +6 เมื่อผลิต","ขวัญสมาชิก +10 ต่อรอบ","อะไหล่ +2 ต่อรอบ","คำเตือนจากค่ายศัตรูนานขึ้น","แลกอาหารได้ครั้งละ 2","ยา +1 ต่อรอบ"]
const GOODS=["meals","parts","kits"]
const TH=["อาหาร","อะไหล่","ยา"]
var shown=false
var choosing=false
var reply=""
var car=[100.,false,false,0,0,0]
var plan={"power":false,"water":false,"lead":-1,"reputation":[0,0,0,0],"final":false,"defended":false,"mods":[false,false,false,false,false,false],"wear":[0,0,0,0,0,0]}
var event=180.
var outage=0.

var outposts=preload("res://outposts.gd").new()
var posts={}
var network=0

func protected_post(point):
	for p in posts:
		if point.distance_squared_to(p)<pow(minf(17.,7.+sqrt(float(posts[p]))),2): return true
	return false

func nearest_post(w):
	for p in posts:
		if w.player.distance_to(p)<8.: return p
	return null

func flag_post(w,p):
	var pole=w.block(w,w.pos(p,1.5),Vector3(.07,3.,.07),"566d75")
	w.block(pole,Vector3(.47,1.16,0),Vector3(.92,.55,.06),"38bda9")
	for i in 2: w.block(pole,Vector3(.46,1.16,-.01),Vector3(.34 if i else .07,.07 if i else .34,.1),"faf1cd")

func expand(w):
	if w.camp==w.HOME: return "ยึดฐานหลักก่อนตั้งจุดส่งเสบียง"
	if w.driving or w.city.upstairs(w.player) or w.room_at(w.player)!=null or w.danger(w.player) or w.homestead.alarm: return "ลงจากรถแล้วเคลียร์พื้นที่กลางแจ้งก่อน"
	var point=nearest_post(w)
	if point==null:
		point=w.player.round()
		if w.SITES.any(func(s):return point.distance_to(s)<19.): return "ออกห่างฐานอย่างน้อย 19 ม. แล้วเลือกตั้งจุดส่งเสบียง"
		if posts.keys().any(func(s):return point.distance_to(s)<22.): return "เว้นระยะระหว่างจุดส่งเสบียง 22 ม."
		if not w.floor_clear(point): return "หาพื้นที่โล่งสำหรับตั้งจุดส่งเสบียง"
	var cost=3+int(sqrt(float(posts.get(point,0))))
	if w.parts<cost: return "ต้องใช้อะไหล่ติดตัว %d ชิ้น"%cost
	w.parts-=cost
	if not posts.has(point): flag_post(w,point)
	posts[point]=posts.get(point,0)+1
	network+=1
	plan["posts"]=posts
	return "จุดส่งเสบียงระดับ %d • ลดการเกิดซอมบี้ใกล้จุดนี้"%posts[point]

func save(w):
	var snapshot=plan.duplicate()
	snapshot["reserved77"]=w.patrol.reserved
	snapshot["services73"]=w.facilities.connections
	snapshot["outposts67"]=outposts.save()
	return [snapshot,car,w.fleet.parked.map(func(c):return c.get("cargo",[70.,false,false,0,0,0])),event,outage]

func restore(w,x):
	if x is Array and x.size()>0 and x[0] is Dictionary:
		posts=x[0].get("posts",{})
		for p in posts:
			network+=posts[p]
			flag_post(w,p)
	if x.is_empty(): return
	plan=x[0].duplicate()
	outposts.restore(w,plan.get("outposts67",[[],0,0]))
	plan.erase("outposts67")
	w.facilities.connections=plan.get("services73",{})
	plan.erase("services73")
	car=x[1]
	w.fleet.motor.bumper(w,w.truck,car)
	for i in x[2].size():
		w.fleet.parked[i].cargo=x[2][i]
		w.fleet.motor.bumper(w,w.fleet.parked[i].node,x[2][i])
	event=x[3]
	outage=x[4]

func valid(x,count):
	if not x is Array or x.size()!=5 or not x[0] is Dictionary or not x[2] is Array or x[2].size()!=count: return false
	for n in [x[3],x[4]]:
		if not n is float or not (n>=0. and n<=500.): return false
	for c in [x[1]]+x[2]:
		if not c is Array or c.size() not in [6,10] or not c[0] is float or not (c[0]>=0 and c[0]<=100) or not c[1] is bool or not c[2] is bool: return false
		if c.size()==10:
			if not c[9] is bool: return false
			for index in [6,7,8]:
				if not c[index] is int or c[index] not in range(101): return false
		for i in range(3,6):
			if not c[i] is int or c[i]<0 or c[i]>48: return false
	var p=x[0]
	var slot=p.get("reserved77",-1)
	if not slot is int or slot< -1 or slot>=count: return false
	var fuel=p.get("can75",0.)
	if not fuel is float or not (fuel>=0. and fuel<=25.): return false
	var services=p.get("services73",{})
	if not services is Dictionary or services.size()>12: return false
	for site in services:
		if not site is Vector2 or not site.is_finite() or not services[site] is int or services[site] not in range(4): return false
	if not outposts.valid(p.get("outposts67",[[],0,0])): return false
	if not p.get("posts",{}) is Dictionary: return false
	for pt in p.get("posts",{}):
		if not pt is Vector2 or not pt.is_finite() or pt.abs().x>370 or pt.abs().y>370 or not p.posts[pt] is int or p.posts[pt]<1 or p.posts[pt]>10000000: return false
	if not p.has_all(plan.keys()) or not p.lead is int or p.lead not in range(-1,6): return false
	for k in ["power","water","final","defended"]:
		if not p[k] is bool: return false
	if not p.mods is Array or not p.wear is Array or not p.reputation is Array or p.mods.size()!=6 or p.wear.size()!=6 or p.reputation.size()!=4: return false
	for m in p.mods:
		if not m is bool: return false
	for n in p.wear+p.reputation:
		if not n is int or n<0 or n>100: return false
	return true

func powered():
	return plan.power and outage<=0

func production(w):
	if powered(): w.supply.store(w,"Parts",1)
	if plan.water:
		w.supply.store(w,"Water",5 if powered() else 2)
		w.supply.store(w,"Food",1)
	match plan.lead:
		0: pass
		1:
			for g in w.members(): g.life.mood=minf(100.,g.life.mood+10.)
		2: w.supply.store(w,"Parts",2)
		5: w.supply.store(w,"Medkit",1)
	for f in w.townsfolk.groups:
		if f.state=="ally" and plan.reputation[f.id]>=40 and f.goods>1:
			f.goods-=1
			w.supply.store(w,"Food",1)
			w.bonds.news(w,f.name+" ส่งอาหารให้ฐาน 1 มื้อ")

func tick(w,dt):
	if outage>0 and w.camp!=w.HOME:
		var tech=w.command.worker(w,4)
		if tech!=null and tech.bio.job==8: outage-=dt*w.skills.expertise(w,4,tech)
	outage=maxf(0.,outage-dt)
	if w.camp==w.HOME: return
	event=maxf(0.,event-dt)
	if event>0.: return
	event=randf_range(160.,280.)
	match randi()%4:
		0:
			if plan.power:
				outage=65.
				w.bonds.news(w,"ไฟสำรองขัดข้อง 65 วินาที • ไฟหลักยังทำงาน")
			else:
				w.supply.store(w,"Parts",2)
				w.bonds.news(w,"พบเศษโลหะ • คลังฐานได้รับอะไหล่ 2")
		1:
			var source=w.player+Vector2.from_angle(randf()*TAU)*12.
			w.senses.noise(w,source,30.)
			w.mixer.play(w,"long_shot",source,-5.,25.)
			w.bonds.news(w,"เสียงปืนไกล ๆ ดึงฝูงไปทางต้นเสียง")
		2:
			w.supply.store(w,"Medkit",1)
			w.bonds.news(w,"กล่องเวชภัณฑ์มาถึงฐาน • ยา +1")
		3:
			if not plan.water and w.stash.get("Food",0)>0:
				w.stash.Food-=1
				w.bonds.news(w,"อาหารเสีย 1 มื้อ • สร้างระบบน้ำสะอาดเพื่อลดความเสี่ยง")
			else: w.outbreak.countdown=minf(15.,w.outbreak.countdown)

const UI=preload("res://interface.gd")
const GROUPS=[[0,1,2,3,22,23,24],[4,7,5,8,6,9],[10,11],[12,13,14,15]]
const TABS=["รถยนต์","สัมภาระ","อาวุธ","พัฒนาฐาน"]
var section=0

func tab(w,i):
	return Rect2(w.hud.size*.5+Vector2(-548+277*i,-216),Vector2(263,62))

func rect(w,i):
	var p=w.hud.size*.5
	if yard and i>=16: return Rect2(p+Vector2(-536,-235+58*(i-16)),Vector2(315,52))
	if i>=16 and i<22: return Rect2(p+Vector2(-536,-215+80*(i-16)),Vector2(320,63))
	if i==-3: return Rect2(p+Vector2(-287,-309),Vector2(158,56))
	if i==-1: return w.hub.tab(w,1)
	if i==-2: return Rect2(p+Vector2(-548,-308),Vector2(244,55))
	var j=GROUPS[section].find(i)
	if j<0: return Rect2()
	if section==0: return Rect2(p+Vector2(-548+(j%2)*554,-57+int(j/2)*68),Vector2(538,60))
	return Rect2(p+Vector2(-548+(j%2)*554,-57+int(j/2)*90),Vector2(538,76))

func at_base(w):
	return w.camp!=w.HOME and w.homestead.inside(w,w.camp,w.player)

func local_car(w):
	return -1 if w.driving else w.fleet.nearest(w)

func act(w,i):
	if i<=9 or i>=22:
		var slot=local_car(w)
		if slot==-2: return "เดินไปข้างรถก่อน"
		if slot>=0: w.fleet.swap(w,slot)
		if w.driving and w.velocity.length()>.1: return "จอดรถก่อน"
		if i>=22: return w.fleet.motor.upgrade(w,self,i)
		if i>=4:
			var j=(i-4)%3
			var sign_n=1 if i<7 else -1
			if sign_n==1 and (w[GOODS[j]]<1 or car[3]+car[4]+car[5]>=w.fleet.CARGO[w.fleet.kind]): return "ของไม่พอหรือท้ายรถเต็ม"
			if sign_n<0 and car[3+j]<1: return "ท้ายรถไม่มีของชิ้นนี้"
			if sign_n<0 and not w.outfit.fits(w,["Food","Parts","Medkit"][j],1): return "กระเป๋าเต็ม"
			w[GOODS[j]]-=sign_n
			car[3+j]+=sign_n
			return "ย้าย"+TH[j]+"แล้ว"
		if i==0:
			if car[0]>=100.: return "ถังเต็ม"
			if not at_base(w) and outposts.fuel>0 and outposts.covers(w,w.car_pos,true):
				var used=mini(outposts.fuel,ceili(100.-car[0]))
				car[0]=minf(100.,car[0]+used)
				outposts.fuel-=used
				return "เติมจากปั๊ม • สำรองเหลือ %d%%"%outposts.fuel
			if not at_base(w) and w.parts<1: return "เติมฟรีในฐาน หรือใช้อะไหล่ 1 แลกน้ำมันฉุกเฉิน"
			if not at_base(w): w.parts-=1
			car[0]=minf(100.,car[0]+(100. if at_base(w) else 45.))
			return "เติมน้ำมันแล้ว"
		if i==1:
			if not car[1]: return "ยางยังปกติ"
			if w.stock.counts.Spare<1: return "ต้องมียางอะไหล่"
			w.stock.counts.Spare-=1
			car[1]=false
			if w.people[0].job in [1,6,8]: w.skills.work(w,4,1)
			return "เปลี่ยนยางแล้ว"
		if i==2:
			if car[2]: return "ติดเกราะแล้ว"
			if w.parts<4: return "ต้องมีอะไหล่ 4"
			w.parts-=4
			car[2]=true
			if w.people[0].job in [1,6,8]: w.skills.work(w,4,1)
			return "ติดเกราะ • ลดความเสียหายรถ 30%"
		if (w.fleet.hp>=w.fleet.HP[w.fleet.kind] and not w.fleet.motor.needs(car)) : return "สภาพเต็มแล้ว"
		var kit="ToolKit" if w.stock.counts.ToolKit>0 else "ProKit"
		if w.stock.counts[kit]<1: return "ต้องมีชุดซ่อมรถ • ค้นกล่องเครื่องมือ"
		w.stock.counts[kit]-=1
		if kit=="ProKit": w.fleet.motor.service(car)
		w.fleet.motor.service(car)
		w.fleet.hp=mini(w.fleet.HP[w.fleet.kind],w.fleet.hp+w.skills.service(w)+(35 if kit=="ProKit" else 0))
		if w.people[0].job in [1,6,8]: w.skills.work(w,4,2)
		return "ซ่อมรถแล้ว"
	if i==10 or i==11:
		if w.selected not in w.stock.GUNS: return "ถือปืนที่ต้องการก่อนเปิดเมนู"
		var j=w.gun_index()
		if i==10:
			if plan.wear[j]==0 or w.parts<1: return "ปืนสภาพดีหรืออะไหล่ไม่พอ"
			plan.wear[j]=0
			if w.people[0].job in [1,6,8]: w.skills.work(w,4,1)
			w.parts-=1
			return "ทำความสะอาดปืนแล้ว"
		if plan.mods[j] or w.parts<3: return "ติดแล้วหรืออะไหล่ไม่พอ"
		plan.mods[j]=true
		if w.people[0].job in [1,6,8]: w.skills.work(w,4,1)
		w.parts-=3
		return "ติดตัวลดเสียง • ระยะเสียงปืนลดลง 40%"
	if i==15:
		var site=outposts.here(w)
		return expand(w) if site==null else outposts.claim(w,site)
	if not at_base(w): return "กลับเข้าฐานก่อน"
	if i<14:
		var k="power" if i==12 else "water"
		if plan[k] or w.parts<4: return "สร้างแล้วหรืออะไหล่ไม่พอ"
		plan[k]=true
		w.parts-=4
		return "เพิ่มไฟลานและอะไหล่ 1 ต่อรอบ" if i==12 else "น้ำ +2 อาหาร +1 ต่อรอบ และป้องกันอาหารเสีย"
	if i==14:
		choosing=true
		return "เลือกแนวทางของชุมชน"
	if i>=16:
		choosing=false
		if i-16==plan.lead: return "กำลังใช้แนวทางนี้อยู่"
		if plan.lead>=0 and w.tenure.influence<25: return "เปลี่ยนแนวผู้นำใช้ 25 อิทธิพล"
		if plan.lead>=0: w.tenure.influence-=25
		plan.lead=i-16
		return LEAD[plan.lead]+" • "+PERK[plan.lead]
	return ""

var yard=false
var removing=-1

func remove_button(w,i):
	return Rect2(w.hud.size*.5+Vector2(325,-235+58*i),Vector2(211,52))

func input(w,e,tap):
	if not shown and (w.skills.shown or w.supply.shown or w.recovery_team.shown or w.bonds.shown): return false
	if tap and rect(w,-2 if shown else -1).has_point(e.position):
		if choosing or yard:
			choosing=false
			yard=false
			reply=""
			w.hud.queue_redraw()
			return true
		shown=not shown
		section=0
		yard=false
		choosing=false
		reply=""
		w.hud.queue_redraw()
		return true
	if not shown: return false
	if tap and not choosing and not yard and rect(w,-3).has_point(e.position):
		if w.camp==w.HOME:
			reply="ตั้งฐานก่อนสร้างในลาน"
			w.hud.queue_redraw()
			return true
		removing=-1
		yard=not yard
		reply=""
		w.hud.queue_redraw()
		return true
	if yard:
		if tap:
			var previous=removing
			removing=-1
			reply=""
			for i in w.daily.EXTRA.size():
				if rect(w,i+16).has_point(e.position):
					reply=w.daily.build(w,i)
				elif i in w.daily.addons(w) and remove_button(w,i).has_point(e.position):
					if previous!=i:
						removing=i
						reply="แตะยืนยันเพื่อรื้อ"+w.daily.EXTRA[i]+" • แตะที่ว่างเพื่อยกเลิก"
						break
					reply=w.daily.salvage(w,i)
				else: continue
				if w.auto_save: w.checkpoint()
				break
			w.hud.queue_redraw()
		return true
	if tap:
		if not choosing:
			for i in 4:
				if tab(w,i).has_point(e.position):
					section=i
					reply=""
					w.hud.queue_redraw()
					return true
		for i in (range(16,22) if choosing else GROUPS[section]):
			if rect(w,i).has_point(e.position):
				reply=act(w,i)
				if w.auto_save: w.checkpoint()
				w.hud.queue_redraw()
	return true

func draw(w):
	var p=w.hud.size*.5
	var mint=Color("90e0c6")
	var gold=Color("ffd18b")
	w.chip(rect(w,-2),"กลับโรงรถ" if choosing or yard else "กลับชุมชน")
	if not choosing and not yard: w.chip(rect(w,-3),"สร้างในลาน")
	if yard:
		w.journey.chat.fit(w,p+Vector2(-115,-272),"ลานฐาน • "+w.daily.summary(w)+"   อะไหล่ในคลัง %d"%w.stash.get("Parts",0),495,22,gold)
		for i in w.daily.EXTRA.size():
			w.chip(rect(w,16+i),("เต็นท์นอน ×%d • เพิ่ม 4 ชิ้น"%w.daily.addons(w).count(i)) if i==w.daily.BUNK else w.daily.EXTRA[i]+(" • สร้างแล้ว" if i in w.daily.addons(w) else " • %d ชิ้น"%w.daily.COST[i]))
			w.journey.chat.fit(w,p+Vector2(-199,-201+58*i),w.daily.DESC[i],510,20,mint)
			if i in w.daily.addons(w):
				w.chip(remove_button(w,i),"ยืนยันรื้อ" if removing==i else "รื้อ • คืน %d ชิ้น"%floori(w.daily.COST[i]*.5))
		w.journey.chat.fit(w,p+Vector2(-530,258),reply,1060,21,Color.WHITE)
		w.journey.chat.fit(w,p+Vector2(-530,301),"นอน %d/%d • รักษา %d/%d • คน %d • ขาดเตียง %d ที่ (ขวัญ -2 ต่อรอบเมื่อขาด)"%[w.daily.sleeping(w),w.daily.beds(w),w.recovery_team.occupied(w),w.recovery_team.capacity(w),w.tenure.population(w),w.daily.shortage(w)],1060,19,mint)
		return
	if choosing:
		w.label_at(p+Vector2(-274,-275),"เลือกแนวผู้นำ • ครั้งแรกฟรี เปลี่ยนครั้งละ 25 อิทธิพล",22,gold)
		for i in 6:
			w.chip(rect(w,16+i),("•  " if i==plan.lead else "")+LEAD[i])
			w.label_at(p+Vector2(-180,-175+80*i),PERK[i],21,mint)
		return
	w.chip(w.crossings.rect(w,-1),"กำแพงและประตู")
	w.journey.chat.fit(w,p+Vector2(-115,-273),"อะไหล่ %d   อิทธิพล %d"%[w.parts,w.tenure.influence],210,20,gold)
	for i in 4: UI.keycap(w.hud,w.ui_font,tab(w,i),TABS[i],section==i)
	var summary=""
	var hint=""
	var slot=local_car(w)
	if section<2 and slot==-2:
		w.journey.chat.fit(w,p+Vector2(-490,0),"เดินไปข้างรถที่ต้องการตรวจ แล้วเปิดแท็บรถยนต์อีกครั้ง",990,26,gold)
		return
	var vehicle=w.fleet.parked[slot] if slot>=0 else {"kind":w.fleet.kind,"hp":w.fleet.hp,"cargo":car,"p":w.car_pos}
	var info=vehicle.get("cargo",[70.,false,false,0,0,0])
	match section:
		0:
			summary="%s    •    สภาพ %d / %d    •    น้ำมัน %d%%    •    %s    •    %s"%[w.fleet.NAMES[vehicle.kind],vehicle.hp,w.fleet.HP[vehicle.kind],info[0],"ยางแตก" if info[1] else "ยางปกติ","ติดเกราะ" if info[2] else "ไม่มีเกราะ"]
			hint=w.fleet.TRAIT[vehicle.kind]+" • เติมฟรีในฐาน นอกฐานใช้อะไหล่ 1"
		1:
			summary="ท้ายรถ %d / %d     •     อาหาร %d     •     อะไหล่ %d     •     ยา %d"%[info[3]+info[4]+info[5],w.fleet.CARGO[vehicle.kind],info[3],info[4],info[5]]
			hint="แตะเพื่อย้ายครั้งละ 1 ชิ้น"
		2:
			summary="เลือกถือปืนก่อนเปิดเมนูนี้"
			if w.selected in w.stock.GUNS:
				var j=w.gun_index()
				summary="%s    •    สภาพ %d%%    •    %s"%[w.thai(w.selected),100-plan.wear[j],"มีตัวลดเสียง" if plan.mods[j] else "ไม่มีตัวลดเสียง"]
			hint="ตัวลดเสียงช่วยลดระยะที่ซอมบี้ได้ยินลง 40%"
		3:
			summary=(LEAD[plan.lead]+"    •    "+PERK[plan.lead] if plan.lead>=0 else "ยังไม่เลือกแนวผู้นำ")+"    •    จุดส่งเสบียง %d แห่ง"%posts.size()
			hint="ฐานนี้ • ไฟ "+("พร้อม" if powered() else "ดับ" if plan.power else "ยังไม่ติดตั้ง")+" • น้ำ "+("พร้อม" if plan.water else "ยังไม่ติดตั้ง")+" • เมื่อมีทั้งคู่ ปั๊มน้ำเพิ่ม 3 ต่อรอบ"
			w.journey.chat.fit(w,p+Vector2(-540,176),"ชื่อเสียง   "+"    ".join(w.townsfolk.groups.map(func(f):return f.name+" "+str(plan.reputation[f.id]))),1080,18,mint)
	UI.label(w.hud,w.ui_font,Rect2(p+Vector2(-541,-138),Vector2(1084,63)),summary,22,UI.CREAM,HORIZONTAL_ALIGNMENT_LEFT)
	var labels=["เติมน้ำมัน","เปลี่ยนยาง • ยางอะไหล่ 1","ติดเกราะ   •   อะไหล่ 4","ซ่อมรถ • ชุดซ่อม 1","เก็บอาหาร","เก็บอะไหล่","เก็บยา","หยิบอาหาร","หยิบอะไหล่","หยิบยา","ล้างปืน   •   อะไหล่ 1","ติดตัวลดเสียง   •   อะไหล่ 3","ไฟสำรอง  4" if not plan.power else "ไฟดับชั่วคราว" if outage>0 else "มีไฟสำรอง","น้ำสะอาด  4" if not plan.water else "มีน้ำสะอาด","เปลี่ยนผู้นำ  25" if plan.lead>=0 else "เลือกแนวผู้นำ","พัฒนาจุดส่งเสบียง" if nearest_post(w)!=null else "ตั้งจุดส่งเสบียง  3"]
	if section==0:
		labels.resize(22)
		labels.append_array(["กันชน • ติดแล้ว" if info.size()==10 and info[9] else "ติดกันชน • อะไหล่ 3","ถ่ายลงถังพกพา • %.1f / 25"%plan.get("can75",0.),"เติมจากถังพกพา"])
		var stats=info if info.size()==10 else [0,0,0,0,0,0,100,100,100]
		w.journey.chat.fit(w,p+Vector2(18,185),"เครื่อง %d%% • ประตู %d%% • กระจก %d%%"%[stats[6],stats[7],stats[8]],515,20,mint)
	if section==3:
		var site=outposts.here(w)
		summary+="   •   ฐานย่อย %d/4"%outposts.sites.size()
		if site!=null:
			labels[15]="ดูฐานย่อย" if site in outposts.sites else "ยึด • 100 อิทธิพล + 3 อะไหล่ในคลัง"
			hint=outposts.LABEL[outposts.item(w,site)]+" ต่อวัน • เขตปลอดภัย 16 ม."
		elif outposts.sites.is_empty(): hint="ยึดฐานย่อยในโรงพยาบาล ร้านอาหาร ปั๊ม หรือสถานีตำรวจ • จุดส่งเสบียงกลางแจ้งห่างฐาน 19 ม."
	if section==0 and outposts.covers(w,vehicle.p,true):
		hint="น้ำมันสำรอง %d%% • เมื่อหมด ใช้อะไหล่ 1 ชิ้น"%outposts.fuel
	for i in GROUPS[section]:
		w.chip(rect(w,i),labels[i])
	UI.box(w.hud,Rect2(p+Vector2(-548,230),Vector2(1096,71)),Color("102126"))
	UI.label(w.hud,w.ui_font,Rect2(p+Vector2(-527,230),Vector2(1054,71)),reply if reply!="" else hint,21,UI.GOLD if reply!="" else UI.PALE,HORIZONTAL_ALIGNMENT_LEFT)
