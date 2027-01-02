extends RefCounted

const GOLD=Color("ffce84")
const MINT=Color("8ae0bd")
const RED=Color("ff9982")
const GREY=Color("a7bdc1")
var shown=false
var chosen=-1
var note=""
var still=0.
var fraction=0.
var changed={}
var trade=preload("res://handover.gd").new()

func save(w):
	var profiles={}
	for g in w.guards:
		if g.bio.has("weapon80") or changed.has(g.id) or g.bio.job>=6 or g.bio.has("injury") or infected(g.bio): profiles[g.id]=g.bio.duplicate(true)
	return profiles

func restore(w,profiles):
	for id in profiles:
		var g=w.guards[id]
		set_person(w,g,profiles[id].duplicate(true))

func set_person(w,g,bio):
	changed[g.id]=true
	w.people[g.id+1]=bio
	g.bio=bio
	g.title=bio.name
	var before=g.body
	var doctor=before==w.medic
	g.body=w.actor(g.p,true,g.id+1)
	g.tool.reparent(g.body,false)
	g.arms=[]
	for node in g.body.get_children():
		if node.has_meta("arm"):
			g.arms.append(node)
			node.set_meta("original",node.transform)
	if doctor:
		w.medic=g.body
		if bio.job==2: w.mark_medic()
	before.visible=false
	before.queue_free()

func role(w,bio,id):
	if bio.get("founder",false): return w.journey.VOCATIONS[bio.perk]
	return w.ROLES[bio.get("origin_id",id)] if bio.get("origin_id",id)<7 else w.skills.profession(bio)

func infected(b):
	return b.get("fever",0.)>0.

func remaining(b):
	return maxf(b.get("injury",0.),b.get("fever",0.))

func resting(g):
	return g.joined and (infected(g.bio) or g.order=="base" and remaining(g.bio)>0)

func has_ward(w):
	return w.clinic if w.camp==w.HOME else w.level(0)>0

func ward(w):
	return w.HOME+Vector2(1.4,1) if w.camp==w.HOME else w.pad_at(w.camp,0)

func coma(g):
	return g.joined and g.hp<=0 and g.order!="retired"

func treatment(w):
	return can_admit(w,null) and (remaining(w.people[0])>0 or w.hp<w.skills.max_hp(w)) and w.activities.near(w,ward(w)) and w.player.distance_to(ward(w))<=1.65

func bed(w,g):
	if g.get("bed_site")==w.camp and g.get("medical")==has_ward(w): return
	g.bed_site=w.camp
	g.medical=has_ward(w)
	var center=ward(w) if g.medical else w.camp
	var best=null
	var score=INF
	for x in range(-5,6):
		for y in range(-5,6):
			var q=(center+Vector2(x,y)).round()
			if not w.floor_clear(q) or not w.floor_clear(q+Vector2.UP*.76) or not w.floor_clear(q+Vector2.DOWN*.76): continue
			if w.camp!=w.HOME and not w.homestead.inside(w,w.camp,q): continue
			if w.guards.any(func(a):return a!=g and coma(a) and absf(a.p.x-q.x)<1. and absf(a.p.y-q.y)<2.): continue
			var cost=q.distance_squared_to(center)+(20 if q.distance_to(w.camp)<1.3 or w.occupied_by_actor(q,g.body) else 0)
			if cost<score:
				best=q
				score=cost
	g.p=best if best!=null else center+Vector2(.9*(g.id%3-1),1.+2*int(g.id/3))
	g.body.position=w.pos(g.p)
	w.aftermath.remove_patient(g)

func stabilize(w,g):
	if not coma(g): return
	if w.homestead.alarm or w.danger(g.p) or w.player.distance_to(g.p)>3.5:
		note="เข้าใกล้เตียงในช่วงปลอดภัยก่อน"
		return
	if not can_admit(w,g) or w.stash.get("Medkit",0)<1 or (needs_dose(g.bio) and w.stash.get("Cure",0)==0 and w.stash.get("Medkit",0)<2):
		note="ต้องมีเตียงและชุดยาในคลัง • ผู้ติดเชื้อใช้ยาเพิ่มอีก 1"
		return
	dose(w,g)
	w.supply.withdraw(w,"Medkit",1)
	wake(w,g)
	note=g.title+" ฟื้นแล้ว • ยังต้องรักษาบาดแผล"
	if w.auto_save: w.checkpoint()

func wake(w,g):
	g.erase("admitted")
	g.hp=24
	g.down=0.
	g.erase("bed_site")
	g.body.visible=true
	g.task="ฟื้นจากโคม่า"
	g.order="wait" if w.camp==w.HOME else "base"
	g.watch=g.p
	g.goal=null
	var q=w.free_place(g.p,g.body)
	if q!=null: g.p=q
	g.body.position=w.pos(g.p)
	w.aftermath.remove_patient(g)
	wound(w,g,24)
	w.notice=g.title+" ฟื้นจากโคม่าแล้ว"
	w.notice_time=3.

func critical(w,g,dt):
	if g.life.job>=0 or g.active: w.end_shift(g)
	g.in_car=false
	g.order="base" if w.camp!=w.HOME else "wait"
	g.body.visible=false
	g.task="โคม่า • นอนเตียง"
	bed(w,g)
	if can_admit(w,g) and not w.homestead.alarm and not w.danger(g.p) and dose(w,g):
		g.admitted=true
		g.down-=dt*speed(w)
		if g.down<=0.: wake(w,g)

func speed(w):
	var doc=w.command.doctor(w)
	return 2.25*(1.+w.skills.expertise(w,0,doc)) if doc!=null else 1.5

func status(w,b):
	var left=remaining(b)
	if left<=0: return "พร้อมออกภาคสนาม"
	var issue="ติดเชื้อ" if infected(b) else "บาดเจ็บ"
	if not has_ward(w): return issue+" • ยังไม่มีห้องพยาบาล"
	if needs_dose(b) and not medicine(w,b==w.people[0]): return issue+" • ขาดยา"
	return issue+" • "+w.construction.duration_text(left/speed(w))

func cap(w,g=null):
	var b=w.people[0] if g==null else g.bio
	return w.skills.max_hp(w,g)-int(b.get("loss",0))

func wound(w,g,damage,strain=-1):
	var b=w.people[0] if g==null else g.bio
	var health=w.hp if g==null else g.hp
	var lost=w.skills.max_hp(w,g)-maxi(1,int(health))
	b.loss=mini(lost,mini(35,int(b.get("loss",0))+maxi(1,ceili(damage*.55))))
	b.injury=minf(240.,maxf(60.,b.get("injury",0.)+damage*4.))
	if strain>=0 and damage>0:
		b.exposure=mini(100,b.get("exposure",0)+[8,12,16][clampi(strain,0,2)])
		if b.exposure>=100:
			if not infected(b): b.dosed=false
			b.fever=360.
			if g==null:
				w.notice="ติดเชื้อ • ต้องใช้ยา 1 ชุดเมื่อเริ่มรักษา"
				w.notice_time=6.
			elif g.joined and w.camp!=w.HOME:
				w.end_shift(g)
				g.order="base"
				g.goal=w.camp
				g.task="กลับไปรักษาเชื้อ"

func recover(w,g,dt,rate):
	if not has_ward(w) or w.homestead.alarm or (g!=null and coma(g)): return
	if g==null and (w.activities.active!=6 or not treatment(w)): return
	if g!=null and g.p.distance_to(ward(w))>3.5: return
	var b=w.people[0] if g==null else g.bio
	var minutes=dt*w.GAME_MINUTES_PER_SECOND*rate
	var prev=remaining(b)
	if prev<=0 or not can_admit(w,g) or not dose(w,g): return
	b.injury=maxf(0.,b.get("injury",0.)-minutes)
	b.fever=maxf(0.,b.get("fever",0.)-minutes)
	var finished=remaining(b)<=0
	if b.injury<=0: b.loss=0
	if finished:
		b.exposure=0
		b.erase("dosed")
	if g==null:
		fraction+=minutes*.5
		w.hp=w.skills.max_hp(w) if finished else mini(cap(w),int(w.hp)+int(fraction))
		fraction-=floorf(fraction)
	else:
		g.hp=w.skills.max_hp(w,g) if finished else minf(cap(w,g),g.hp+minutes*.5)
	if finished:
		w.notice=b.name+" หายดีแล้ว"
		w.notice_time=3.

func safe(w):
	return treatment(w) and not w.driving and not w.danger(w.player) and not w.homestead.alarm

func hero_tick(w,dt,moving):
	if w.activities.active!=6 or moving or not safe(w):
		still=0.
		fraction=0.
		return
	still+=dt
	if remaining(w.people[0])>0:
		recover(w,null,dt,speed(w))
	else:
		fraction+=dt*speed(w)*2.
		w.hp=mini(w.skills.max_hp(w),int(w.hp)+int(fraction))
		fraction-=floorf(fraction)
	if not treatment(w): w.activities.stop(w)

func care(w,g,dt):
	if not resting(g) or coma(g) or not has_ward(w) or w.homestead.alarm: return false
	if w.camp==w.HOME:
		if g.p.distance_to(ward(w))>3. or w.danger(g.p) or not can_admit(w,g): return false
		g.admitted=true
		g.task="พักที่คลินิก"
		recover(w,g,dt,1.)
		if not resting(g): g.erase("admitted")
		return true
	if not can_admit(w,g):
		if g.life.job==0: w.end_shift(g)
		return false
	if g.life.job!=0:
		w.end_shift(g)
		w.begin_shift(g,0)
	if not g.active:
		g.task="ไปพักรักษา"
		if not w.walk_to_duty(g,dt): return true
		g.p=g.life.target
		g.body.position=w.pos(g.p)
		g.active=true
		w.prepare_pose(g)
	g.life.time=fmod(g.life.time+dt,w.shift_length(g))
	w.animate_duty(g)
	g.task= "แยกพักรักษาเชื้อ" if infected(g.bio) else "พักฟื้นบาดแผล"
	if g.life.job==0 and w.supply.on_site(w,g) and g.p.distance_to(ward(w))<=3.5 and not w.homestead.alarm:
		g.life.energy=minf(w.skills.max_energy(w,g),g.life.energy+.65*dt)
		recover(w,g,dt,speed(w))
	if not resting(g): w.end_shift(g)
	return true

func reason(w,g):
	if coma(g): return "โคม่า • ยังสลับตัวไม่ได้"
	if w.camp==w.HOME: return "ยึดฐานก่อนสลับตัว"
	if not w.homestead.inside(w,w.camp,w.city.surface(w.player)): return "กลับเข้าฐานก่อน"
	if w.driving or w.searching!=null or not w.openings.vault.is_empty(): return "ลงจากรถและหยุดกิจกรรมก่อน"
	if not w.supply.on_site(w,g): return "สมาชิกยังไม่พร้อมที่ฐาน"
	if w.homestead.alarm or w.danger(w.player) or w.danger(g.p): return "เคลียร์ภัยใกล้ตัวก่อน"
	if infected(g.bio) and has_ward(w): return "ต้องพักจนหายจากการติดเชื้อ"
	if g.hp<30: return "บาดเจ็บหนัก • รอให้ชีวิตถึง 30"
	return ""

func handover(w,k):
	if w.camp==w.HOME or not w.activities.allowed(w): return false
	var upstairs=k==7 and w.loft.at_bed(w,w.player)
	var next=null
	for g in w.members():
		if g.life.job in [0,6] or g.life.has("trip") or resting(g) or reason(w,g)!="": continue
		if next==null or g.hp+g.life.energy>next.hp+next.life.energy: next=g
	if next==null or k==6 and not dose(w,null): return false
	if not switch_to(w,next,false): return false
	if upstairs:
		next.p=w.loft.down[w.loft.rooms[w.camp]].exit
		next.next=next.p
		next.upstairs_rest=true
	if k==6 and remaining(next.bio)<=0:
		next.bio.injury=maxf(1.,(w.skills.max_hp(w,next)-next.hp)*w.GAME_MINUTES_PER_SECOND*.5)
	w.begin_shift(next,6 if k==7 else 0)
	next.life.target=next.p
	next.active=true
	w.prepare_pose(next)
	w.animate_duty(next)
	if w.auto_save: w.checkpoint()
	return true

func switch_to(w,g,save_now=true):
	note=reason(w,g)
	if note!="": return false
	w.activities.stop(w)
	w.end_shift(g)
	var old=w.people[0].duplicate(true)
	if not old.has("origin_id"): old.founder=true
	old.mood=old.get("mood",70.)
	var current=g.bio.duplicate(true)
	if not current.has("origin_id") and not current.get("founder",false): current.origin_id=g.id
	current.mood=g.life.mood
	current.duty=g.life.preference
	var last=w.player
	var health=w.hp
	var food=w.food
	var energy=w.energy
	var xp=w.xp.duplicate()
	var paths=w.skills.branches.duplicate()
	var ranks=w.skills.mastery.duplicate()
	w.people[0]=current
	w.player=g.p
	w.hp=maxi(1,int(g.hp))
	w.food=g.life.food
	w.energy=g.life.energy
	w.xp=w.skills.FIELDS.map(func(key):return g.life[key])
	w.skills.branches=g.life.branches.duplicate()
	w.skills.mastery=g.life.mastery.duplicate()
	g.p=last
	g.hp=health
	g.life.food=food
	g.life.energy=energy
	g.life.mood=old.mood
	g.life.branches=paths
	g.life.mastery=ranks
	g.life.preference=old.get("duty",-1)
	for i in 5: g.life[w.skills.FIELDS[i]]=xp[i]
	set_person(w,g,old)
	g.home=w.camp
	g.order="base"
	g.watch=g.p
	g.goal=w.camp
	g.next=g.p
	g.hit=0.
	g.task="พักฟื้น" if resting(g) else "อยู่ที่ฐาน"
	g.visited.clear()
	if g.body==w.medic: w.stationed=true
	w.personal.exchange(w,g)
	w.succession.refresh(w)
	fraction=0.
	still=0.
	shown=false
	w.team_open=false
	w.notice="กำลังเล่นเป็น "+current.name+"   •   "+old.name+" อยู่ที่ฐาน"
	w.notice_time=4.
	w.hud.queue_redraw()
	if save_now and w.auto_save: w.checkpoint()
	return true

func button(w,i):
	var p=w.hud.size*.5
	if i==-1: return w.hub.tab(w,2) if not shown else Rect2(p+Vector2(-258,-308),Vector2(208,55))
	if i==-2: return Rect2(p+Vector2(46,170),Vector2(480,58))
	if i==-3: return Rect2(p+Vector2(46,86),Vector2(235,62))
	if i==-4: return Rect2(p+Vector2(291,86),Vector2(235,62))
	return Rect2(p+Vector2(-544,-220+i*44),Vector2(544,42))

func handle(w,e,key,tap):
	var pt=e.position if tap else Vector2(-999,-999)
	if shown and trade.shown: return trade.input(w,w.members()[chosen],key,pt)
	if key==KEY_V or button(w,-1).has_point(pt):
		trade.shown=false
		shown=not shown
		note=""
		chosen=0
		w.hud.queue_redraw()
		return true
	if not shown: return false
	var team=w.members()
	for i in team.size():
		if key==KEY_1+i or button(w,i).has_point(pt):
			chosen=i
			note=""
	if chosen>=0 and chosen<team.size():
		var g=team[chosen]
		if key==KEY_ENTER or button(w,-2).has_point(pt): switch_to(w,g)
		elif key==KEY_G or button(w,-4).has_point(pt):
			note=trade.blocked(w,g)
			if note=="":
				trade.shown=true
				trade.cursor=0
				trade.message=""
		elif key==KEY_R or button(w,-3).has_point(pt):
			if coma(g): stabilize(w,g)
			elif w.camp==w.HOME: note="ต้องมีฐานก่อน"
			elif not has_ward(w): note="ต้องสร้างห้องพยาบาลก่อน • พักธรรมดาฟื้นเฉพาะกำลัง"
			elif g.in_car or g.hp<=0: note="สมาชิกยังไม่พร้อม"
			else:
				g.life.preference=-1
				w.give_order(g,"base")
				note="เรียก "+g.title+" กลับฐานเพื่อพักแล้ว"
	w.hud.queue_redraw()
	return true

func draw(w,p):
	var list=w.members()
	if trade.shown:
		trade.draw(w,list[chosen],p)
		return
	w.chip(button(w,-1),"กลับ [V]")
	w.label_at(p+Vector2(-540,-270),"เลือกผู้รอดชีวิต",24,GOLD)
	w.journey.chat.fit(w,p+Vector2(-26,-269),w.people[0].name+"  /  "+status(w,w.people[0]),402,19,MINT)
	for i in list.size():
		var g=list[i]
		var r=button(w,i)
		w.hud.draw_rect(r,Color("3a5149") if chosen==i else Color("192f34"))
		w.tailor.cast.picture(w.hud,g.bio.face,Rect2(r.position+Vector2(3,1),Vector2(40,40)))
		w.label_at(r.position+Vector2(65,32),str(i+1)+"  "+g.title,19,TEXT_COLOR)
		var msg="โคม่า • นอนเตียง" if coma(g) else status(w,g.bio) if w.supply.on_site(w,g) else "อยู่นอกฐาน"
		w.journey.chat.fit(w,r.position+Vector2(240,32),msg,295,17,RED if infected(g.bio) else MINT)
	if list.is_empty():
		w.label_at(p+Vector2(-508,-148),"ชวนผู้รอดชีวิตเข้าชุมชนก่อน",22,GREY)
		return
	var g=list[chosen]
	w.tailor.cast.picture(w.hud,g.bio.face,Rect2(p+Vector2(46,-216),Vector2(119,119)))
	w.label_at(p+Vector2(188,-178),g.title+"  •  "+w.skills.profession(g.bio),24,GOLD)
	w.label_at(p+Vector2(188,-135),"ชีวิต %d/%d    กำลัง %d    อิ่ม %d"%[g.hp,w.skills.max_hp(w,g),g.life.energy,g.life.food],18,MINT)
	w.label_at(p+Vector2(46,-52),status(w,g.bio)+"    /    รับเชื้อ %d%%"%g.bio.get("exposure",0),19,TEXT_COLOR)
	var info="คลินิกสถานี" if w.camp==w.HOME else "ห้องพยาบาลระดับ %d • เตียง %d/%d"%[w.level(0),occupied(w),capacity(w)]
	if not has_ward(w): info="ยังไม่มีห้องพยาบาล • ใช้ชุดยาปฐมพยาบาลได้"
	if coma(g): info="โคม่า • "+("ฟื้นใน %d วินาทีเมื่อปลอดภัย"%ceili(g.down/speed(w)) if has_ward(w) else "ต้องสร้างห้องพยาบาลหรือใช้ชุดยาที่เตียง")
	w.journey.chat.fit(w,p+Vector2(46,-9),info,484,17,GREY)
	w.journey.chat.fit(w,p+Vector2(46,39),w.personal.summary(w,g),485,18,MINT)
	w.chip(button(w,-3),"ช่วยฟื้น • ชุดยา 1 [R]" if coma(g) else "เรียกกลับไปพัก [R]")
	w.chip(button(w,-4),"ส่งของ [G]")
	w.chip(button(w,-2),"สลับมาเล่นคนนี้ [Enter]" if reason(w,g)=="" else reason(w,g))
	w.label_at(p+Vector2(45,271),note if note!="" else "ปิดเมนูเพื่อให้เวลาพักเดินต่อ",17,GOLD)

const TEXT_COLOR=Color("f3f3e8")

func needs_dose(b):
	return infected(b) and not b.get("dosed",false)

func medicine(w,hero):
	return w.stash.get("Cure",0)>0 or w.stash.get("Medkit",0)>0 or (hero and (w.kits>0 or w.stock.counts.Cure>0))

func dose(w,g):
	var b=w.people[0] if g==null else g.bio
	if not needs_dose(b): return true
	if not medicine(w,g==null): return false
	if w.supply.withdraw(w,"Cure",1)==0 and w.supply.withdraw(w,"Medkit",1)==0:
		if g!=null: return false
		if w.stock.counts.Cure>0: w.stock.counts.Cure-=1
		else: w.kits-=1
	b.dosed=true
	return true

func used(w,except=null):
	var n=int(except!=null and w.activities.active==6)
	for a in w.guards:
		if a==except or not a.joined: continue
		if a.life.job==0 and (remaining(a.bio)>0 or a.hp<84) or a.get("admitted",false): n+=1
	return n

func occupied(w):
	return used(w)+int(w.activities.active==6)

func capacity(w):
	if w.camp==w.HOME: return int(w.clinic)
	return w.level(0)+int(w.level(0)>0 and w.daily.MEDICAL in w.daily.addons(w))

func can_admit(w,g):
	if not has_ward(w): return false
	var b=w.people[0] if g==null else g.bio
	if needs_dose(b) and not medicine(w,g==null): return false
	return used(w,g)<capacity(w)
