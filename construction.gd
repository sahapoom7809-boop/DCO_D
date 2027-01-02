extends RefCounted

const TOWER = 6
const GATE = 7
const CLINIC = 8
var towers = {}
var job = {}
var frame
var rate = 0.
var high_hammer = false
var count = 0
var pending = []
var reserved_parts = {}
var last_watch = -1
var upkeep=preload("res://maintenance84.gd").new()

func worker_name(w):
	return w.guards[upkeep.worker].title if upkeep.worker in range(w.guards.size()) else ""

func budget(w,site):
	return w.parts+(int(w.stash.get("Parts",0)) if site==w.camp and w.near_store() else 0)

func pay(w,site,cost):
	var from_home = mini(cost,budget(w,site)-w.parts)
	if from_home>0:
		w.stash.Parts -= from_home
		if w.stash.Parts==0: w.stash.erase("Parts")
	w.parts -= cost-from_home
	return from_home

func save():
	var work = job.duplicate()
	if not reserved_parts.is_empty(): work["paid_from_store"]=reserved_parts.duplicate()
	return [towers.duplicate(),work,pending.duplicate(),last_watch]

func restore(w,data):
	if data.is_empty(): return
	if data.size()==4:
		pending = data[2].duplicate()
		last_watch = data[3]
	towers = data[0]
	for p in towers:
		towers[p] = int(towers[p])
		for idx in total(p): tower(w,p,idx)
	job = data[1].duplicate()
	reserved_parts = job.get("paid_from_store",{}).duplicate()
	job.erase("paid_from_store")
	if not job.is_empty():
		if job.kind<TOWER: job.at=w.pad_at(job.site,job.kind)
		elif job.kind in [7,11]: job.at=w.gate(job.site)
		if job.total<=12.:
			var fraction = job.done/job.total
			job.total = 120. if job.kind in [GATE,CLINIC] else 240. if job.kind==TOWER else 60.*(3+w.level(job.kind))
			job.done = job.total*fraction
		scaffold(w)

func name_of(w,k):
	return w.FAC[k] if k<6 else ["ป้อมยาม","ซ่อมประตู","คลินิก","แนวป้องกันรอบฐาน","ซ่อมกำแพงและประตู","พัฒนากำแพงและประตู"][k-6]

func position_of(k):
	if job.is_empty(): return -1
	if job.kind==k: return 0
	return 1+pending.find(k) if k in pending else -1

func cost_of(w,k):
	return 3 if k==TOWER else w.build_cost(k)

func slots_reserved(w):
	if job.is_empty(): return 0
	var slots = 0
	for k in [job.kind]+pending:
		if k<TOWER and w.level(k)==0: slots += 1
	return slots

func report(w,message):
	w.notice = message
	w.notice_time = 3.
	w.hud.queue_redraw()

func start(w,k,site,at,cost,minutes):
	if not job.is_empty():
		if site!=job.site or job.kind>TOWER or k>TOWER:
			report(w,"รอให้งานเดิมเสร็จก่อน")
		elif position_of(k)>=0: report(w,"มีงานนี้ในรายการแล้ว")
		elif pending.size()>=2: report(w,"คิวเต็มแล้ว")
		elif k<TOWER and w.level(k)==0 and w.daily.full(w,k):
			report(w,"พื้นที่ก่อสร้างถูกจองครบแล้ว")
		elif budget(w,site)<cost: report(w,"อะไหล่ไม่พอ")
		else:
			var paid = pay(w,site,cost)
			if paid>0: reserved_parts[k]=paid
			pending.append(k)
			report(w,"เพิ่มในคิว • "+name_of(w,k))
			if w.auto_save: w.checkpoint()
		return
	if budget(w,site)<cost:
		report(w,"อะไหล่ไม่พอ")
		return
	pay(w,site,cost)
	w.managing = false
	w.fingers.clear()
	w.notice_time = 0.
	begin(w,k,site,at,minutes)
	if w.auto_save: w.checkpoint()

func begin(w,k,site,at,minutes):
	job = {"kind":k,"site":site,"at":at,"total":float(minutes),"done":0.}
	rate = 0.
	count = 0
	scaffold(w)

func advance(w):
	if pending.is_empty(): return
	var k = pending.pop_front()
	reserved_parts.erase(k)
	if k==TOWER:
		begin(w,k,w.camp,anchor(w,w.camp,total(w.camp)),240)
	else:
		begin(w,k,w.camp,w.pad_at(w.camp,k),60*(3+w.level(k)))

func undo(w):
	if pending.is_empty(): return
	var k = pending.pop_back()
	var refund = cost_of(w,k)
	var credit = mini(refund,reserved_parts.get(k,0))
	reserved_parts.erase(k)
	w.supply.store(w,"Parts",credit)
	w.parts += refund-credit
	report(w,"ยกเลิก "+name_of(w,k)+" • คืน %d อะไหล่"%refund)
	if w.auto_save: w.checkpoint()

func panel(w,p):
	if job.is_empty(): return
	var gold = Color("f3c987")
	var mint = Color("9be1c2")
	var origin = p+Vector2(-499,-182)
	w.hud.draw_rect(Rect2(origin,Vector2(430,257)),Color("12272e"))
	w.label_at(origin+Vector2(15,29),"ก่อสร้าง   •   %d / 3 งาน"%(pending.size()+1),20,gold)
	w.label_at(origin+Vector2(15,63),name_of(w,job.kind)+"   %d%%"%int(100*job.done/job.total),20,Color.WHITE)
	var bar = Rect2(origin+Vector2(15,77),Vector2(395,6))
	w.hud.draw_rect(bar,Color("364951"))
	bar.size.x *= job.done/job.total
	w.hud.draw_rect(bar,mint)
	for i in 2:
		var line = name_of(w,pending[i])+" • %d ชม. • จอง %d ชิ้น"%[4 if pending[i]==TOWER else 3+w.level(pending[i]),cost_of(w,pending[i])] if i<pending.size() else "ว่าง"
		w.label_at(origin+Vector2(15,114+i*33),"คิว %d    "%(i+1)+line,18,mint if i<pending.size() else Color("91a7ac"))
	if pending.is_empty():
		w.label_at(origin+Vector2(15,188),"เลือกอาคารอื่นเพื่อเพิ่มงาน",18,Color.WHITE)
		w.label_at(origin+Vector2(15,220),"ไปที่จุดก่อสร้างแล้วกดเข้าร่วม",16,mint)
	else: w.chip(w.fort_rect(10),"[X] ยกเลิกคิวท้าย • คืน %d อะไหล่"%cost_of(w,pending.back()))

func scaffold(w):
	frame = Node3D.new()
	w.add_child(frame)
	frame.position = w.pos(job.at)
	if job.kind in w.rooms.INDOOR:
		var slot=w.forts[job.site].layout.find(job.kind)
		var side=1. if slot==0 else -1. if slot==3 else 0.
		var width=1.8 if slot in [0,3] else 2.71
		var middle=side*.5
		w.block(frame,Vector3(middle,.124,0),Vector3(width,.042,.845),"b19060")
		for j in 8:
			var beam=w.block(frame,Vector3(middle,.184+j*.094,.09*sin(j)),Vector3(width-.075,.08,.42),"a27948" if j%2 else "856643")
			beam.set_meta("stage",j/9.)
		update_frame()
		return
	var height = 2.5 if job.kind==TOWER else .15
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			w.block(frame,Vector3(x,1.2+height*.5,z),Vector3(.09,2.4+height,.09),"97754e")
	for i in 8:
		var bar = w.block(frame,Vector3(0,height+.44+.23*i,1 if i%2 else -1),Vector3(2.22,.125,.14),"d99e45" if i%2 else "88613d")
		bar.set_meta("stage",i/9.)
	for i in 4:
		w.block(frame,Vector3(.8,.22+i*.115,0),Vector3(.32,.11,2.3),"a27c52")
	update_frame()

func update_frame():
	for node in frame.get_children():
		if node.has_meta("stage"): node.visible = job.done/job.total>=node.get_meta("stage")

func work(w,g,dt):
	if job.get("maintenance84",false) and (g.id!=upkeep.worker or not upkeep.eligible(w,g)):
		if g.life.job==9: w.end_shift(g)
		return false
	if job.is_empty() or w.homestead.alarm or (g.order=="base" and (w.patrol.shift(w,g)!=0 or g.life.job in [6,7] or g.life.food<34 and w.stash.get("Food",0)>0)) or g.get("tower",false) or not g.joined or g.order not in ["base","follow"] or g.hp<55 or g.life.energy<22 or (g.p.distance_to(job.at)>19 and (job.kind!=10 or not w.supply.on_site(w,g))) or g.life.preference==8:
		if g.life.job==9: w.end_shift(g)
		return false
	if g.life.job!=9:
		w.end_shift(g)
		var aim = job.at
		var target = null
		var best = INF
		for i in 16:
			var spot = (aim+Vector2.from_angle(i*TAU/16)*2.).round()
			if job.kind in [9,10,11] and not w.homestead.inside(w,job.site,spot): continue
			if not w.floor_clear(spot) or w.occupied_by_actor(spot,g.body): continue
			if w.guards.any(func(a):return a.life.job==9 and a.life.target==spot): continue
			if g.p.distance_to(spot)<best:
				target = spot
				best = g.p.distance_to(spot)
		if target==null: return false
		g.repath=0.
		g.life.job = 9
		g.life.focus = aim
		g.life.target = target
	if not g.active:
		if not w.walk_to_duty(g,dt): return true
		g.active = true
		g.p = g.life.target
		g.body.position = w.pos(g.p)
		w.prepare_pose(g)
	g.task = "ซ่อมแนวรั้ว" if job.kind==10 else "กำลังก่อสร้าง"
	g.life.time += dt
	g.life.energy = maxf(0,g.life.energy-dt*.115)
	w.animate_duty(g)
	return true

func tick(w,dt):
	upkeep.tick(w,dt)
	if not w.homestead.alarm and towers.has(w.camp) and w.guards.filter(func(a):return a.get("tower",false)).size()<total(w.camp):
		for person in w.members():
			if not person.get("tower",false) and vacant(w,person):
				if person.life.job>=0: w.end_shift(person)
				w.begin_shift(person,8)
				break
	if job.is_empty(): return
	count = 0
	rate = 0.
	var safe = w.homestead.approach_clear(w,job.site) if job.kind==GATE else not w.danger(w.player)
	if w.activities.active== -1 and safe and not w.homestead.alarm and w.activities.near(w,job.at):
		count = 1
		rate = 1.+w.rank_of(w.xp[4])*.09+w.skills.expertise(w,4)
	for g in w.guards:
		if g.life.job!=9 or not g.active or g.hp<=0 or w.homestead.alarm: continue
		count += 1
		rate += .67+.1*w.rank_of(g.life.work)+w.skills.expertise(w,4,g)+(.21 if g.bio.perk==5 else 0.)
	# Extra hands save time, with diminishing returns on a crowded site.
	if rate>1.:
		var extra = job.total/60.-1.
		rate = 1.+extra*(rate-1.)/(extra+rate-1.)
	if w.homestead.alarm or (job.kind==GATE and not safe) or (job.kind in [10,11] and w.danger(job.at)): rate = 0.
	job.done = minf(job.total,job.done+dt*w.GAME_MINUTES_PER_SECOND*rate)
	update_frame()
	if job.done<job.total: return
	if job.kind<6 and w.level(job.kind)==0 and w.rooms.blocked(w,job.site,job.kind):
		rate = -1.
		return
	var k = job.kind
	var site = job.site
	if w.activities.active== -1:
		w.skills.award(w,4,3)
		w.activities.stop(w)
	job = {}
	frame.queue_free()
	for g in w.guards:
		if g.life.job==9:
			if g.active: w.skills.award(w,4,3,g)
			w.end_shift(g)
	match k:
		GATE: w.repair(site,true)
		CLINIC: w.install_clinic()
		9: w.defense.build(w,site)
		10,11: w.defense.finish(w,site,k==11)
		TOWER:
			var index = total(site)
			towers[site] = index+1
			tower(w,site,index)
			for g in w.members():
				if g.order=="base" and g.life.preference in [-1,8]: w.end_shift(g)
		_: w.finish_build(k)
	advance(w)
	w.notice = name_of(w,k)+" • เสร็จแล้ว"+("  /  เริ่ม"+name_of(w,job.kind) if not job.is_empty() else "")
	w.notice_time = 3.
	if w.auto_save: w.checkpoint()

# Saved work uses game minutes. Older saves keep their completion fraction.
func duration_text(minutes):
	var left = maxi(0,ceili(minutes-.000001))
	if left<60: return "%d นาที"%left
	if left%60==0: return "%d ชม."%int(left/60.)
	return "%d ชม. %02d นาที"%[int(left/60.),left%60]

func finish_text(w,minutes):
	var end = ceili(w.clock*w.MINUTES_PER_TICK+minutes-.000001)
	var stamp = "%02d:%02d"%[int(end/60.)%24,end%60]
	return ("พรุ่งนี้ " if end>=1440 else "")+stamp

func draw(w):
	if job.is_empty() or w.map_open: return
	var box = Rect2(Vector2(w.hud.size.x*.5-213,195),Vector2(426,78))
	var ratio = job.done/job.total
	var status = "ย้ายคนหรือรถออกจากพื้นที่" if rate<0 else "เข้าใกล้จุดสร้างแล้วกดเข้าร่วม หรือรอคนงาน"
	if rate>0.:
		var left = (job.total-job.done)/rate
		status = "เหลือ "+duration_text(left)+"   •   เสร็จราว "+finish_text(w,left)
	w.hud.draw_rect(box,Color("102027ed"))
	w.label_at(box.position+Vector2(13,26),name_of(w,job.kind)+"   %d%%   •   %d คน"%[int(100*ratio),count],18,Color("ffda94"))
	w.label_at(box.position+Vector2(13,53),status,17,Color("a5ebd6"))
	w.hud.draw_rect(Rect2(box.position+Vector2(10,65),Vector2(406,5)),Color("41595d"))
	w.hud.draw_rect(Rect2(box.position+Vector2(10,65),Vector2(406*ratio,5)),Color("78e0ba"))

func total(p):
	return int(towers.get(p,0))

func limit(w,p):
	return 4 if w.forts[p].r>10 else 3 if w.forts[p].r==10 else 2

func anchor(w,p,index):
	if index==3: return p+Vector2(-11,7)
	if index==0: return w.gate(p)+Vector2.UP
	var i = w.rooms.style(w.SITES.find(p))
	var offset = [Vector2(-4,4),Vector2(-3,6),Vector2(-4,8),Vector2(-4,8),Vector2(-4,4),Vector2(-4,6)][i]
	if index==2: offset = Vector2(8,5) if i==2 else Vector2(6,8)
	return p+offset

func free_post(w,g):
	for i in total(w.camp):
		if not w.guards.any(func(a):return a!=g and a.get("tower",false) and a.get("post",0)==i): return i
	return -1

func tower(w,p,index):
	var root = Node3D.new()
	w.add_child(root)
	root.position = w.pos(anchor(w,p,index))
	for x in [-1.55,1.55]:
		for z in [-1.25,1.25]:
			w.block(root,Vector3(x,2.4,z),Vector3(.17,4.8,.17),"725039")
			w.block(root,Vector3(x,2.53,z),Vector3(.23,.43,.23),"424941")
		for i in 2:
			w.block(root,Vector3(x,3.12+i*.47,0),Vector3(.11,.11,2.55),"ae8a59")
		w.block(root,Vector3(x,1.5,0),Vector3(.12,3.26,.14),"77573b").rotation.x = .74
	for i in 11: w.block(root,Vector3(0,2.67,-1.25+i*.25),Vector3(3.4,.17,.23),"96704e" if i%2 else "805e40")
	for z in [-1.25,1.25]:
		w.block(root,Vector3(0,3.53,z),Vector3(3.22,.12,.12),"b79262")
		for i in 6: w.oval(root,Vector3(i*.51-1.27,2.95,z),Vector3(.59,.39,.39),"8c8564")
	for x in [-1.37,-.77]: w.block(root,Vector3(x,1.43,-1.38),Vector3(.07,2.94,.075),"535b56")
	for i in 8: w.block(root,Vector3(-1.07,.28+i*.31,-1.38),Vector3(.64,.06,.09),"a1a293")
	for i in 12: w.block(root,Vector3(-1.76+i*.32,4.94,-1.04),Vector3(.33,.095,1.21),"495e59" if i%2 else "5f7368").rotation.x = -.12
	w.block(root,Vector3(0,4.77,1.35),Vector3(.64,.23,.17),"ffd08a")

func vacant(w,g):
	if not towers.has(w.camp) or not g.joined or g.order!="base": return false
	if g.get("tower",false): return true
	if not w.supply.ready(w,g) or free_post(w,g)<0: return false
	var pool = w.guards.filter(func(a):return a.joined and not w.recovery_team.resting(a) and w.supply.ready(w,a) and not a.get("tower",false) and a.order=="base" and a.hp>=84 and a.life.food>=34 and a.life.energy>=28 and w.patrol.shift(w,a)!=1 and (a.life.preference in [-1,8] or w.patrol.shift(w,a)==2) and a.p.distance_to(w.camp)<18. and not a.in_car)
	var assigned = pool.filter(func(a):return w.patrol.shift(w,a)==2)
	if assigned.is_empty(): assigned=pool.filter(func(a):return a.life.preference==8)
	if not assigned.is_empty(): pool = assigned
	if pool.is_empty(): return false
	for a in pool:
		if a.id>last_watch: return a==g
	return pool.front()==g

func watch(w,g,dt):
	if not g.get("tower",false) or not g.active: return false
	if not w.supply.resupply(w,g): return false
	var front = w.gate(w.camp)+Vector2(0,.95)
	if g.get("post",0)>0: front.x = anchor(w,w.camp,g.post).x
	var target = null
	var limit_m = (19. if 2 in w.daily.addons(w) else 15.)+w.rank_of(g.life.shots)*.6
	var best = INF
	for e in w.enemies:
		var inner = w.homestead.inside(w,w.camp,e.p)
		var from_point = g.p
		var d = from_point.distance_to(e.p)
		# Prefer a visible breach, then cover the gate from the parapet.
		var score = d if inner else limit_m+d
		if d<limit_m and score<best and w.daily.shot(w,from_point,e.p):
			target = e
			best = score
	w.routine(g,dt)
	if not g.active: return true
	if g.get("rearming",false):
		if g.fire>0.:
			g.tool.visible = false
			g.task = "บรรจุกระสุน"
			g.body.set_meta("guard_reload",sin(PI*clampf(g.fire/1.45,0.,1.)))
			w.combat_pose(g.body,true,dt)
			g.body.remove_meta("guard_reload")
			return true
		g.rearming = false
	if target==null: return true
	g.tool.visible = false
	var dir = g.p.direction_to(target.p)
	g.body.rotation.y = atan2(-dir.x,-dir.y)
	w.combat_pose(g.body,true,dt)
	if g.fire<=0 and g.ammo>0:
		g.fire = (.94-.04*w.rank_of(g.life.shots))*w.instincts.cadence(g.bio)
		g.ammo -= 1
		if randf()>w.skills.accuracy(w,g,g.p.distance_to(target.p)):
			w.blast(g.body,target.p+dir.orthogonal()*1.4,false,true)
			return true
		w.blast(g.body,target.p,true,true)
		w.skills.shot(w,g.p.distance_to(target.p),"Rifle",g)
		target.hp -= w.instincts.shot(w,1,g.p.distance_to(target.p),g)
		if target.hp<=0:
			w.collapse(target.body,dir)
			w.enemies.erase(target)
	return true

# The work hammer is a pose, never an inventory grant. Attacks and movement
# take precedence so the player can immediately break away to defend the site.
