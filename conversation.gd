extends RefCounted

var details=false
var focus=0
const GOLD=Color("f6c279")
const JADE=Color("87dbc2")
const MUTED=Color("aac0bd")

func reset():
	details=false
	focus=0

func regular(w,g):
	return not w.relief.deployed(g) and not w.rescue.special(g)

func greeting(w,g):
	if not g.joined: return
	var j=w.journey
	if w.recovery_team.infected(g.bio): j.line="ฉันติดเชื้อ ขอพักให้หายก่อนนะ"
	elif w.homestead.alarm and w.supply.on_site(w,g):
		j.line="มีพวกมันอยู่แถวรั้ว ฉันจะช่วยกันไว้ให้"
	elif g.hp<55: j.line="แผลฉันเริ่มปริแล้ว มีชุดปฐมพยาบาลเหลือไหม?"
	elif g.life.food<34: j.line="ไม่ได้กินอะไรเลยตั้งแต่ออกเวร พอแบ่งให้สักมื้อได้ไหม?"
	elif g.life.energy<28: j.line="ขาฉันแทบก้าวไม่ออกแล้ว ขอพักสักหน่อยเถอะ"
	elif g.ammo==0: j.line="เหลือแต่อาวุธประชิด ช่วยแบ่งกระสุนไรเฟิลให้หน่อยได้ไหม?"
	elif g.active and g.life.job>=0:
		j.line=["กำลังพันแผลอยู่ ช่วยดูประตูให้ที","ถ้าเก็บชุดนี้ทัน เราน่าจะมีพอกินอีกหลายมื้อ","จับปลายเหล็กให้หน่อย ฉันเกือบทำเสร็จแล้ว","กำลังนับกระสุนไว้ให้คนเข้าเวร","พวกเศษเหล็กนี่ใช้เสริมประตูได้อีก","เงียบก่อน เหมือนมีคนเรียกทางวิทยุ","ขอนอนเอาแรงอีกนิด เดี๋ยวฉันตามไป","นั่งด้วยกันไหม? ยังพอมีที่ว่างอยู่","ฝั่งนี้ฉันดูอยู่ จะให้เปลี่ยนเวรหรือเปล่า?","ช่วยประคองไว้ที ฉันจะตอกอีกตัว"][g.life.job]
	elif g.order=="follow": j.line="ฉันจะคอยระวังหลังให้ เราจะไปไหนกันต่อ?"
	elif g.order=="wait": j.line="ฉันเฝ้าตรงนี้ตามที่บอก พร้อมไปต่อหรือยัง?"
	elif g.life.mood<40: j.line="บางวันก็รู้สึกว่าที่เราทำอยู่มันไม่พอเลย"
	else: j.line="มีอะไรให้ฉันช่วยอีกไหม?"
	j.topic="ตอนนี้ • "+g.task+"    /    อิ่ม %d    แรง %d    กระสุน %d"%[g.life.food,g.life.energy,g.ammo]

func tab(w,next=false):
	var r=w.journey.button(w,0)
	return Rect2(r.position+Vector2(205 if next else 0,441),Vector2(195,53))

func stats(w,g):
	var j=w.journey
	j.line=w.skills.profession(g.bio)+"   •   "+w.instincts.name_of(g.bio)+"   •   "+w.skills.disposition(g.bio)
	j.topic="ยิง %d   ไหวพริบ %d   อึด %d   ประชิด %d   งาน %d   ขวัญ %d"%[w.rank_of(g.life.shots),w.rank_of(g.life.sense),w.rank_of(g.life.run),w.rank_of(g.life.fight),w.rank_of(g.life.work),g.life.mood]

func menu(w,g):
	if g.has("faction"): return market(w,g)
	if not g.joined:
		return ["เล่าเรื่องของคุณให้ฟังหน่อย","ถนัดทำอะไรบ้าง?","มีอะไรให้ฉันช่วยไหม?","แถวนี้มีพวกมันไหม?","ช่วยปักหมุดที่มั่นใกล้สุด","กลับไปคุยต่อ"]
	return ["เล่าเรื่องก่อนมาที่นี่หน่อย","ถนัดทำอะไรบ้าง?","ทำแผลให้  •  ยา %d ชุด"%w.kits,"แบ่งอาหาร  •  มี %d มื้อ"%w.meals,"เติมกระสุนไรเฟิล  •  มี %d นัด"%w.reserve[1],"กลับไปคุยต่อ"]

func scan(w,g):
	var seen=w.enemies.filter(func(e):return e.p.distance_to(g.p)<10. and w.clear_line(g.p,e.p))
	w.journey.line="ฉันเห็นพวกมันอยู่แถวนี้ %d ตัว"%seen.size() if not seen.is_empty() else "ตอนนี้ฉันยังไม่เห็นพวกมัน"
	w.journey.topic="แตะย่อหรือกด Shift เพื่อย่อง เพื่อนจะงดยิงถ้ายังปลอดภัย"

func reply(w,g,i):
	var j=w.journey
	if g.has("faction"):
		trade(w,g,i)
	elif i==5:
		reset()
		j.line="มีอะไรอีกไหม?"
		j.topic=j.request(g)
	elif i==0:
		var bio=j.story(g.bio,g.id)
		j.line=bio[0]
		j.topic=bio[1]+"  •  "+bio[2]
	elif i==1: stats(w,g)
	elif not g.joined:
		if i==2:
			j.line=j.request(g)
			j.topic="กลับไปเลือกช่วยเหลือได้เลย" if g.need!="" else "ชวนเข้าทีมได้แล้ว"
		elif i==3: scan(w,g)
		else: j.directions(w)
	else:
		var changed=false
		if i==2:
			var cap=w.recovery_team.cap(w,g)
			if g.hp>=cap: j.line="ต้องพักฟื้นก่อน ยาช่วยได้แค่ปฐมพยาบาล" if w.recovery_team.remaining(g.bio)>0 else "ฉันไม่เป็นไร เก็บยาไว้ใช้ตอนจำเป็นเถอะ"
			elif w.kits<1: j.line="ชุดยาหมดแล้ว ลองหาที่คลินิกดูนะ"
			else:
				w.kits-=1
				if w.people[0].job==2: w.skills.work(w,0,2)
				g.hp=minf(cap,g.hp+40)
				j.line="ดีขึ้นเยอะเลย ขอบคุณที่ช่วยทำแผลให้"
				changed=true
		elif i==3:
			if g.life.food>=100: j.line="ฉันอิ่มแล้ว เก็บไว้ให้คนอื่นเถอะ"
			elif w.meals<1: j.line="ในกระเป๋าไม่มีอาหารเหลือแล้ว"
			else:
				w.meals-=1
				g.life.food=minf(100,g.life.food+45)
				j.line="ขอบใจนะ มื้อนี้ช่วยได้เยอะเลย"
				changed=true
		else:
			var count=mini(w.reserve[1],w.supply.CAPACITY-g.ammo)
			if g.ammo>=w.supply.CAPACITY: j.line="กระสุนเต็มแล้ว เก็บไว้ใช้เองเถอะ"
			elif count<=0: j.line="ฉันใช้กระสุนไรเฟิล ตอนนี้คุณไม่มีสำรองเลย"
			else:
				w.reserve[1]-=count
				g.ammo+=count
				j.line="ขอบใจ ได้มาอีก %d นัด ฉันพร้อมคุ้มกันแล้ว"%count
				changed=true
		j.topic="ชีวิต %d    อิ่ม %d    แรง %d    กระสุน %d / 12"%[g.hp,g.life.food,g.life.energy,g.ammo]
		if changed and w.auto_save: w.checkpoint()
	w.hud.queue_redraw()

func handle(w,e,key,tap):
	var j=w.journey
	var g=j.talking
	var others=w.near_people()
	if key==KEY_ESCAPE:
		if details: reply(w,g,5)
		else: j.close(w)
	elif (key==KEY_T or tap and tab(w,true).has_point(e.position)) and others.size()>1:
		j.open(w,others[(others.find(g)+1)%others.size()])
	elif (key==KEY_R or tap and tab(w).has_point(e.position)) and regular(w,g):
		if details: reply(w,g,5)
		else:
			details=true
			focus=0
			if g.has("faction"): trade(w,g,4)
			else: stats(w,g)
	elif key in [KEY_UP,KEY_DOWN]:
		focus=posmod(focus+(1 if key==KEY_DOWN else -1),6)
	else:
		for i in 6:
			var over=(tap or e is InputEventMouseMotion) and j.button(w,i).has_point(e.position)
			if over: focus=i
			if key==KEY_1+i or tap and over or key in [KEY_ENTER,KEY_KP_ENTER] and i==focus:
				focus=i
				j.answer(w,i)
				break
	w.hud.queue_redraw()

func fit(w,pt,s,width,size,tint):
	while size>14 and w.ui_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width: size-=1
	w.journey.text(w,pt,s,size,tint,width)

func draw(w,g,column):
	var j=w.journey
	var h=w.hud
	var labels=menu(w,g) if details else j.actions(w,g)
	for i in 6:
		var r=j.button(w,i)
		var lit=i==focus
		var ink=GOLD if lit else JADE if i<5 else MUTED
		h.draw_rect(r,Color("523f2b") if lit else Color("152528"))
		h.draw_rect(Rect2(r.position,Vector2(4,r.size.y)),ink)
		j.text(w,r.position+Vector2(19,39),str(i+1),19,ink)
		fit(w,r.position+Vector2(53,39),labels[i],333,21,Color.WHITE)
	if details and g.has("faction"):
		var f=w.townsfolk.groups[g.faction]
		if f.state in ["ally","truce"]: fit(w,Vector2(64,61),"แลกของ • หักอิทธิพลและเสบียงค่าย 1 หน่วยต่อครั้ง",665,19,GOLD)
	for next in [false,true]:
		if next and w.near_people().size()<2 or not next and not regular(w,g): continue
		var r=tab(w,next)
		h.draw_rect(r,Color("29403d"))
		var wording="คนถัดไป [T]" if next else "คุยต่อ [R]" if details else "เจรจาค้า [R]" if g.has("faction") else "รู้จักกัน [R]" if not g.joined else "ดูแลเพื่อน [R]"
		j.text(w,r.position+Vector2(0,34),wording,19,JADE,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

const OFFERS=["อาหาร 1 มื้อ","ชุดยา 1 ชุด","อะไหล่ 1 ชิ้น","กระสุนไรเฟิล 6 นัด"]
const PRICES=[25,55,45,40]

func price(f,i):
	return PRICES[i]+(15 if f.state=="truce" else 0)

func market_status(w,f):
	var relation={"ally":"พันธมิตร","quiet":"เพิ่งรู้จัก","sos":"รอความช่วยเหลือ","truce":"พักรบ","demand":"ถูกเรียกค่าผ่านทาง"}.get(f.state,"ระวังตัว")
	return "%s    /    อิทธิพลของเรา %d    /    ของในค่าย %d หน่วย"%[relation,w.tenure.influence,f.goods]

func market(w,g):
	var f=w.townsfolk.groups[g.faction]
	var choices=[]
	for i in OFFERS.size():
		choices.append(OFFERS[i]+"   •   "+("%d อิทธิพล"%price(f,i) if f.state in ["ally","truce"] else "ยังไม่เปิดค้า"))
	return choices+["ช่วงนี้ที่ค่ายเป็นยังไงบ้าง?","กลับไปคุยต่อ"]

func trade(w,g,i):
	var j=w.journey
	var f=w.townsfolk.groups[g.faction]
	if i==5:
		reset()
		w.townsfolk.greeting(w,g)
		return
	if i==4:
		var living=f.members.filter(func(person):return person.hp>0).size()
		j.line=["ตอนนี้เราเหลือกัน %d คน ต้องประคองค่ายนี้ให้ได้"%living,"ถ้าจะออกไปหาเสบียง ลองดูแถว"+w.city.title(f.shop),"ตอนออกตรวจ ฉันมองหาทางกลับค่ายไว้ก่อนเสมอ","ฉันอยู่เฝ้าทางเข้า ใครกลับช้าฉันจะรอเปิดประตูให้"][g.id]
	elif f.state not in ["ally","truce"]: j.line="ช่วยเรื่องของค่ายเราก่อน แล้วค่อยกลับมาคุยเรื่องราคา"
	elif f.goods<1: j.line="ของหมดแล้ว ต้องรอรถขนเสบียงกลับมาก่อน"
	elif w.tenure.influence<price(f,i): j.line="ขาดอิทธิพลอีก %d ถึงจะแลกได้"%(price(f,i)-w.tenure.influence)
	elif w.outfit.fits(w,["Food","Medkit","Parts","Rifle rounds"][i],6 if i==3 else 1)<(6 if i==3 else 1): j.line="กระเป๋าเต็ม ฝากของก่อนแลก"
	else:
		f.goods-=1
		w.tenure.influence-=price(f,i)
		match i:
			0: w.meals+=1
			1: w.kits+=1
			2: w.parts+=1
			3: w.reserve[1]+=6
		j.line="ตกลง รับ"+OFFERS[i]+"ไปได้เลย"
		if w.auto_save: w.checkpoint()
	j.topic=market_status(w,f)
