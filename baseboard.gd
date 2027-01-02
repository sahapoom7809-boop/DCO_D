extends RefCounted

# Operations are indexed by facility, independent from the building queue.
const RECIPES=[
	["Food",2,"Medkit",1,120,"ปรุงชุดปฐมพยาบาล"],
	["Parts",1,"Food",3,180,"เร่งเก็บเกี่ยว"],
	["Parts",1,"Pistol rounds",16,120,"ประกอบกระสุนปืนพก"],
	["Parts",1,"Rifle rounds",10,180,"ประกอบกระสุนไรเฟิล"],
	["Pistol rounds",12,"Parts",1,120,"แยกโลหะจากกระสุน"]
]
const NAMES={"Food":"อาหาร","Medkit":"ยา","Parts":"อะไหล่","Pistol rounds":"กระสุนปืนพก","Rifle rounds":"กระสุนไรเฟิล"}
const GOLD=Color("ffca77")
const MINT=Color("86debe")
const TEXT=Color("e5ede6")
const GREY=Color("a9bebc")
const RED=Color("fa9681")
var batches={}
var overview=false
var selected=-1
var cursor=0
var note=""

func open(w):
	overview=true
	var keys=w.forts[w.camp].levels.keys()
	pick(w,keys.front() if keys.size() else -1)

func restore(w,data):
	batches={}
	for k in RECIPES.size():
		var v=data.get(k,0.)
		if k==2 and v>0:
			w.supply.store(w,"Parts",1)
			continue
		if w.level(k)>0 and (v is int or v is float) and v>0 and v<=RECIPES[k][4]: batches[k]=float(v)

func worker(w,k):
	for g in w.members():
		if g.life.job==k and g.active and (k!=3 or w.rooms.at_station(w,g.p,3)) and w.supply.on_site(w,g) and not (k==0 and w.recovery_team.resting(g)): return g
	return null

func speed(w,k):
	var g=worker(w,k)
	var manual=1. if w.activities.active==k and (k!=3 or w.rooms.at_station(w,w.player,3)) else 0.
	manual*=1.+w.skills.expertise(w,k)
	if g==null: return manual
	return manual+1.25+.05*w.rank_of(g.life.work)+w.skills.expertise(w,k,g)

func refund(w):
	for k in batches:
		var r=RECIPES[k]
		w.supply.store(w,r[0],r[1])
	batches.clear()

func yield_count(w,k):
	var value=RECIPES[k][3]
	if k not in [2,3]: return value
	if k==3 and w.ops.plan.lead==0: value+=6
	value+=(w.level(k)-1)*2
	return value

# Charge a recipe only once, when the operator actually reaches the station.
func start_staffed(w):
	for g in w.members():
		var k=g.life.job
		if not g.active or k not in [0,1,3,4,5] or k in batches: continue
		if w.level(k)<1 or g.order!="base" or not w.supply.on_site(w,g): continue
		if w.recovery_team.resting(g) or w.recovery_team.coma(g) or g.hp<84: continue
		if not w.rooms.at_station(w,g.p,k): continue
		if k==5:
			if w.radio_delay<=0. and not w.managing:
				w.scan_radio(g)
				w.radio_delay=maxf(10.,w.radio_delay)
			continue
		if k==4 and can_repair(w,g): continue
		var r=RECIPES[k]
		var reserve=24 if k==4 else w.members().size()+1 if k==0 else 0
		if r[0]=="Parts": reserve=maxi(reserve,w.construction.upkeep.reserve)
		if w.stash.get(r[0],0)<r[1]+reserve: continue
		w.supply.withdraw(w,r[0],r[1])
		batches[k]=float(r[4])

func tick(w,dt):
	if w.homestead.alarm or dt<=0.: return
	start_staffed(w)
	if batches.is_empty(): return
	var done=[]
	for k in batches.keys():
		batches[k]-=dt*w.GAME_MINUTES_PER_SECOND*speed(w,k)
		if batches[k]>0: continue
		var r=RECIPES[k]
		var units=yield_count(w,k)
		var contributor=worker(w,k)
		if contributor!=null: w.skills.work(w,k,2,contributor)
		if w.activities.active==k:
			w.activities.stop(w)
			w.skills.work(w,k,2)
		w.supply.store(w,r[2],units)
		if k==3:
			w.supply.store(w,"Pistol rounds",8+4*w.level(3))
			w.supply.store(w,"Shells",2+w.level(3))
			done.append("ปืนพก +%d • ลูกซอง +%d"%[8+4*w.level(3),2+w.level(3)])
		done.append(NAMES[r[2]]+" +"+str(units))
		batches.erase(k)
	if not done.is_empty():
		w.notice="ส่งเข้าคลังฐานแล้ว • "+"   ".join(done)
		w.notice_time=3.
		if w.auto_save: w.checkpoint()

func order(w,k):
	if k==2:
		w.managing=false
		w.daily.rest(w)
		return
	if not w.near_store() or w.level(k)<1: return
	if k==5:
		if w.radio_delay<=0: w.scan_radio()
		note=w.radio_message if w.radio_delay<=0 else "กำลังรอสัญญาณ"
		return
	if batches.has(k):
		note="รอรอบผลิตนี้เสร็จก่อน"
		return
	if w.homestead.alarm:
		note="ป้องกันฐานก่อนเริ่มรอบใหม่"
		return
	var r=RECIPES[k]
	if w.stash.get(r[0],0)<r[1]:
		note="คลังขาด"+NAMES[r[0]]+"อีก %d • ฝากของที่คลัง [Tab]"%(r[1]-w.stash.get(r[0],0))
		return
	w.stash[r[0]]-=r[1]
	if w.stash[r[0]]==0: w.stash.erase(r[0])
	batches[k]=float(r[4])
	note="สั่งผลิตแล้ว • ไปที่"+w.FAC[k]+" และกดช่วยผลิต หรือส่งคนไปทำ"
	if w.auto_save: w.checkpoint()

func staff(w):
	return w.members().filter(func(g):return w.supply.on_site(w,g))

func pick(w,k):
	selected=k
	cursor=0
	note=""
	var best=-1
	var crew=staff(w)
	for i in crew.size():
		var g=crew[i]
		var score=w.rank_of(g.life.work)+(10 if w.skills.JOB_OUTPUT[g.bio.job]==k else 0)
		if g.order=="base" and g.life.preference==k: score+=100
		if score>best:
			best=score
			cursor=i

func assign(w):
	var crew=staff(w)
	if crew.is_empty() or selected<0 or w.level(selected)<1: return
	var g=crew[cursor%crew.size()]
	if w.recovery_team.resting(g) and w.recovery_team.can_admit(w,g):
		note=g.title+" • "+w.recovery_team.status(w,g.bio)
		return
	if g.life.preference==selected and g.order=="base":
		g.life.preference=-1
		note=g.title+" • กลับไปเลือกงานอัตโนมัติ"
	else:
		for other in w.members():
			if other.life.preference==selected: other.life.preference=-1
			if other.life.job==selected and other!=g and (selected!=0 or other.hp>=84): w.end_shift(other)
		g.life.preference=selected
		w.give_order(g,"base")
		note=g.title+" • ประจำ"+w.FAC[selected]
	if w.auto_save: w.checkpoint()

func point(w,x,y):
	return w.hud.size*.5+Vector2(x,y)

func button(w,id):
	var p=w.hud.size*.5
	match id:
		"upkeep": return Rect2(p+Vector2(278,-229),Vector2(287,48))
		"back": return Rect2(p+Vector2(292,-353),Vector2(217,46))
		"build": return Rect2(p+Vector2(-569,256),Vector2(276,58))
		"sleep": return Rect2(p+Vector2(-280,256),Vector2(263,58))
		"stock": return Rect2(p+Vector2(-4,256),Vector2(274,58))
		"close": return Rect2(p+Vector2(283,256),Vector2(284,58))
		"invite": return Rect2(p+Vector2(33,-63),Vector2(510,34))
		"intel": return Rect2(p+Vector2(33,-26),Vector2(247,48))
		"checkin": return Rect2(p+Vector2(288,-26),Vector2(255,48))
		"start": return Rect2(p+Vector2(33,30),Vector2(510,52))
		"prev": return Rect2(p+Vector2(33,100),Vector2(60,55))
		"next": return Rect2(p+Vector2(483,100),Vector2(60,55))
		"staff": return Rect2(p+Vector2(33,165),Vector2(298,53))
		"up": return Rect2(p+Vector2(340,165),Vector2(203,53))
		_: return Rect2(p+Vector2(27,-103+int(id)*53),Vector2(522,48))

func scale_of(w):
	var f=w.forts[w.camp]
	var extent=1.
	for q in f.outline: extent=maxf(extent,absf(q.y))
	return 183./extent

func anchor(w,i):
	var slot=w.forts[w.camp].layout.find(i)
	var d=w.rooms.position(w,w.camp,slot)-w.camp
	if slot==5: d=Vector2(5,-5)
	if slot==2: d=Vector2(-1,-5)
	if slot in [0,3]: d.y=0
	if slot in [1,4]:
		d.y=4.9
		d.x=signf(d.x)*maxf(absf(d.x),2.6)
	return point(w,-290,8)+Vector2(d.x*maxf(1.12*scale_of(w),23.),d.y*maxf(14.,scale_of(w)))

func tile(w,k):
	return Rect2(anchor(w,k)-Vector2(53,29),Vector2(106,58))

func pending(w):
	var c=w.construction
	var ids=w.forts[w.camp].levels.keys()
	if not c.job.is_empty():
		for k in [c.job.kind]+c.pending:
			if k<6 and k not in ids: ids.append(k)
	return ids

func handle(w,e):
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	var pt=e.position if tap else Vector2(-500,-500)
	if key==KEY_B or button(w,"build" if overview else "back").has_point(pt):
		overview=not overview
		note=""
		w.hud.queue_redraw()
		return true
	if not overview: return false
	if key in [KEY_ESCAPE,KEY_E,KEY_R,KEY_TAB]: return false
	if button(w,"close").has_point(pt): w.managing=false
	elif button(w,"upkeep").has_point(pt):
		note=w.construction.upkeep.cycle(w)
	elif button(w,"sleep").has_point(pt):
		w.managing=false
		w.daily.rest(w)
	elif button(w,"stock").has_point(pt) or w.fort_rect(14).has_point(pt):
		w.managing=false
		w.toggle_pack()
	elif key>=KEY_1 and key<=KEY_6: pick(w,key-KEY_1)
	elif key==KEY_SPACE: pick(w,-1)
	else:
		var ids=pending(w)
		for i in 6:
			if tile(w,i).has_point(pt):
				pick(w,i)
				w.hud.queue_redraw()
				return true
		if selected<0:
			for k in 6:
				if button(w,k).has_point(pt): pick(w,k)
		elif button(w,"up").has_point(pt) or key==KEY_U:
			var c=w.construction
			if w.level(selected)>=3: note="อัปเกรดถึงระดับสูงสุดแล้ว"
			elif c.position_of(selected)>=0: note="มีรายการนี้อยู่แล้ว"
			elif not w.level(selected) and w.daily.full(w,selected): note="ไม่มีพื้นที่ก่อสร้างเหลือ"
			else:
				w.improve(selected)
				note=w.notice
		elif w.level(selected)>0:
			var crew=staff(w)
			if selected==5 and button(w,"invite").has_point(pt): note=w.invite_contact()
			elif selected==5 and button(w,"intel").has_point(pt):
				var threats=w.outbreak.roaming.groups
				var closest=INF
				for group in threats: closest=minf(closest,w.camp.distance_to(group.p))
				var count=w.enemies.filter(func(e):return e.p.distance_to(w.camp)<42.).size()
				note="รอบฐาน %d ตัว • บ้านติดเชื้อ %d หลัง • "%[count,w.outskirts.active.size()]+("ฝูงใกล้สุด %d ม."%roundi(closest) if closest<INF else "ไม่พบฝูง")
			elif selected==5 and button(w,"checkin").has_point(pt):
				var teams=w.patrol.leaders(w)
				note="ไม่มีทีมออกสำรวจ"
				if not teams.is_empty():
					var leader=teams[0]
					note=leader.title+" • "+w.patrol.status(leader.life.trip)+" • ระยะ %d ม."%roundi(leader.p.distance_to(w.camp))
			elif key==KEY_F or button(w,"start").has_point(pt): order(w,selected)
			elif key==KEY_ENTER or button(w,"staff").has_point(pt): assign(w)
			elif not crew.is_empty():
				if key==KEY_LEFT or button(w,"prev").has_point(pt): cursor=posmod(cursor-1,crew.size())
				if key==KEY_RIGHT or button(w,"next").has_point(pt): cursor=(cursor+1)%crew.size()
		elif button(w,"staff").has_point(pt): pick(w,-1)
	w.hud.queue_redraw()
	return true

func title(w,x,y,s,sz=20,col=TEXT,width=520):
	w.journey.chat.fit(w,point(w,x,y),s,width,sz,col)

func chip(w,id,s,on=true):
	var r=button(w,id)
	var c=GOLD if on else GREY
	w.hud.draw_rect(r,Color("344540") if on else Color("1c3035"))
	w.hud.draw_rect(r,c,false,1)
	var size=19
	while size>14 and w.ui_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>r.size.x-14: size-=1
	w.hud.draw_string(w.ui_font,r.position+Vector2(0,r.size.y*.5+7),s,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,size,c)

func plan(w):
	var f=w.forts[w.camp]
	var h=w.hud
	var mid=point(w,-290,18)
	var scale_map=scale_of(w)
	var outline=PackedVector2Array()
	for q in f.outline: outline.append(mid+q*scale_map)
	h.draw_colored_polygon(outline,Color("28423a"))
	h.draw_circle(mid+Vector2.DOWN*f.r*scale_map,7,GOLD)
	h.draw_polyline(outline,Color("afac88"),4,true)
	w.defense.wire.mark(w,mid,scale_map)
	var edge=w.rooms.extents(w.SITES.find(w.camp))
	var span=f.width
	var boxes=[Rect2(-edge,-2,edge-span,4),Rect2(-2,-5,4,3),Rect2(2,-6,4,4),Rect2(span,-2,edge-span,4),Rect2(-span,-2,span*2,4)]
	for rect in boxes:
		var r=Rect2(mid+rect.position*scale_map,rect.size*scale_map)
		h.draw_rect(r,Color("685445") if rect.size.x==span*2 else Color("504f42"))
		h.draw_rect(r,GREY,false,1.8)
	for segment in f.dividers:
		h.draw_rect(Rect2(mid+(segment-w.camp)*scale_map-Vector2.ONE*scale_map*.22,Vector2.ONE*scale_map*.44),Color("bcad87"))
	for door in f.doors: h.draw_circle(mid+(door-w.camp)*scale_map,4.,MINT)
	var ids=pending(w)
	for k in 6:
		var r=tile(w,k)
		var hue=GOLD if selected==k or w.construction.position_of(k)>=0 else MINT if w.level(k)>0 else GREY
		h.draw_rect(r,Color("493721") if selected==k else Color("0d2124ed"))
		h.draw_rect(r,hue,false,2. if selected==k else 1.)
		h.draw_string(w.ui_font,r.position+Vector2(0,23),w.FAC[k],HORIZONTAL_ALIGNMENT_CENTER,106,16,hue)
		var text="ระดับ %d"%w.level(k) if w.level(k) else "+ สร้าง" if not w.daily.full(w,k) else "พื้นที่เต็ม"
		if w.construction.position_of(k)>=0: text="กำลังสร้าง" if w.construction.position_of(k)==0 else "ในคิว"
		if batches.has(k):
			text="ผลิต %d%%"%int(100*(1.-batches[k]/RECIPES[k][4]))
			h.draw_rect(Rect2(r.position+Vector2(0,54),Vector2(106*(1.-batches[k]/RECIPES[k][4]),4)),GOLD)
		h.draw_string(w.ui_font,r.position+Vector2(0,46),text,HORIZONTAL_ALIGNMENT_CENTER,106,15,TEXT)
	for g in staff(w):
		var dot=mid+(g.p-w.camp)*scale_map
		h.draw_circle(dot,6,Color("102027"))
		h.draw_circle(dot,4,MINT)
	for e in w.enemies:
		if w.homestead.inside(w,w.camp,e.p): h.draw_circle(mid+(e.p-w.camp)*scale_map,5,RED)

func details(w):
	var k=selected
	var c=w.construction
	if k<0:
		title(w,32,-126,"เลือกอาคาร • ห้องกำหนดไว้แล้ว",23,GOLD)
		for i in 6:
			var status="ระดับ %d"%w.level(i) if w.level(i) else "สร้าง • อะไหล่ %d"%w.build_cost(i)
			if c.position_of(i)>=0: status="กำลังก่อสร้าง" if c.position_of(i)==0 else "รอคิว"
			chip(w,i,"%d    %s      /      %s"%[i+1,w.FAC[i],status],w.level(i)>0)
		return
	var n=w.level(k)
	var action="ระดับสูงสุด" if n==3 else ("อัปเกรด" if n else "สร้าง")+" • %d ชิ้น [U]"%w.build_cost(k)
	if c.position_of(k)>=0: action="อยู่ในคิวก่อสร้าง"
	chip(w,"up",action,n<3 and c.position_of(k)<0)
	title(w,33,-130,w.FAC[k]+"  •  "+w.rooms.LOCATION[w.forts[w.camp].layout.find(k)]+("   /   ระดับ %d"%n if n else "   /   ยังไม่ได้สร้าง"),25,GOLD)
	if not n:
		title(w,33,-79,w.EFFECT[k],21)
		title(w,33,-28,"อะไหล่ที่ใช้ได้ %d   •   เวลาพื้นฐาน 3 ชม."%c.budget(w,w.camp),19,MINT)
		title(w,33,20,"หากมีงานก่อสร้างอยู่ จะเพิ่มในคิวถัดไป",18,GREY)
		chip(w,"staff","เลือกอาคารอื่น [Space]")
		return
	var active=worker(w,k)
	var now="ทำงานอัตโนมัติ • "+active.title if active!=null else "ยังไม่มีคนประจำจุด"
	if active==null:
		for member in w.members():
			if member.life.preference==k and member.order=="base":
				now="มอบหมายให้ "+member.title
				break
	var output="รัศมี %d ม."%w.scan_radius() if k==5 else NAMES[RECIPES[k][2]]+" +%d ต่อรอบ"%w.output(k)
	if k==0: output="เตียงรักษา %d/%d"%[w.recovery_team.occupied(w),w.recovery_team.capacity(w)]
	if k==2: output="เตียงนอน %d/%d"%[w.daily.sleeping(w),w.daily.beds(w)]
	if k==3: output="ปืนพก +%d • ลูกซอง +%d"%[8+4*n,2+n]
	title(w,33,-88,output+"    /    "+now,18,MINT)
	if k==2:
		title(w,33,-36,"เตียงเดี่ยว 2 → สองชั้น 4 → 6 • เพิ่มเต็นท์แยกในลาน",18)
		chip(w,"start","นอนพัก [F]",w.daily.can_sleep(w))
	elif k==5:
		var contact=w.radio_contact()
		chip(w,"invite","เรียก "+contact.title+" มาที่ฐาน • เสี่ยงโจรดักฟัง" if contact!=null else "ค้นหาก่อนเรียกคนมาที่ฐาน",contact!=null)
		chip(w,"intel","ตรวจภัยรอบฐาน")
		chip(w,"checkin","ติดต่อทีมสำรวจ")
		chip(w,"start","ค้นหาผู้รอดชีวิต [F]" if w.radio_delay<=0 else "รออีก %d วินาที"%ceili(w.radio_delay),w.radio_delay<=0)
	else:
		var r=RECIPES[k]
		title(w,33,-51,r[5]+"  /  "+w.construction.duration_text(r[4])+" ตามเวลาเกม",19)
		title(w,33,-16,"ใช้%s %d จากคลัง   →   %s +%d"%[NAMES[r[0]],r[1],NAMES[r[2]],yield_count(w,k)],18,GREY)
		if batches.has(k):
			var pace=speed(w,k)
			var state="รอคนงาน • ไปที่จุดผลิตแล้วกดช่วย" if pace<=0 else "กำลังผลิต • เหลือ "+c.duration_text(batches[k]/pace)
			chip(w,"start","หยุดการผลิตระหว่างถูกบุก" if w.homestead.alarm else state,false)
		else: chip(w,"start","สั่งผลิตเอง [F]" if active==null else "รอวัตถุดิบ • ผลิตเอง [F]",w.stash.get(r[0],0)>=r[1] and not w.homestead.alarm)
	var crew=staff(w)
	if crew.is_empty():
		title(w,33,135,"ยังไม่มีสมาชิกคนอื่นอยู่ในฐาน",19,GREY)
		chip(w,"staff","รอสมาชิกกลับฐาน",false)
		return
	var g=crew[cursor%crew.size()]
	chip(w,"prev","‹")
	chip(w,"next","›")
	var expert=w.skills.JOB_OUTPUT[g.bio.job]==k
	title(w,110,119,g.title+"  /  "+w.skills.profession(g.bio)+"  •  งาน %d"%w.rank_of(g.life.work),18,MINT if expert else TEXT,362)
	title(w,110,148,("ตรงสาย   •   " if expert else "")+g.task+"   /   พลัง %d"%g.life.energy,16,GREY,362)
	chip(w,"staff","เลือกงานอัตโนมัติ [Enter]" if g.order=="base" and g.life.preference==k else "มอบหมายงาน [Enter]")

func draw(w):
	var h=w.hud
	var c=w.construction
	var f=w.forts[w.camp]
	h.draw_rect(Rect2(Vector2.ZERO,h.size),Color("03090dbe"))
	h.draw_rect(Rect2(point(w,-593,-341),Vector2(1186,682)),Color("0c1b21fc"))
	h.draw_rect(Rect2(point(w,-593,-341),Vector2(1186,4)),GOLD)
	title(w,-564,-291,w.shelters[w.camp]+"   /   ศูนย์บัญชาการ",27,GOLD,544)
	var crew=staff(w)
	var mood=0.
	for g in crew: mood+=g.life.mood
	var morale="ขวัญ %d"%roundi(mood/crew.size()) if crew.size() else "ยังไม่มีทีมในฐาน"
	title(w,17,-294,"อยู่ที่ฐาน %d/%d   •   "%[crew.size(),w.members().size()]+morale+"   •   อิทธิพล %d"%w.tenure.influence,20,MINT)
	title(w,-562,-248,"คลังฐาน     อาหาร %d     ยา %d     อะไหล่ %d     กระสุนปืนพก %d     ไรเฟิล %d"%[w.stash.get("Food",0),w.stash.get("Medkit",0),w.stash.get("Parts",0),w.stash.get("Pistol rounds",0),w.stash.get("Rifle rounds",0)],20,TEXT,850)
	title(w,308,-249,("กำลังถูกบุก" if w.homestead.alarm else "ประตู %d/%d"%[w.defense.health(w.camp),w.defense.maximum(w.camp)])+"   •   ป้อม %d"%c.total(w.camp),19,RED if w.homestead.alarm else GOLD,258)
	h.draw_rect(Rect2(point(w,-565,-229),Vector2(1130,48)),Color("203337"))
	var work="โบนัส  "+w.daily.bonus(w,w.camp)+"     •     สร้างเพิ่มที่ ชุมชน › โรงรถ / สิ่งก่อสร้าง › สร้างในลานฐาน"
	if not c.job.is_empty():
		var eta="หยุดชั่วคราว" if c.rate<=0 else "เสร็จราว "+c.finish_text(w,(c.job.total-c.job.done)/c.rate)
		work=c.name_of(w,c.job.kind)+"    %d%%   •   "%int(100*c.job.done/c.job.total)+eta
		for k in c.pending: work+="    ›    "+c.name_of(w,k)
	if c.job.is_empty() and c.upkeep.reserve>=0 and w.defense.needs_repair(w,w.camp):
		work="รั้วชำรุด • "+c.upkeep.status(w)
	elif c.job.get("maintenance84",false) and c.worker_name(w)!="":
		work+=" • "+c.worker_name(w)
	title(w,-549,-198,work,18,MINT,805)
	chip(w,"upkeep",c.upkeep.caption(),c.upkeep.reserve>=0)
	h.draw_rect(Rect2(point(w,7,-167),Vector2(558,400)),Color("152a30"))
	plan(w)
	details(w)
	if note!="": title(w,-564,246,note,17,GOLD,555)
	else: title(w,-291,204,w.daily.summary(w),17,GREY,250)
	chip(w,"build","ก่อสร้างและป้องกัน [B]")
	chip(w,"sleep","นอนพัก %d/%d [R]"%[w.daily.sleeping(w),w.daily.beds(w)])
	chip(w,"stock","เปิดคลังฐาน [Tab]")
	chip(w,"close","ปิดผัง [E]")
func ready_worker(w,g):
	return g.order=="base" and w.supply.on_site(w,g) and g.hp>=84 and g.life.energy>=28 and g.life.food>=34 and not w.recovery_team.resting(g) and w.patrol.shift(w,g)==0 and not w.homestead.alarm

func needs_doctor(w):
	return w.level(0)>0 and (w.activities.active==6 or w.members().any(func(a):return a.hp>0 and a.order=="base" and w.supply.on_site(w,a) and (a.hp<84 or w.recovery_team.resting(a)) and w.recovery_team.can_admit(w,a)))

func doctor(w):
	if w.camp==w.HOME or w.homestead.alarm: return null
	for g in w.members():
		if g.bio.job==2 and g.life.job==0 and g.active and ready_worker(w,g) and g.p.distance_to(w.recovery_team.ward(w))<=3.5: return g
	return null

func can_repair(w,g):
	return g.bio.job==1 and ready_worker(w,g) and w.level(4)>0 and not batches.has(4) and not w.driving and not w.patrol.away() and w.car_pos.distance_to(w.camp)<=28. and w.fleet.hp<w.fleet.HP[w.fleet.kind] and w.stash.get("ToolKit",0)+w.stash.get("ProKit",0)>0

func repair_car(w,g):
	if not can_repair(w,g) or not g.active or g.life.job!=4: return false
	var kit="ToolKit" if w.stash.get("ToolKit",0)>0 else "ProKit"
	if w.supply.withdraw(w,kit,1)!=1: return false
	if kit=="ProKit": w.fleet.motor.service(w.ops.car)
	w.fleet.motor.service(w.ops.car)
	w.fleet.hp=mini(w.fleet.HP[w.fleet.kind],w.fleet.hp+w.skills.service(w,g)+(35 if kit=="ProKit" else 0))
	w.bonds.news(w,g.title+" ซ่อมรถแล้ว • ชุดซ่อม −1")
	return true

func priority(w,g):
	if not ready_worker(w,g): return -1
	if g.bio.job==2 and needs_doctor(w):
		if not w.members().any(func(a):return a!=g and a.life.job==0 and a.bio.job==2 and a.hp>=84 and not w.recovery_team.resting(a)): return 0
	if can_repair(w,g) and w.available_job(4,g): return 4
	var best=-1
	for k in batches:
		if k==2 or not w.available_job(k,g): continue
		if w.skills.JOB_OUTPUT[g.bio.job]==k: return k
		if best<0: best=k
	return best

func advice(w):
	if w.camp==w.HOME: return ""
	var team=w.members()
	var want=[]
	if w.stash.get("Medkit",0)+w.stash.get("Cure",0)<2: want.append("ยา")
	if w.stash.get("Food",0)<team.size()+1: want.append("อาหาร")
	if w.supply.stored(w)<12: want.append("กระสุน")
	if want.is_empty(): return ""
	return "คลังใกล้หมด • แนะนำให้ส่งทีมสำรวจหา"+" / ".join(want)
