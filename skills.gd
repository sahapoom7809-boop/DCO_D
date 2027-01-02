extends RefCounted

# Storage order is stable for existing saves. Display the four fundamentals
# in training order, followed by this person's own professional knowledge.
const UI=preload("res://interface.gd")
const ORDER = [2,1,3,0,4]
const TITLES = ["การยิง","ไหวพริบ","ความอึด","การต่อสู้","วิชาชีพ"]
const FIELDS = ["shots","sense","run","fight","work"]
const JOBS = ["เกษตรกรรม","ช่างกล","การแพทย์","เคมี","การสื่อสาร","โภชนาการ","การช่าง","คอมพิวเตอร์","สาธารณูปโภค","การจัดการชุมชน"]
const JOB_OUTPUT = [1,4,0,3,5,1,4,5,4,1]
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

# Classify the actions that actually earned the first seven ranks. The
# second option follows temperament, even when two people train together.
const NATURE=[
	[0,2,1,0,3,2],
	[3,2,1,0,3,1],
	[2,3,0,1,2,1],
	[1,3,0,2,1,3]]
const HOW=["ยิงให้โดนเป้าหมาย","ค้นตู้ใหม่หรือเคลื่อนที่เงียบ","เดินหรือวิ่งให้ได้ระยะทาง","ใช้อาวุธประชิดโจมตีให้โดน","ลงมือสร้าง ซ่อม หรือผลิตของ"]
const EXTRA_NAMES=["ขับรถ","ลอบเร้น"]
const EXTRA_KEYS=["driver","stealth"]
const DISTANCES=[750.,180.]
var preview=-1

func path(bio,i,slot):
	if i==4: return slot
	var nature=NATURE[i][posmod(int(bio.roll/5)+bio.perk,6)]
	var scores=bio.get("practice57",{}).get(i,[])
	var first=posmod(bio.roll+7*i+bio.perk,4)
	if not scores.is_empty(): first=scores.find(scores.max())
	if slot==0: return first
	return nature if nature!=first else (nature+1+posmod(bio.keen+i,3))%4

func manual(w,g,index):
	var book=w.stock.ALL_MANUALS[index]
	if g==null: return w.stock.counts.get(book,0)>0
	return w.personal.packs.has(g.id) and w.personal.packs[g.id].counts.get(book,0)>0

func travel_extra(w,idx,meters,g=null):
	if meters<=0. or (g!=null and not g.joined): return
	var b=w.people[0] if g==null else g.bio
	var key=EXTRA_KEYS[idx]
	var rank=b.get(key,0)
	if rank>=3: return
	var delta=meters*(1.25 if manual(w,g,5+idx) else 1.)
	var progress=b.get(key+"_m",0.)+delta
	while progress>=DISTANCES[idx] and rank<3:
		progress-=DISTANCES[idx]
		rank+=1
		b[key]=rank
		w.notice=b.name+" • "+EXTRA_NAMES[idx]+" %d/3"%rank
		w.notice_time=2.5
	b[key+"_m"]=0. if rank==3 else progress
	if g!=null: w.recovery_team.changed[g.id]=true

func on_foot(w,meters,quiet,sprint,g=null):
	if meters<=0.: return
	var power=w.energy if g==null else g.life.energy
	var style=3 if power<30 else 2 if quiet else 0 if sprint else 1
	award(w,2,meters*(.056 if sprint else .024),g,style)
	if quiet:
		travel_extra(w,1,meters,g)
		award(w,1,meters*.012,g,0)

func accuracy(w,g,distance):
	var rank=w.rank_of(g.life.shots)
	var base=.55+.068*rank+.024*effect(0,0,g)
	var fatigue=.12 if g.life.energy<20. or g.hp<35 else 0.
	return clampf(base-.034*maxf(0.,distance-2.)-fatigue,.12,.96)

func shot(w,distance,gun,g=null):
	var style=0 if distance>=7. else 1 if gun in ["Pistol","SMG"] else 2 if gun=="Shotgun" else 3
	award(w,0,1.,g,style)

func search_style(items):
	if items.get("Medkit",0)>0 or items.get("Cure",0)>0 or items.get("Bandage",0)>0: return 3
	if items.get("Food",0)>0 or items.get("Snack",0)>0: return 2
	if items.get("Parts",0)>0: return 1
	return 0

func work(w,station,points,g=null):
	var b=w.people[0] if g==null else g.bio
	award(w,4,points*(1.5 if station==JOB_OUTPUT[b.job] else 1.),g)

func strength(i,g=null):
	return 0 if paths_of(g)[i]==0 else 1+mini(7,int(ranks_of(g)[i]/8))

func effect(i,type,g=null):
	return strength(i,g) if paths_of(g)[i]==type+1 else 0

func max_hp(w,g=null):
	return 100+3*w.rank_of(points_of(w,g,3))+5*effect(3,3,g)

func max_energy(w,g=null):
	return 100+4*w.rank_of(points_of(w,g,2))+6*effect(2,3,g)

func award(w,i,points,g=null,style=-1):
	if points<=0 or (g!=null and (not g.joined or g.hp<=0)): return
	var bio = w.people[0] if g==null else g.bio
	var specialized = paths_of(g)[i]>0
	var old = ranks_of(g)[i] if specialized else points_of(w,g,i)
	if old>=56: return
	var rate = 1.35 if i==bio.keen else .75 if i==bio.weak else 1.
	if i==4 and w.instincts.temperament(bio)==5: rate*=1.25
	if manual(w,g,i): rate*=1.25
	var added = minf(56.,old+points*rate)
	if not specialized and i<4 and style>=0:
		if not bio.has("practice57"): bio.practice57={}
		if not bio.practice57.has(i): bio.practice57[i]=[0.,0.,0.,0.]
		bio.practice57[i][style]+=added-old
		if g!=null: w.recovery_team.changed[g.id]=true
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
	if slot not in [0,1] or i not in range(5) or selected[i]!=0 or points_of(w,g,i)<56 or (g!=null and not g.joined): return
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
	for g in w.guards:
		if not g.joined or g.hp<=0 or w.recovery_team.resting(g): continue
		output_bonus(w,g)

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
	return Rect2(w.hud.size/2+Vector2(-149,-308),Vector2(146,55))

func school(w,i):
	var mid=w.hud.size*.5
	if i==-1: return Rect2(mid+Vector2(6,-308),Vector2(167,55))
	if i==-2: return Rect2(mid+Vector2(-105,218),Vector2(612,58))
	return Rect2(mid+Vector2(-107+(i%2)*319,-159+int(i/2)*60),Vector2(298,51))

func train(w,g,i):
	if i not in range(JOBS.size()): return "เลือกวิชาชีพที่ต้องการ"
	var b=w.people[0] if g==null else g.bio
	if b.job==i: return "มีวิชาชีพนี้แล้ว"
	if paths_of(g)[4]!=0: return "เลือกสายเชี่ยวชาญแล้ว • ยังคงอาชีพเดิม"
	if w.stock.counts.get("WorkBook",0)<1: return "ต้องมีคู่มืออาชีพในกระเป๋าผู้เล่น 1 เล่ม"
	w.stock.counts.WorkBook-=1
	if not b.has("jobs57"): b.jobs57={}
	b.jobs57[b.job]=minf(56.,points_of(w,g,4))
	if g==null: w.xp[4]=b.jobs57.get(i,0.)
	else: g.life.work=b.jobs57.get(i,0.)
	b.job=i
	if g!=null: w.recovery_team.changed[g.id]=true
	if w.auto_save: w.checkpoint()
	return "เปลี่ยนเป็น"+JOBS[i]+"แล้ว • ฝึกจากการทำงาน"

func handle(w,e,key,tap):
	if shown and (key==KEY_U or tap and school(w,-1).has_point(e.position)):
		preview=-1
		studying=not studying
		choice=-1
		feedback=""
		history=false
		w.hud.queue_redraw()
		return true
	if shown and (key==KEY_J or tap and story_rect(w).has_point(e.position)):
		studying=false
		preview=-1
		history = not history
		w.hud.queue_redraw()
		return true
	if key==KEY_K or (tap and toggle_rect(w).has_point(e.position)):
		preview=-1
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
			preview=-1
			page = posmod(page+2*i-1,roster.size()+1)
			w.fitting.reset(w,null if page==0 else roster[page-1])
		elif not studying and not history and (key==[KEY_Q,KEY_E][i] or tap and select_rect(w,i).has_point(e.position)):
			if paths_of(g)[focus]==0 and points_of(w,g,focus)>=56:
				if preview<0: preview=i
				else:
					if i==1: choose(w,g,focus,preview)
					preview=-1
				w.hud.queue_redraw()
				return true
	if studying:
		w.hud.queue_redraw()
		return true
	for i in 5:
		if not history and (key==KEY_1+i or (tap and row(w,ORDER[i]).has_point(e.position))):
			focus=ORDER[i]
			preview=-1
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
	w.label_at(p+Vector2(-540,46),bio.name+"   /   "+(w.recovery_team.role(w,bio,bio.origin_id) if bio.has("origin_id") else w.journey.VOCATIONS[bio.perk] if own else w.recovery_team.role(w,bio,g.id)),21,Color.WHITE)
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
	w.chip(school(w,-1),"กลับ" if studying else "เปลี่ยนอาชีพ")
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
		w.label_at(p+Vector2(-103,196),feedback if feedback!="" else "แต่ละอาชีพฝึกแยกกัน • เก็บระดับเดิมไว้เมื่อเปลี่ยนอาชีพ",17,GOLD)
		w.chip(school(w,-2),"เปลี่ยนเป็น"+JOBS[j]+" • ใช้คู่มืออาชีพ 1 เล่ม" if choice>=0 else "เลือกวิชาชีพด้านบน")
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
		for idx in 2:
			var key=EXTRA_KEYS[idx]
			var rank=bio.get(key,0)
			var meters=bio.get(key+"_m",0.)
			var factor=1.25 if manual(w,g,5+idx) else 1.
			var info="เต็มแล้ว" if rank>=3 else "อีก %d ม. ถึงระดับถัดไป"%ceili((DISTANCES[idx]-meters)/factor)
			w.journey.chat.fit(w,p+Vector2(-95,170+idx*39),EXTRA_NAMES[idx]+"   %d / 3    •    "%rank+info,585,19,MINT)
		w.journey.chat.fit(w,p+Vector2(-95,253),"ขับรถหรือเดินย่อเพื่อฝึกตามระยะทาง",586,18,MUTED)
		return
	for i in ORDER:
		var r=row(w,i)
		var spec=paths_of(g)[i]
		var value=ranks_of(g)[i] if spec else points_of(w,g,i)
		var n=w.rank_of(value)
		var lit=focus==i
		var ready=n==7 and not spec
		var tint=UI.GOLD if spec or ready else UI.MINT
		UI.box(ui,r,Color("26484b") if lit else Color("1a3239"))
		if lit: ui.draw_rect(Rect2(r.position+Vector2(0,6),Vector2(4,r.size.y-12)),tint)
		var title=title_of(bio,i,spec)
		if i==4: title="วิชาชีพ • "+title
		elif spec: title=TITLES[i]+" • "+title
		UI.label(ui,w.ui_font,Rect2(r.position+Vector2(16,0),Vector2(312,42)),title,21,UI.CREAM,HORIZONTAL_ALIGNMENT_LEFT)
		var info="เลือกสายได้" if ready else "ชำนาญสูงสุด" if spec and n==7 else "เชี่ยวชาญ" if spec else bonus(i,n,own)
		UI.label(ui,w.ui_font,Rect2(r.position+Vector2(324,0),Vector2(237,42)),info,18,tint,HORIZONTAL_ALIGNMENT_RIGHT)
		UI.label(ui,w.ui_font,Rect2(r.position+Vector2(573,0),Vector2(78,42)),"%d / 7"%n,20,UI.CREAM)
		for j in 7:
			var at=r.position+Vector2(17+91*j,46)
			ui.draw_rect(Rect2(at,Vector2(85,7)),Color("40575c"))
			var portion=clampf(value/8.-j,0.,1.)
			if portion>0.: ui.draw_rect(Rect2(at,Vector2(85*portion,7)),tint)
	var spec=paths_of(g)[focus]
	var value=ranks_of(g)[focus] if spec else points_of(w,g,focus)
	var n=w.rank_of(value)
	var training=HOW[focus]
	if not own: training=["ยิงโดนศัตรู","ค้นบ้านหรือเก็บเสบียงได้","เดินเท้าหรือออกสำรวจ","โจมตีประชิดโดนศัตรู","ทำงาน สร้าง หรือผลิตของ"][focus]
	if own and focus==4:
		match bio.job:
			1,6,8: training="ซ่อมรถ ดูแลปืน สร้างหรือผลิตของ"
			2: training="รักษาแผล ใช้ยาแก้เชื้อ หรือผลิตยา"
			4,7: training="ติดต่อผู้รอดชีวิตทางวิทยุหรือช่วยสร้างฐาน"
			9: training="รับสมาชิกหรือช่วยงานฐาน"
	var rate="   •   ถนัด +35%" if focus==bio.keen else "   •   ฝึกช้า 25%" if focus==bio.weak else ""
	if manual(w,g,focus): rate+="   •   คู่มือ +25%"
	w.journey.chat.fit(w,p+Vector2(-120,145),"วิธีฝึก   "+training+rate,658,20,UI.CREAM)
	if not spec and n==7:
		if preview<0:
			w.journey.chat.fit(w,p+Vector2(-120,185),"เลือกความเชี่ยวชาญ 1 สายตามนิสัยและสิ่งที่ฝึก",654,19,GOLD)
			for i in 2:
				var id=path(bio,focus,i)
				var r=select_rect(w,i)
				UI.box(ui,r,Color("28494b"))
				w.journey.chat.fit(w,r.position+Vector2(16,32),title_of(bio,focus,id+1),302,21,UI.GOLD)
				w.journey.chat.fit(w,r.position+Vector2(16,64),describe(bio,focus,id,1),302,17,UI.MINT)
		else:
			var id=path(bio,focus,preview)
			w.journey.chat.fit(w,p+Vector2(-120,185),"ยืนยันสาย "+title_of(bio,focus,id+1)+"  •  เปลี่ยนภายหลังไม่ได้",656,19,UI.GOLD)
			UI.keycap(ui,w.ui_font,select_rect(w,0),"ย้อนกลับ")
			UI.keycap(ui,w.ui_font,select_rect(w,1),"ยืนยันเลือกสาย",true)
	else:
		var prog="ชำนาญสูงสุดแล้ว" if n==7 else "อีก %d%% จะถึงระดับ %d"%[ceili((8.-fmod(float(value),8.))*12.5),n+1]
		w.journey.chat.fit(w,p+Vector2(-120,189),prog,655,21,GOLD)
		if spec:
			w.journey.chat.fit(w,p+Vector2(-120,235),title_of(bio,focus,spec)+"    •    "+describe(bio,focus,spec-1,strength(focus,g)),655,20,MINT)
			var top="ยังได้ผลของทักษะพื้นฐานระดับ 7"
			if focus in [0,3]: top+="   •   ขั้นสูงสุด"+("ยิงทะลุ" if focus==0 else "ทำให้ศัตรูรอบตัวชะงัก")
			w.journey.chat.fit(w,p+Vector2(-120,277),top,655,18,MUTED)
		else:
			var hint="ทำงานที่"+FACILITIES[JOB_OUTPUT[bio.job]]+" ฝึกได้เร็วขึ้น" if focus==4 else "ยิ่งทำบ่อยยิ่งเก่งขึ้น • เลือกสายได้เมื่อถึงระดับ 7"
			w.journey.chat.fit(w,p+Vector2(-120,235),hint,655,19,MINT)
			w.journey.chat.fit(w,p+Vector2(-120,277),"พกคู่มือที่ตรงกับทักษะเพื่อฝึกเร็วขึ้น 25%",655,17,MUTED)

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
