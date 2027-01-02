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

# XP keeps its old save format. Each rank costs more actual practice.
const MILESTONES=["เปลี่ยนแม็กเร็วขึ้น 20%","รับน้ำหนักเพิ่ม 4 กก. ก่อนเริ่มล้า","กระโดดและหลบใช้แรง 10 หน่วย","ลดความเสียหายจากการกัดอีก 1","เพิ่มโบนัสอาชีพเป็นสองเท่า"]
func unlocked(w,i,g=null):
	if g!=null and (not g.has("life") or not g.life.has(FIELDS[i])): return false
	return w.rank_of(points_of(w,g,i))>=4

const RATES=[.39,.45,.45,.40,.5]
const HOW=["ยิงให้โดนเป้าหมาย","ค้นตู้ใหม่หรือเคลื่อนที่เงียบ","เดินหรือวิ่งให้ได้ระยะทาง","ใช้อาวุธประชิดโจมตีให้โดน","ลงมือสร้าง ซ่อม หรือผลิตของ"]
const EXTRA_NAMES=["ขับรถ","ลอบเร้น"]
const EXTRA_KEYS=["driver","stealth"]
const DISTANCES=[1500.,360.]

func automatic_path(bio,i):
	var scores=bio.get("practice57",{}).get(i,[])
	var count=2 if i==4 else 4
	var start=posmod(bio.roll+i+bio.perk,count)
	if scores.is_empty(): return start
	for offset in count:
		var index=(offset+start)%count
		if scores[index]==scores.max(): return index
	return start

func specialize(w,g,i):
	if paths_of(g)[i]!=0 or points_of(w,g,i)<56.: return
	var bio=w.people[0] if g==null else g.bio
	paths_of(g)[i]=automatic_path(bio,i)+1
	ranks_of(g)[i]=0.

func restore_profiles(w):
	for g in [null]+w.guards:
		var bio=w.people[0] if g==null else g.bio
		preload("res://character79.gd").reconcile(bio,bio.get("founder",g==null and not bio.has("origin_id")))
		for i in 5: specialize(w,g,i)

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
	var primary=station==JOB_OUTPUT[b.job]
	var second=TRADES[b.job][1][1]
	var style=1 if station==second and (not primary or station in [0,1,5] and b.keen in [1,2]) else 0
	award(w,4,points*(1.5 if primary else .55),g,style)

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
	rate*=RATES[i]/(1.+.23*w.rank_of(old))
	if specialized: rate*=.5
	var added = minf(56.,old+points*rate)
	if i==4 and style<0: style=1
	if not specialized and style>=0:
		if not bio.has("practice57"): bio.practice57={}
		if not bio.practice57.has(i): bio.practice57[i]=[0.,0.,0.,0.]
		bio.practice57[i][style]+=added-old
		if g!=null: w.recovery_team.changed[g.id]=true
	if specialized: ranks_of(g)[i] = added
	elif g==null: w.xp[i] = added
	else: g.life[FIELDS[i]] = added
	var n = w.rank_of(added)
	if w.rank_of(old)==n: return
	if n==7 and not specialized:
		specialize(w,g,i)
		w.notice=bio.name+" • เชี่ยวชาญ "+title_of(bio,i,paths_of(g)[i])
	else:
		w.notice=bio.name+" • "+title_of(bio,i,paths_of(g)[i])+"  %d/7"%n
	w.notice_time=3.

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

# A shift needs one present worker and a functioning facility. Count only
# the best qualified member per profession to avoid unlimited stacking.
const BENEFITS=["อาหาร +%d","อะไหล่ +%d","ผ้าพันแผล +%d","กระสุนไรเฟิล +%d","ลดเวลารอวิทยุ %d วิ.","ฟื้นแรงทีม +%d","อะไหล่ +%d","ลดเวลารอวิทยุ %d วิ.","น้ำสะอาด +%d","ขวัญทีม +%d"]
const UNITS=[2,2,1,4,12,8,3,8,2,3]

func contribution(b,rank):
	return UNITS[b.job]*(1+int(rank>=4)+int(rank==7))

func shift_bonus(w):
	if w.camp==w.HOME: return
	var best={}
	var workers={}
	for g in [null]+w.members():
		if g==null:
			if not w.homestead.inside(w,w.camp,w.city.surface(w.player)): continue
		elif not w.supply.on_site(w,g) or w.recovery_team.resting(g) or g.life.job==6: continue
		var b=w.people[0] if g==null else g.bio
		if w.level(JOB_OUTPUT[b.job])==0: continue
		var score=points_of(w,g,4)+ranks_of(g)[4]
		if not best.has(b.job) or best[b.job]<score:
			best[b.job]=score
			workers[b.job]=g
	for job in best:
		var worker=workers[job]
		var profile=w.people[0] if worker==null else worker.bio
		var amount=contribution(profile,w.rank_of(points_of(w,worker,4)))
		output_bonus(w,worker)
		match job:
			0: w.supply.store(w,"Food",amount)
			1,6: w.supply.store(w,"Parts",amount)
			2: w.supply.store(w,"Bandage",amount)
			3: w.supply.store(w,"Rifle rounds",amount)
			4,7: w.radio_delay=maxf(0.,w.radio_delay-amount)
			8: w.supply.store(w,"Water",amount)
			5,9:
				if job==5 and w.homestead.inside(w,w.camp,w.city.surface(w.player)):
					w.energy=minf(max_energy(w),w.energy+amount)
				for member in w.members():
					if not w.supply.on_site(w,member): continue
					if job==5: member.life.energy=minf(max_energy(w,member),member.life.energy+amount)
					else: member.life.mood=minf(100.,member.life.mood+amount)

func tick_base(w):
	shift_bonus(w)

func toggle_rect(w):
	if not shown: return w.hub.tab(w,4)
	return Rect2(w.hud.size/2+Vector2(182,-308),Vector2(196,55))

func row(w,i):
	return Rect2(w.hud.size/2+Vector2(-126,-236+70*ORDER.find(i)),Vector2(666,65))

func change_rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-542+198*i,232),Vector2(180,60))

func view_rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-542+[0,94,292][i],-31),Vector2([84,188,84][i],45))

func story_rect(w):
	return Rect2(w.hud.size/2+Vector2(-149,-308),Vector2(146,55))

func school(w,_i):
	return Rect2(w.hud.size*.5+Vector2(6,-308),Vector2(167,55))

func handle(w,e,key,tap):
	if shown and (key==KEY_U or tap and school(w,-1).has_point(e.position)):
		studying=not studying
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
	for i in 3:
		if key==[KEY_A,KEY_V,KEY_D][i] or tap and view_rect(w,i).has_point(e.position):
			w.fitting.turn_view(i-1)
	for i in 2:
		if key==[KEY_LEFT,KEY_RIGHT][i] or (tap and change_rect(w,i).has_point(e.position)):
			page = posmod(page+2*i-1,roster.size()+1)
			w.fitting.reset(w,null if page==0 else roster[page-1])
	if studying:
		w.hud.queue_redraw()
		return true
	for i in 5:
		if not history and (key==KEY_1+i or (tap and row(w,ORDER[i]).has_point(e.position))):
			focus=ORDER[i]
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
	w.chip(school(w,-1),"กลับ" if studying else "ผลของอาชีพ")
	if studying:
		ui.draw_rect(Rect2(p+Vector2(-126,-236),Vector2(666,528)),Color("182c30"))
		var rank=w.rank_of(points_of(w,g,4))
		var station=JOB_OUTPUT[bio.job]
		var lines=[
			profession(bio)+"  •  ระดับ %d / 7"%rank,
			"อาชีพติดตัวมาตั้งแต่ก่อนเกิดเหตุ เปลี่ยนอาชีพไม่ได้",
			"ผลต่อรอบเมื่อประจำฐาน  •  "+BENEFITS[bio.job]%contribution(bio,rank),
			"ต้องมี"+FACILITIES[station]+("  •  สร้างแล้ว" if w.level(station)>0 else "  •  ยังไม่ได้สร้าง"),
			"ใช้คนที่เก่งที่สุดในอาชีพเดียวกันหนึ่งคนต่อรอบ",
			"โบนัสเพิ่มที่ระดับ 4 และ 7   •   คู่มือช่วยให้ฝึกเร็วขึ้น 25%",
			"สายเชี่ยวชาญเกิดเองจากงานและความถนัดเมื่อครบ 7 ระดับ",
			"แนวโน้มตอนนี้  •  "+title_of(bio,4,paths_of(g)[4] if paths_of(g)[4] else automatic_path(bio,4)+1)]
		for j in lines.size():
			w.journey.chat.fit(w,p+Vector2(-98,-179+j*57),lines[j],604,24 if j==0 else 20,GOLD if j in [0,7] else MINT if j==2 else UI.CREAM)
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
		var info="ฝึกครบ" if ready else "ชำนาญสูงสุด" if spec and n==7 else "เชี่ยวชาญ" if spec else bonus(i,n,own)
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
	var prog="ชำนาญสูงสุดแล้ว" if n==7 else "อีก %d%% จะถึงระดับ %d"%[ceili((8.-fmod(float(value),8.))*12.5),n+1]
	w.journey.chat.fit(w,p+Vector2(-120,189),prog,655,21,GOLD)
	var index=spec-1 if spec else automatic_path(bio,focus)
	var hint=("เชี่ยวชาญ  " if spec else  "อัตโนมัติเมื่อถึง 7  •  ")+title_of(bio,focus,index+1)+"  •  "+describe(bio,focus,index,strength(focus,g) if spec else 1)
	w.journey.chat.fit(w,p+Vector2(-120,235),hint,655,19,MINT)
	var tip=("ใช้งานแล้ว  •  " if unlocked(w,focus,g) else "ระดับ 4  •  ")+MILESTONES[focus]
	if not own and focus<3: tip+=" เมื่อควบคุมเอง"
	w.journey.chat.fit(w,p+Vector2(-120,277),tip,655,17,MUTED)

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
