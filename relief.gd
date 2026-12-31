extends RefCounted

# Only patrol members leave camp. Their health and coordinates stay in the
# faction roster, including while they are deployed.
var faction = -1
var squad = []
var eta = 0.
var leaving = 0.
var destination = Vector2.ZERO
var posts = [-1,1]

func alert(w):
	return w.camp!=w.HOME and (w.defense.countdown>=0. or not w.defense.horde.is_empty())

func save():
	if faction<0: return []
	return [faction,squad.duplicate(),eta,leaving,destination,posts.duplicate()]

func restore(data):
	if data.is_empty(): return
	faction = data[0]
	squad = data[1].duplicate()
	eta = data[2]
	leaving = data[3]
	destination = data[4]
	posts = data[5].duplicate()

func valid(data,groups,sites):
	if not data is Array: return false
	if data.is_empty(): return true
	if data.size()!=6 or not data[0] is int or data[0] not in range(4): return false
	if not data[1] is Array or data[1].size() not in [1,2]: return false
	for id in data[1]:
		if not id is int or id not in [2,3] or id>=groups[data[0]][5].size() or data[1].count(id)!=1: return false
	for i in [2,3]:
		if not data[i] is float or not (data[i]>=0. and data[i]<=30.): return false
	if not data[5] is Array or data[5].size()!=2: return false
	for post in data[5]:
		if not post is int or post not in [-1,0,1]: return false
	return sites.has(data[4]) and sites[data[4]][0]

func assigned(g):
	return faction==g.faction and g.id in squad

func choose(w):
	var best = null
	for f in w.townsfolk.groups:
		if f.state!="ally" or not f.members.any(func(g):return g.id>=2 and g.hp>0): continue
		if w.city.target==f.base: return f
		if best==null or f.base.distance_squared_to(w.camp)<best.base.distance_squared_to(w.camp): best = f
	return best

func radio(w):
	if not alert(w) or faction>=0: return
	var f = choose(w)
	if f==null:
		w.notice = "ช่วยค่ายอื่นหรือแบ่งอาหารเพื่อสร้างพันธมิตรก่อน"
		w.notice_time = 4.
		return
	faction = f.id
	destination = w.camp
	for g in f.members:
		if g.id<2 or g.hp<=0: continue
		squad.append(g.id)
		if w.level(5)<2: break
	eta = float(maxi(4,9+ceili(f.base.distance_to(destination)/80.)-3*w.level(5)))
	w.townsfolk.announce(w,f,"รับทราบ ส่งกำลังเสริม %d คน"%squad.size())
	if w.auto_save: w.checkpoint()

func relocate(w,g,at):
	var q = w.free_place(at,g.body)
	if q==null: return false
	g.p = q
	g.next = q
	g.body.position = w.pos(q)
	g.repath = 0.
	g.stuck = 0.
	g.sidestep = 0.
	return true

func clear_call():
	faction = -1
	eta = 0.
	leaving = 0.
	squad.clear()
	posts = [-1,1]

func tick(w,dt):
	if faction<0: return
	var f = w.townsfolk.groups[faction]
	var team = f.members.filter(func(g):return assigned(g) and g.hp>0)
	var done = not alert(w) or destination!=w.camp or f.state!="ally"
	if team.is_empty():
		if done or f.state=="fallen": clear_call()
		return
	var gate = w.gate(destination)
	if eta>0.:
		if done:
			clear_call()
			return
		eta = maxf(0.,eta-dt)
		if eta>0.: return
		for g in team:
			var side = -1 if g.id==2 else 1
			if not relocate(w,g,gate+Vector2(side*7,4)): squad.erase(g.id)
		if squad.is_empty():
			clear_call()
			w.townsfolk.announce(w,f,"เส้นทางถูกปิด ลองเรียกอีกครั้ง")
			return
		w.townsfolk.announce(w,f,"กำลังเสริมถึงหน้าประตูแล้ว")
	if done or leaving>0.:
		done = true
		leaving += dt
	if leaving>=5.:
		for g in team:
			if relocate(w,g,g.home): squad.erase(g.id)
		if squad.is_empty() or squad.all(func(i):return f.members[i].hp<=0): clear_call()
		else: leaving = 5.
		return
	for g in team:
		if not assigned(g): continue
		g.hit -= dt
		g.fire -= dt
		g.stagger -= dt
		w.reset_gun(g.body,dt)
		w.motion.soil(g.body,g.hp,100)
		w.combat_pose(g.body,false,0.)
		if g.stagger>0. or w.make_way(g,dt): continue
		if not done and w.townsfolk.defend(w,f,g,dt):
			g.task = "ช่วยป้องกันฐาน"
			w.stride(g.body,0.,0.)
			continue
		var side = -1 if g.id==2 else 1
		var goal = gate+(Vector2(side*10,7) if done else Vector2(posts[g.id-2]*3,2 if posts[g.id-2]!=0 else 3))
		g.task = "กลับค่าย" if done else "กำลังเสริม"
		if w.townsfolk.walk(w,g,goal,dt,3.65,.42):
			w.stride(g.body,0.,0.)
			g.body.rotation.y = PI

func button(w):
	return Rect2(w.hud.size/2+Vector2(-616,255),Vector2(265,66)) if w.map_open else Rect2(Vector2(w.hud.size.x*.5-422,277),Vector2(211,76))

func draw(w):
	if not alert(w): return
	var f = w.townsfolk.groups[faction] if faction>=0 else choose(w)
	var title = "[Y] ขอกำลังเสริม"
	var text = f.name if f!=null else "ยังไม่มีค่ายพร้อมช่วย"
	if faction>=0:
		title = f.name
		var alive = f.members.filter(func(g):return assigned(g) and g.hp>0).size()
		text = "กลับค่าย" if leaving>0. else "มาถึงใน "+w.construction.duration_text(eta*w.GAME_MINUTES_PER_SECOND) if eta>0. else "ช่วยรบ %d คน"%alive if alive else "สูญเสียกำลังเสริม"
	var r = button(w)
	var color = Color("93e1d9") if faction>=0 else Color("ffce89")
	w.hud.draw_rect(r,Color("10232bf5"))
	w.hud.draw_rect(r,color,false,1.5)
	for i in 2:
		w.hud.draw_string(w.ui_font,r.position+Vector2(3,26+i*26),title if i==0 else text,HORIZONTAL_ALIGNMENT_CENTER,r.size.x-6,19 if i==0 else 16,color if i==0 else Color.WHITE)

func pins(w,rect,origin,scale_px):
	if faction<0 or eta>0.: return
	for g in w.townsfolk.groups[faction].members:
		if assigned(g) and g.hp>0: w.pin(rect,origin,g.p,scale_px,"50dfff",5)

func deployed(g):
	return g.has("faction") and assigned(g) and eta<=0. and leaving<=0.

func greet(w,g):
	var post = ["ฝั่งตะวันตก","หน้าประตู","ฝั่งตะวันออก"][posts[g.id-2]+1]
	w.journey.topic = "%s  •  ชีวิต %d/100  •  %s"%[w.townsfolk.groups[faction].name,g.hp,post]
	w.journey.line = "ผมบาดเจ็บ ขอชุดยาหน่อย!" if g.hp<75 else "เรามาช่วยแล้ว อยากให้คุมทางไหน?"

func answer(w,g,i):
	var j = w.journey
	if i==5:
		j.close(w)
		return
	if i==4:
		var near = w.near_people()
		if near.size()>1: j.open(w,near[(near.find(g)+1)%near.size()])
		else: greet(w,g)
		return
	if i==3:
		if g.hp>=100:
			j.line = "ยังไหว เก็บยาไว้ให้คนเจ็บเถอะ"
			return
		if w.kits<=0:
			j.line = "ไม่มีชุดยาเหลือแล้ว"
			return
		w.kits -= 1
		g.hp = 100
		greet(w,g)
		j.line = "ขอบคุณ กลับไปช่วยยิงได้แล้ว"
	elif i in [0,1,2]:
		var index = g.id-2
		if posts[1-index]==i-1: posts[1-index] = posts[index]
		posts[index] = i-1
		for mate in w.townsfolk.groups[faction].members:
			if assigned(mate): mate.repath = 0.
		greet(w,g)
		j.line = "รับทราบ จะเข้าประจำจุดทันทีที่ทางโล่ง"
	if w.auto_save: w.checkpoint()
