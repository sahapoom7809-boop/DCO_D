extends RefCounted

# Profiles follow the character through leadership changes, never the guard slot.
const TRAITS=["รักสันโดษ","ชอบเข้าสังคม","กลัวความมืด","ใจสู้","หลับง่าย","ขี้กังวล","มองโลกดี","รักครอบครัว","ชอบแข่งขัน","ชอบแบ่งปัน","ติดบ้าน","รักอิสระ"]
const EFFECT=["อยู่ลำพังคลายเครียด","มีเพื่อนแล้วอุ่นใจ","กลางคืนเครียดขึ้น","ทนแรงกดดันในศึก","ฟื้นตัวไวตอนพัก","ห่วงเมื่อบาดเจ็บ","ขวัญขึ้นเมื่อปลอดภัย","สนิทกับเพื่อนง่าย","ผิดใจกันง่ายเมื่อเหนื่อย","แบ่งอาหารได้ผลดีขึ้น","ผ่อนคลายในฐาน","ชอบออกสำรวจ"]
const ROLE=["นักเจรจา","นักแกะรอย","นักกู้ภัย","ช่างสนาม","นักจิตวิทยา","คนส่งของ"]
const BONUS=["ผูกมิตรเร็วขึ้น","ค้นของเร็วขึ้น","พกยากลับจากภารกิจคู่","เก็บอะไหล่เพิ่มเมื่อกลับ","ช่วยเพื่อนลดเครียด","เดินเร็วขึ้นระหว่างสำรวจ"]
var data={"mind":{},"ties":{},"pair":[],"log":[]}
var shown=false
var selected=0
var timer=0.
var reply=""

func key(b):
	return int(b.roll)*32+b.face

func traits(b):
	return preload("res://character79.gd").traits(b)

func role(b):
	return posmod(int(b.roll/13)+b.face*5,6)

func mind(b):
	var k=key(b)
	if not data.mind.has(k): data.mind[k]=[0.,0.,0.,0.]
	return data.mind[k]

func link(a,b):
	var i=key(a)
	var j=key(b)
	return mini(i,j)*32768+maxi(i,j)

func bond(a,b):
	return data.ties.get(link(a,b),0.)

func change(a,b,n):
	data.ties[link(a,b)]=clampf(bond(a,b)+n,-100.,100.)

func valid(d):
	if not d is Dictionary or not d.has_all(["mind","ties","pair","log"]): return false
	if not d.mind is Dictionary or not d.ties is Dictionary or not d.pair is Array or not d.log is Array: return false
	if d.mind.size()>32 or d.ties.size()>512 or d.log.size()>4 or d.pair.size() not in [0,2]: return false
	for x in d.pair:
		if not x is int or x not in range(12) or d.pair.count(x)!=1: return false
	for x in d.log:
		if not x is String or x.length()>140: return false
	for x in d.mind:
		if not x is int or not d.mind[x] is Array or d.mind[x].size()!=4: return false
		for y in d.mind[x]:
			if not y is float or not (y>=0. and y<=500.): return false
	for x in d.ties:
		if not x is int or not d.ties[x] is float or not absf(d.ties[x])<=100.: return false
	return true

func news(w,msg):
	data.log.push_front(msg.left(140))
	data.log.resize(mini(4,data.log.size()))
	if w.notice_time<=0:
		w.notice=msg
		w.notice_time=4.

func mourn(w,b):
	for g in w.members():
		var m=mind(g.bio)
		m[1]=120.+maxf(0.,bond(b,g.bio))
		g.life.mood=maxf(0.,g.life.mood-12.-maxf(0.,bond(b,g.bio))*.16)
	news(w,"ชุมชนไว้อาลัยให้ "+b.name)

func partner(w,g):
	if g.id not in data.pair: return null
	return w.guards[data.pair[1-data.pair.find(g.id)]]

func cancel(w,msg):
	var ids=data.pair.duplicate()
	data.pair.clear()
	for id in ids:
		var g=w.guards[id]
		if g.joined and g.order=="scout":
			w.end_shift(g)
			g.order="base"
			g.goal=w.camp
	news(w,msg)

func escort(w,g,dt):
	if data.pair.size()!=2 or data.pair[1]!=g.id: return false
	var lead=w.guards[data.pair[0]]
	g.task="คุ้มกัน "+lead.title
	w.go_to(g,lead.p,dt,4.65,1.55)
	return true

func delivered(w,g):
	var peer=partner(w,g)
	if peer==null or data.pair[0]!=g.id or peer.p.distance_to(g.p)>7.: return
	var jobs=[role(g.bio),role(peer.bio)]
	w.meals+=1
	if 2 in jobs: w.kits+=1
	if 3 in jobs: w.parts+=2
	change(g.bio,peer.bio,16.)
	w.skills.award(w,1,1,peer,2)
	cancel(w,"ทีมกลับถึงฐาน • อาหารพิเศษ +1"+("  ยา +1" if 2 in jobs else "")+("  อะไหล่ +2" if 3 in jobs else ""))

func tick(w,dt):
	timer-=dt
	if timer>0.: return
	timer=2.
	var members=w.members()
	for id in data.pair:
		var g=w.guards[id]
		if not g.joined or g.order!="scout" or w.homestead.alarm or g.hp<45 or w.recovery_team.infected(g.bio) or mind(g.bio)[0]>=85 or g.life.energy<10 or w.camp==w.HOME:
			cancel(w,"ยุติภารกิจคู่ • เรียกทีมกลับ")
			break
	for g in members:
		if g.hp<=0: continue
		var b=g.bio
		var m=mind(b)
		var s=g.life
		var t=traits(b)
		var near=g.p.distance_to(w.player)<8.
		var danger=w.danger(g.p)
		var base=w.camp!=w.HOME and g.p.distance_to(w.camp)<14.
		var stress=3.4 if danger else -1.2
		if base and w.personal.packs.has(g.id):
			var bag=w.personal.packs[g.id]
			for item in ["Vest","Helmet"]:
				if bag.gear[item]>0 and w.outfit.equipped(bag.worn,w.outfit.group(item))=="": bag.worn.append(item)
		if near: change(b,w.people[0],.65 if danger else .25)
		for other in members:
			if g.id==other.id or other.hp<=0 or g.p.distance_to(other.p)>9: continue
			near=true
			if role(other.bio)==4: stress-=.9
			var tie=bond(b,other.bio)
			if danger and tie>=35: stress-=.65
			elif tie<=-15: stress+=.55
			if g.id<other.id:
				var n=.8 if danger else .35
				if 7 in t or 7 in traits(other.bio) or role(b)==0 or role(other.bio)==0: n*=1.6
				if minf(s.mood,other.life.mood)<26 or (minf(s.energy,other.life.energy)<18 and (8 in t or 8 in traits(other.bio))): n=-1.6
				var prev=bond(b,other.bio)
				change(b,other.bio,n)
				if prev<35 and bond(b,other.bio)>=35: news(w,g.title+" กับ "+other.title+" กลายเป็นเพื่อนกัน")
				if prev>-15 and bond(b,other.bio)<=-15: news(w,g.title+" ทะเลาะกับ "+other.title)
			stress+=-1. if bond(b,other.bio)>=35 else 1. if bond(b,other.bio)<=-15 else 0.
		if g.id in data.pair: s.energy=maxf(0.,s.energy-.35)
		if s.energy<20 or s.food<25: stress+=2.
		if m[1]>0: stress+=1.6
		if (0 in t and not near) or (1 in t and near) or (4 in t and s.job==6) or (10 in t and base) or (11 in t and g.order=="scout"): stress-=1.5
		if 2 in t and w.night(): stress+=1.5
		if 3 in t and danger: stress-=1.7
		if 5 in t and g.hp<60: stress+=1.8
		if 6 in t and not danger: s.mood=minf(100.,s.mood+.45)
		if 4 in t and s.job==6 and g.active: s.energy=minf(w.skills.max_energy(w,g),s.energy+1.5)
		m[0]=clampf(m[0]+stress,0.,100.)
		m[1]=maxf(0.,m[1]-2.)
		m[2]=maxf(0.,m[2]-2.)
		s.mood=clampf(s.mood+(-1.5 if m[0]>70 else .65 if not danger and 6 in t else 0.),0.,100.)
		if s.mood<10 and m[0]>=85 and not g.in_car and g.order=="base" and base:
			m[3]+=2.
			if m[3]==2.: news(w,g.title+" คิดจะออกจากทีม • คุยในหน้าสายสัมพันธ์")
			if m[3]>=90. and g.body!=w.medic and not w.rescue.special(g):
				w.end_shift(g)
				g.joined=false
				g.order="free"
				m[3]=0.
				s.mood=32.
				news(w,g.title+" ออกจากทีมแล้ว • ไปชวนกลับได้")
		else: m[3]=0.

func rect(w,i):
	var p=w.hud.size*.5
	if i==-1: return w.hub.tab(w,5) if not shown else Rect2(p+Vector2(-548,-308),Vector2(266,55))
	if i<9 or i>=12: return Rect2(p+Vector2(-548,-238+45*(i if i<9 else i-3)),Vector2(236,42))
	return Rect2(p+Vector2(-278+275*(i-9),76),Vector2(259,52))

func eligible(w,g):
	return g.hp>=60 and g.life.energy>=25 and not g.in_car and not w.recovery_team.infected(g.bio) and g.p.distance_to(w.camp)<15 and mind(g.bio)[0]<75 and g.order!="scout" and not w.homestead.alarm

func act(w,g,i):
	var m=mind(g.bio)
	if i==11:
		if data.pair:
			cancel(w,"เรียกทีมสำรวจกลับฐาน")
			return data.log[0]
		if w.camp==w.HOME: return "ยึดฐานก่อนออกภารกิจคู่"
		if not eligible(w,g): return "ฐานต้องปลอดภัย • ชีวิต 60+ กำลัง 25+ เครียดต่ำกว่า 75 และไม่ติดเชื้อ"
		var peer=null
		for o in w.members():
			if o.id==g.id or not eligible(w,o) or bond(g.bio,o.bio)<=-15: continue
			if peer==null or bond(g.bio,o.bio)>bond(g.bio,peer.bio): peer=o
		if peer==null: return "ต้องมีคู่หูที่พร้อมอีกหนึ่งคนที่ฐาน"
		data.pair=[g.id,peer.id]
		w.give_order(g,"scout")
		w.give_order(peer,"scout")
		news(w,g.title+" ออกหาเสบียง • "+peer.title+" คุ้มกัน")
		return data.log[0]
	if g.hp<=0: return "รอให้เพื่อนฟื้นก่อน"
	if i==10:
		if w.meals<1 or g.p.distance_to(w.player)>4.: return "ต้องมีอาหารและอยู่ใกล้เพื่อนในระยะ 4 เมตร"
		w.meals-=1
		g.life.food=minf(100.,g.life.food+45.)
	elif m[2]>0: return "คุยอีกครั้งใน %d วินาที"%ceili(m[2])
	else: m[2]=45.
	m[0]=maxf(0.,m[0]-25.)
	m[3]=0.
	g.life.mood=minf(100.,g.life.mood+(30. if i==10 and 9 in traits(g.bio) else 15.))
	change(g.bio,w.people[0],10.)
	return g.title+" • "+("ขอบคุณสำหรับข้าวมื้อนี้" if i==10 else "ยังคิดถึงคนที่จากไปอยู่เลย" if m[1]>0 else "ดีขึ้นแล้ว ขอพักสักนิดนะ" if m[0]>40 else "มีคุณอยู่ด้วยก็อุ่นใจ")

func input(w,e,tap):
	if not shown and (w.skills.shown or w.supply.shown or w.recovery_team.shown): return false
	if tap and rect(w,-1).has_point(e.position):
		shown=not shown
		reply=""
		selected=0
		w.hud.queue_redraw()
		return true
	if not shown: return false
	var team=w.members()
	if tap and team:
		for i in team.size():
			if rect(w,i if i<9 else i+3).has_point(e.position):
				selected=i
				reply=""
		for i in range(9,12):
			if rect(w,i).has_point(e.position):
				reply=act(w,team[selected],i)
				if w.auto_save: w.checkpoint()
		w.hud.queue_redraw()
	return true

func draw(w):
	var p=w.hud.size*.5
	var team=w.members()
	var gold=Color("ffd08a")
	var mint=Color("8de1c7")
	w.chip(rect(w,-1),"กลับหน้าชุมชน")
	w.label_at(p+Vector2(-263,-271),"สายสัมพันธ์   /   สุขภาพใจและทีมสำรวจ",24,mint)
	if not team:
		w.label_at(p+Vector2(-270,-120),"ชวนผู้รอดชีวิตเข้าชุมชนก่อน",24,gold)
		return
	selected=mini(selected,team.size()-1)
	for i in team.size():
		w.chip(rect(w,i if i<9 else i+3),("•  " if selected==i else "")+team[i].title)
	var g=team[selected]
	var b=g.bio
	var m=mind(b)
	w.tailor.cast.picture(w.hud,b.face,Rect2(p+Vector2(-276,-225),Vector2(119,119)))
	w.label_at(p+Vector2(-135,-192),g.title+"   /   "+w.instincts.name_of(b)+"   /   "+ROLE[role(b)],24,gold)
	w.label_at(p+Vector2(-135,-154),"ขวัญ %d   เครียด %d   ไว้ใจคุณ %d   %s"%[g.life.mood,m[0],bond(b,w.people[0]),"คิดจะลาออก" if m[3]>0 else "ไว้อาลัย" if m[1]>0 else ""],20,mint)
	w.label_at(p+Vector2(-135,-118),"ความถนัดเสริม • "+BONUS[role(b)],19,Color.WHITE)
	var t=traits(b)
	for i in 2: w.label_at(p+Vector2(-275,-74+32*i),TRAITS[t[i]]+"   •   "+EFFECT[t[i]],19,Color.WHITE)
	var j=0
	for o in team:
		if o.id==g.id: continue
		var v=bond(b,o.bio)
		w.journey.chat.fit(w,p+Vector2(-275+206*(j%4),-2+32*int(j/4)),o.title+" "+("สนิท" if v>=70 else "เพื่อน" if v>=35 else "ขัดแย้ง" if v<=-15 else "รู้จัก")+" %d"%v,201,17,gold if v<0 else mint)
		j+=1
	for i in 3: w.chip(rect(w,9+i),["ให้กำลังใจ","แบ่งอาหาร  1","เรียกทีมกลับ" if data.pair else "จัดคู่หาเสบียง"][i])
	w.journey.chat.fit(w,p+Vector2(-276,162),reply if reply!="" else "ระบบเลือกคู่หูที่สนิทที่สุดในฐาน • ถอนทีมอัตโนมัติเมื่อเสี่ยง",810,19,gold)
	for i in data.log.size(): w.journey.chat.fit(w,p+Vector2(-275,202+30*i),"•  "+data.log[i],805,17,mint)
