extends RefCounted

# Storage order is stable for existing saves. Display the four fundamentals
# in training order, followed by this person's own professional knowledge.
const ORDER = [2,1,3,0,4]
const TITLES = ["การยิง","ไหวพริบ","ความอึด","การต่อสู้","วิชาชีพ"]
const FIELDS = ["shots","sense","run","fight","work"]
const JOBS = ["เกษตรกรรม","ช่างกล","การแพทย์","เคมี","การสื่อสาร","โภชนาการ","การช่าง","คอมพิวเตอร์","สาธารณูปโภค","การจัดการชุมชน"]
const JOB_OUTPUT = [1,4,0,3,5,1,4,5,4,1]
const TRAIN = ["ยิงโดนเป้าหมาย","ค้นตู้ใหม่","เดินทางด้วยเท้า","โจมตีประชิดโดน","ซ่อม สร้าง ชวนคน และผลิตของ"]
const HABITS = ["นิ่งเมื่อเล็ง","ช่างสังเกต","ชอบวิ่ง","ซ้อมมวย","ชอบลงมือทำ"]
const WEAK = ["มือสั่น","ใจร้อน","เหนื่อยง่าย","ไม่ชอบปะทะ","ไม่ถนัดงานช่าง"]
const PATHS = [
	[["แม่นปืน","เพิ่มระยะยิง"],["ยิงเร็ว","ลดช่วงรอยิง"],["ยิงยับยั้ง","ชะงักนานขึ้น"],["เจาะเกราะ","ยิงแรงขึ้น"]],
	[["ค้นคล่อง","ใช้เวลาค้นน้อยลง"],["แยกชิ้น","ได้อะไหล่เพิ่ม"],["หาเสบียง","ได้อาหารเพิ่ม"],["ค้นยา","ได้ยาเพิ่ม"]],
	[["เร่งฝีเท้า","วิ่งเร็วขึ้น"],["วิ่งระยะไกล","ประหยัดกำลัง"],["ฟื้นตัว","ฟื้นกำลังเร็วขึ้น"],["ทรหด","เพิ่มกำลังสูงสุด"]],
	[["จู่โจม","โจมตีแรงขึ้น"],["ตั้งรับ","รับความเสียหายน้อยลง"],["สกัดกั้น","ทำให้ศัตรูชะงัก"],["ร่างกายเหล็ก","เพิ่มชีวิตสูงสุด"]]]
# Each professional path needs a working facility. [name, facility, output]
const TRADES = [
	[["พืชอาหาร",1,"Food"],["สมุนไพร",1,"Medkit"]],
	[["งานกลึง",4,"Parts"],["ช่างอาวุธ",3,"Rifle rounds"]],
	[["เวชปฏิบัติ",0,"Medkit"],["เวชฟื้นฟู",0,"Recovery"]],
	[["เคมีดินปืน",3,"Rifle rounds"],["เภสัชกรรม",0,"Medkit"]],
	[["ประสานเสบียง",5,"Food"],["เครือข่ายช่าง",5,"Parts"]],
	[["ถนอมอาหาร",1,"Food"],["อาหารฟื้นกำลัง",1,"Recovery"]],
	[["งานไม้",4,"Parts"],["งานโลหะ",3,"Rifle rounds"]],
	[["ระบบส่งข้อมูล",5,"Parts"],["ติดตามเวชภัณฑ์",5,"Medkit"]],
	[["ระบบไฟฟ้า",4,"Parts"],["ระบบน้ำสะอาด",1,"Recovery"]],
	[["จัดเสบียง",1,"Food"],["ดูแลขวัญทีม",5,"Morale"]]]
const FACILITIES = ["ห้องพยาบาล","แปลงผัก","ห้องนอน","โรงกระสุน","ลานรีไซเคิล","ศูนย์วิทยุ"]
const GOLD = Color("ffce83")
const MINT = Color("93d7c4")
const MUTED = Color("a9bdbe")
var branches = [0,0,0,0,0]
var mastery = [0.,0.,0.,0.,0.]
var shown = false
var history = false
var studying=false
var choice=-1
var feedback=""
var page = 0
var focus = 2

func profession(bio):
	return JOBS[bio.job]

func disposition(bio):
	return HABITS[bio.keen]+"  /  "+WEAK[bio.weak]

func initial(bio):
	var points = [0,0,0.,0,0]
	if not bio.has("origin_id"): points[[2,1,3,4,0,2][bio.perk]] = 16
	points[bio.keen] += 4
	return points

func seed_member(g):
	var life = g.life
	if not life.has("run"): life.run = (g.bio.face*7+g.id)%22
	if not life.has("sense"): life.sense = (g.bio.face*11+7)%21
	if not life.has("fight"): life.fight = (g.bio.face*5+g.id)%19
	if not life.has("branches"): life.branches = [0,0,0,0,0]
	if not life.has("mastery"): life.mastery = [0.,0.,0.,0.,0.]

func paths_of(g):
	return branches if g==null else g.life.branches

func ranks_of(g):
	return mastery if g==null else g.life.mastery

func points_of(w,g,i):
	return w.xp[i] if g==null else g.life[FIELDS[i]]

func path(bio,i,slot):
	if i==4: return slot
	var first = (bio.roll+7*i+bio.perk)%4
	return first if slot==0 else (first+1+(int(bio.roll/4)+i)%3)%4

func strength(i,g=null):
	return 0 if paths_of(g)[i]==0 else 1+mini(7,int(ranks_of(g)[i]/8))

func effect(i,type,g=null):
	return strength(i,g) if paths_of(g)[i]==type+1 else 0

func max_hp(w,g=null):
	return 100+3*w.rank_of(points_of(w,g,3))+5*effect(3,3,g)

func max_energy(w,g=null):
	return 100+4*w.rank_of(points_of(w,g,2))+6*effect(2,3,g)

func award(w,i,points,g=null):
	var bio = w.people[0] if g==null else g.bio
	var specialized = paths_of(g)[i]>0
	var old = ranks_of(g)[i] if specialized else points_of(w,g,i)
	if old>=56: return
	var rate = 1.35 if i==bio.keen else .75 if i==bio.weak else 1.
	if i==4 and w.instincts.temperament(bio)==5: rate*=1.25
	var added = minf(56.,old+points*rate)
	if specialized: ranks_of(g)[i] = added
	elif g==null: w.xp[i] = added
	else: g.life[FIELDS[i]] = added
	var n = w.rank_of(added)
	if w.rank_of(old)==n or g!=null and not g.joined: return
	var title = title_of(bio,i,paths_of(g)[i])
	w.notice = bio.name+"  •  "+title+"  %d/7"%n+("   เลือกสายที่ชุมชน" if n==7 and not specialized else "")
	w.notice_time = 3

func choose(w,g,i,slot):
	var selected = paths_of(g)
	if selected[i]!=0 or points_of(w,g,i)<56 or (g!=null and not g.joined): return
	var bio = w.people[0] if g==null else g.bio
	selected[i] = path(bio,i,slot)+1
	ranks_of(g)[i] = 0.
	if w.auto_save: w.checkpoint()

func title_of(bio,i,id):
	if id==0: return TITLES[i] if i!=4 else profession(bio)
	return PATHS[i][id-1][0] if i!=4 else TRADES[bio.job][id-1][0]

func supplies(i,g=null):
	var amount = effect(1,i,g)
	return 0 if amount==0 else 1+int(amount>=5)+int(amount==8)

func batch_bonus(w,k,g=null):
	if k not in [2,3]: return 0
	var bio=w.people[0] if g==null else g.bio
	var rank=w.rank_of(points_of(w,g,4))
	var extra=0
	if JOB_OUTPUT[bio.job]==k and rank>=3: extra=(3 if k==2 else 2)*(1+int(rank==7))
	var id=paths_of(g)[4]
	if k==3 and id>0:
		var trade=TRADES[bio.job][id-1]
		if trade[2]=="Rifle rounds" and w.level(trade[1])>0:
			extra+=4*(1+int(strength(4,g)>=4)+int(strength(4,g)==8))
	return extra

func output_bonus(w,g=null):
	var bio = w.people[0] if g==null else g.bio
	var job = JOB_OUTPUT[bio.job]
	if w.level(job)>0:
		var rank = w.rank_of(points_of(w,g,4))
		if rank>=3:
			var extra = 1+int(rank==7)
			match job:
				1: w.supply.store(w,"Food",extra)
				2,3: pass
				4: w.supply.store(w,"Parts",extra)
				0: w.supply.store(w,"Medkit",extra)
				5: w.radio_delay = maxf(0.,w.radio_delay-6.*extra)
	var id = paths_of(g)[4]
	if id==0: return
	var trade = TRADES[bio.job][id-1]
	if w.level(trade[1])==0: return
	var amount = 1+int(strength(4,g)>=4)+int(strength(4,g)==8)
	match trade[2]:
		"Food": w.supply.store(w,"Food",amount)
		"Parts": w.supply.store(w,"Parts",amount)
		"Medkit": w.supply.store(w,"Medkit",amount)
		"Rifle rounds": pass
		"Morale":
			for person in w.members(): person.life.mood=minf(100.,person.life.mood+amount*4)
		"Recovery":
			w.energy = minf(max_energy(w),w.energy+15*amount)
			for person in w.members():
				person.life.energy = minf(max_energy(w,person),person.life.energy+15*amount)

func tick_base(w):
	output_bonus(w)
	if not w.forts[w.camp].levels.is_empty(): award(w,4,2)
	for g in w.guards:
		if not g.joined or g.hp<=0 or w.recovery_team.resting(g): continue
		output_bonus(w,g)
		if w.level(JOB_OUTPUT[g.bio.job])>0: award(w,4,2,g)

func toggle_rect(w):
	if not shown: return w.hub.tab(w,4)
	return Rect2(w.hud.size/2+Vector2(182,-308),Vector2(196,55))

func row(w,i):
	return Rect2(w.hud.size/2+Vector2(-126,-236+70*ORDER.find(i)),Vector2(666,65))

func select_rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-130+342*i,209),Vector2(330,83))

func change_rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-542+198*i,232),Vector2(180,60))

func view_rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-542+[0,94,292][i],-31),Vector2([84,188,84][i],45))

func story_rect(w):
	return Rect2(w.hud.size/2+Vector2(-150,-308),Vector2(240,55))

func school(w,i):
	var mid=w.hud.size*.5
	if i==-1: return Rect2(mid+Vector2(104,-308),Vector2(68,55))
	if i==-2: return Rect2(mid+Vector2(-105,218),Vector2(612,58))
	return Rect2(mid+Vector2(-107+(i%2)*319,-159+int(i/2)*60),Vector2(298,51))

func train(w,g,i):
	if i not in range(JOBS.size()): return "เลือกวิชาชีพที่ต้องการ"
	var b=w.people[0] if g==null else g.bio
	if b.job==i: return "มีวิชาชีพนี้แล้ว"
	if paths_of(g)[4]!=0: return "เลือกสายเชี่ยวชาญแล้ว • ยังคงอาชีพเดิม"
	if w.stock.counts.get("WorkBook",0)<1: return "ต้องมีคู่มืออาชีพในกระเป๋าผู้เล่น 1 เล่ม"
	w.stock.counts.WorkBook-=1
	b.job=i
	if g!=null: w.recovery_team.changed[g.id]=true
	if w.auto_save: w.checkpoint()
	return "เรียน"+JOBS[i]+"แล้ว • คงระดับวิชาชีพเดิม"

func handle(w,e,key,tap):
	if shown and (key==KEY_U or tap and school(w,-1).has_point(e.position)):
		studying=not studying
		choice=-1
		feedback=""
		history=false
		w.hud.queue_redraw()
		return true
	if shown and (key==KEY_J or tap and story_rect(w).has_point(e.position)):
		studying=false
		history = not history
		w.hud.queue_redraw()
		return true
	if key==KEY_K or (tap and toggle_rect(w).has_point(e.position)):
		shown = not shown
		studying=false
		history = false
		page = 0
		if shown: w.fitting.reset(w,null)
		else: w.fitting.clear()
		w.hud.queue_redraw()
		return true
	if not shown: return false
	var roster = w.members()
	var g = null if page==0 else roster[page-1]
	if studying:
		for id in JOBS.size():
			if tap and school(w,id).has_point(e.position):
				choice=id
				feedback=""
		if key==KEY_ENTER or tap and school(w,-2).has_point(e.position):
			feedback=train(w,g,choice)
	for i in 3:
		if key==[KEY_A,KEY_V,KEY_D][i] or tap and view_rect(w,i).has_point(e.position):
			w.fitting.turn_view(i-1)
	for i in 2:
		if key==[KEY_LEFT,KEY_RIGHT][i] or (tap and change_rect(w,i).has_point(e.position)):
			choice=-1
			feedback=""
			page = posmod(page+2*i-1,roster.size()+1)
			w.fitting.reset(w,null if page==0 else roster[page-1])
		elif not studying and not history and (key==[KEY_Q,KEY_E][i] or tap and select_rect(w,i).has_point(e.position)):
			choose(w,g,focus,i)
	if studying:
		w.hud.queue_redraw()
		return true
	for i in 5:
		if key==KEY_1+i or (tap and row(w,ORDER[i]).has_point(e.position)): focus = ORDER[i]
	w.hud.queue_redraw()
	return true

func bonus(i,n,own):
	var effects = ["ลดช่วงยิง %d%%"%roundi(4.5*n),"ลดเวลาค้น %d%%"%roundi(6.5*n),"กำลัง +%d"%(4*n),"ชีวิต +%d"%(3*n),"เร่งผลิต %d%%"%(4*n)] if own else ["ลดช่วงยิง %d%%"%(5*n),"ลดเวลาค้น %d%%"%(6*n),"กำลัง +%d"%(4*n),"ชีวิต +%d"%(3*n),"งานเร็วขึ้น %d%%"%roundi(6.5*n)]
	return effects[i]

func describe(bio,i,id,tier):
	if i==4:
		var t = TRADES[bio.job][id]
		var qty = 1+int(tier>=4)+int(tier==8)
		var product = {"Morale":"ขวัญทีม +%d"%(qty*4),"Food":"อาหาร +%d"%qty,"Medkit":"ยา +%d"%qty,"Rifle rounds":"กระสุนยาว +%d"%(qty*4),"Parts":"อะไหล่ +%d"%qty,"Recovery":"กำลังทีม +%d"%(15*qty)}
		return FACILITIES[t[1]]+" • "+product[t[2]]
	var amount = 1+int(tier>=5)+int(tier==8)
	var details = [
		["ระยะยิง +%.1f ม."%(tier*.75),"ลดช่วงยิง %d%%"%(tier*4),"ชะงัก +%.2f วิ."%(tier*.06),"พลังยิง +%d"%(1+int(tier==8))],
		["ลดเวลาค้น %d%%"%(tier*4),"อะไหล่ +%d"%amount,"อาหาร +%d"%amount,"ยา +%d"%amount],
		["เร็วขึ้น %d%%"%(tier*2),"ประหยัดแรง %d%%"%(tier*10),"ฟื้นแรงเร็วขึ้น %d%%"%(tier*10),"กำลังสูงสุด +%d"%(tier*6)],
		["พลังโจมตี +%d"%(1+int(tier==8)),"ลดบาดเจ็บ %d"%(1+int(tier/3)),"ชะงัก +%.2f วิ."%(tier*.075),"ชีวิตสูงสุด +%d"%(tier*5)]]
	return details[i][id]

func draw(w):
	var p = w.hud.size*.5
	var ui = w.hud
	var roster = w.members()
	var own = page==0
	var g = null if own else roster[page-1]
	var bio = w.people[0] if own else g.bio
	var life = {} if own else g.life
	var stats = [w.hp,w.energy,w.food,w.protection()] if own else [g.hp,life.energy,life.food,life.mood]
	var limits = [max_hp(w,g),max_energy(w,g),100,3 if own else 100]
	w.label_at(p+Vector2(-540,-271),"แฟ้มผู้รอดชีวิต   /   %d จาก %d"%[page+1,roster.size()+1],25,GOLD)
	w.fitting.paint(w,bio,Rect2(p+Vector2(-542,-236),Vector2(222,199)))
	w.tailor.cast.picture(ui,bio.face,Rect2(p+Vector2(-315,-236),Vector2(150,149)))
	w.label_at(p+Vector2(-305,-53),"%d ซม. • "%roundi(177*bio.height)+w.tailor.cast.FRAME[bio.face],16,MUTED)
	for i in 3: w.chip(view_rect(w,i),["‹ A","ใบหน้า [V]" if w.fitting.full else "เต็มตัว [V]","D ›"][i])
	w.label_at(p+Vector2(-540,46),bio.name+"   /   "+(w.ROLES[bio.origin_id] if bio.has("origin_id") else w.journey.VOCATIONS[bio.perk] if own else w.recovery_team.role(w,bio,g.id)),21,Color.WHITE)
	w.label_at(p+Vector2(-540,73)," • ".join(w.HERO_TALENTS[bio.perk]) if own and not bio.has("origin_id") else w.TRAITS[bio.perk],16,MINT)
	w.label_at(p+Vector2(-540,100),w.instincts.name_of(bio)+"  •  "+HABITS[bio.keen]+" +35%   •   "+WEAK[bio.weak]+" -25%  ค่าฝึก",15,GOLD)
	for i in 4:
		var at = p+Vector2(-540,131+i*28)
		w.label_at(at,["ชีวิต","กำลัง","ความอิ่ม","เกราะ" if own else "ขวัญ"][i],16,MUTED)
		var origin = at+Vector2(87,-10)
		ui.draw_rect(Rect2(origin,Vector2(180,7)),Color("38494b"))
		ui.draw_rect(Rect2(origin,Vector2(180*clampf(float(stats[i])/limits[i],0,1),7)),[Color("e77d65"),GOLD,MINT,Color("99b5d4")][i])
		w.label_at(at+Vector2(283,0),"%d / %d"%[int(stats[i]),limits[i]],16,Color.WHITE)
	for i in 2: w.chip(change_rect(w,i),["ก่อนหน้า  [←]","ถัดไป  [→]"][i])
	w.chip(story_rect(w),"ดูทักษะ  [J]" if history else "ประวัติ / นิสัย")
	w.chip(school(w,-1),"กลับ" if studying else "เรียน")
	if studying:
		ui.draw_rect(Rect2(p+Vector2(-126,-236),Vector2(666,528)),Color("182c30"))
		w.label_at(p+Vector2(-106,-200),bio.name+"  •  วิชาชีพปัจจุบัน   "+profession(bio),22,GOLD)
		w.label_at(p+Vector2(-106,-173),"เปลี่ยนได้ก่อนเลือกสายเชี่ยวชาญ  •  คู่มือในกระเป๋า %d เล่ม"%w.stock.counts.WorkBook,17,MUTED)
		for id in JOBS.size():
			var rect=school(w,id)
			w.chip(rect,JOBS[id])
			if choice==id or choice<0 and id==bio.job: ui.draw_rect(rect,GOLD,false,2.)
		var j=choice if choice>=0 else bio.job
		w.label_at(p+Vector2(-103,162),FACILITIES[JOB_OUTPUT[j]]+"   •   "+TRADES[j][0][0]+" / "+TRADES[j][1][0],18,MINT)
		w.label_at(p+Vector2(-103,196),feedback if feedback!="" else "คงระดับเดิมเมื่อเปลี่ยนอาชีพ  •  ระดับ 7 เลือกสายเชี่ยวชาญ",17,GOLD)
		w.chip(school(w,-2),"ยืนยันเรียน"+JOBS[j]+" • ใช้คู่มืออาชีพ 1 เล่ม" if choice>=0 else "เลือกวิชาชีพด้านบน")
		return
	if history:
		var lines = w.journey.story(bio,-1 if own else g.id)
		ui.draw_rect(Rect2(p+Vector2(-126,-236),Vector2(666,528)),Color("182c30"))
		var t=w.instincts.temperament(bio)
		w.label_at(p+Vector2(-95,-190),"ก่อนเมืองล่มสลาย   /   "+bio.name,25,GOLD)
		for i in 3: w.journey.chat.fit(w,p+Vector2(-95,-144+i*36),lines[i],600,20,Color.WHITE)
		ui.draw_line(p+Vector2(-95,-43),p+Vector2(504,-43),Color("3d5857"),1.)
		w.label_at(p+Vector2(-95,-3),"นิสัย  •  "+w.instincts.name_of(bio)+"     /     "+profession(bio),22,GOLD)
		w.label_at(p+Vector2(-95,38),"+   "+w.instincts.PLUS[t],19,MINT)
		w.label_at(p+Vector2(-95,73),"−   "+w.instincts.MINUS[t],19,Color("ffb49c"))
		w.label_at(p+Vector2(-95,113),disposition(bio)+"   •   ฝึกเร็ว 35% / ฝึกช้า 25%",17,MUTED)
		w.label_at(p+Vector2(-95,172),"ขับรถ %d/3   •   ลอบเร้น %d/3"%[bio.get("driver",0),bio.get("stealth",0)],20,GOLD)
		w.label_at(p+Vector2(-95,210),"อ่านคู่มือจากกระเป๋าหน้า 3 เพื่อพัฒนาทักษะ",17,MINT)
		w.label_at(p+Vector2(-95,248),"แตะ เรียน เพื่อฝึกวิชาชีพใหม่ก่อนเลือกสายเชี่ยวชาญ",17,MUTED)
		return
	for i in ORDER:
		var box = row(w,i)
		var a = box.position+Vector2(17,28)
		var selected = paths_of(g)[i]
		var value = ranks_of(g)[i] if selected else points_of(w,g,i)
		var n = w.rank_of(value)
		ui.draw_rect(box,Color("29423f" if focus==i else "1b3034"))
		var title = title_of(bio,i,selected)
		w.label_at(a,str(ORDER.find(i)+1)+"   "+title,19,GOLD if selected else Color.WHITE)
		w.label_at(a+Vector2(221,0),"%d / 7"%n,17,GOLD)
		var info = describe(bio,i,selected-1,n+1) if selected else "เลือกสายได้แล้ว" if n==7 else bonus(i,n,own)
		w.label_at(a+Vector2(360,0),info,17,MINT)
		for j in 7:
			var origin = a+Vector2(j*91,14)
			ui.draw_rect(Rect2(origin,Vector2(86,7)),Color("43575a"))
			ui.draw_rect(Rect2(origin,Vector2(86*clampf(value/8.-j,0.,1.),7)),GOLD if selected else MINT)
	var pt = p+Vector2(-123,146)
	var action = TRAIN[focus] if own else ["ยิงโดน","ค้นบ้าน","เดินทาง","สวนกลับเมื่อกระสุนหมด","ทำงานและผลิตของ"][focus]
	var choice = paths_of(g)[focus]
	var base = points_of(w,g,focus)
	var title = title_of(bio,focus,0)
	var rate = "   •   ฝึกเร็วขึ้น 35%" if focus==bio.keen else "   •   ฝึกช้าลง 25%" if focus==bio.weak else ""
	w.label_at(pt,title+"   /   "+action+rate,17,MUTED)
	if choice:
		w.label_at(pt+Vector2(0,46),title_of(bio,focus,choice)+"   •   "+describe(bio,focus,choice-1,strength(focus,g)),21,GOLD)
		w.label_at(pt+Vector2(0,85),"คงผลระดับเดิม   •   "+bonus(focus,7,own)+"   /   "+("ฝึกเต็มแล้ว" if strength(focus,g)==8 else "ฝึกต่อเพื่อเพิ่มความชำนาญ"),17,MINT)
		if focus==0 or focus==3:
			w.label_at(pt+Vector2(0,124),"ระดับเชี่ยวชาญ 7   •   "+("ยิงทะลุไปโดนศัตรูตัวถัดไป" if focus==0 else "โจมตีแล้วศัตรูรอบเป้าหมายชะงัก"),17,GOLD)
	else:
		var prompt = "เลือกถาวร 1 สาย แล้วฝึกต่ออีก 7 ระดับ" if base>=56 else "ฝึกถึงระดับ 7 เพื่อเลือกสาย"
		if focus==4: prompt += "   •   ระดับ 3 และ 7 เพิ่มผลผลิต"+FACILITIES[JOB_OUTPUT[bio.job]]
		w.label_at(pt+Vector2(0,38),prompt,16,GOLD)
		for i in 2:
			var id = path(bio,focus,i)
			var r = select_rect(w,i)
			ui.draw_rect(r,Color("254740" if base>=56 else "192b30"))
			ui.draw_rect(r,GOLD if base>=56 else Color("37494b"),false,1.4)
			w.label_at(r.position+Vector2(17,33),(["[Q]  ","[E]  "][i] if base>=56 else "")+title_of(bio,focus,id+1),20,GOLD if base>=56 else MUTED)
			w.label_at(r.position+Vector2(17,63),describe(bio,focus,id,1),17,MINT)

func hit_bonus(i,g=null):
	var power = effect(i,3 if i==0 else 0,g)
	return int(power>0)+int(power==8)

func block_hit(g=null):
	var power = effect(3,1,g)
	return int(power>0)+int(power/3)

func scavenge(items,g=null):
	for id in [1,2,3]:
		var num = supplies(id,g)
		if num>0:
			var item = ["","Parts","Food","Medkit"][id]
			items[item] = items.get(item,0)+num

# At full combat mastery an attack can affect adjacent enemies as well.
# A second target must share a clear path with the initial impact.
func follow_through(w,g,primary,origin,ranged):
	var skill = 0 if ranged else 3
	if strength(skill,g)<8: return
	var dir = origin.direction_to(primary.p)
	for enemy in w.enemies.duplicate():
		if enemy==primary or enemy.hp<=0: continue
		var delta = enemy.p-primary.p
		if ranged:
			if delta.dot(dir)<=0 or delta.length()>3. or absf(delta.cross(dir))>.34: continue
		elif delta.length()>1.6 or origin.distance_to(enemy.p)>2.4: continue
		if not w.clear_line(primary.p,enemy.p) or not w.clear_line(origin,enemy.p): continue
		enemy.stagger = maxf(enemy.get("stagger",0.),.75)
		if ranged:
			enemy.hp -= 1
			if enemy.hp<=0:
				w.collapse(enemy.body,dir)
				w.enemies.erase(enemy)
			break
