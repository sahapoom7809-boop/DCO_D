extends RefCounted

var spikes = {}
var day = 1
var next = 2
var countdown = -1.
var horde = []
var gates = {}
var flank = 0
var wins = 0
var landing = null
var elapsed = 0.
var next_bang = 0.

func save(w):
	return [day,next,countdown,spikes.keys(),horde.filter(func(e):return e in w.enemies).map(func(e):return w.enemies.find(e)),0.,gates.duplicate(true),flank,wins]

func restore(w,data):
	if data.is_empty(): return
	day = data[0]
	next = data[1]
	countdown = data[2]
	for site in data[3]: build(w,site)
	for id in data[4]:
		if id<w.enemies.size(): horde.append(w.enemies[id])
	if data.size()==9:
		gates = data[6].duplicate(true)
		flank = data[7]
		wins = data[8]
	elif w.camp!=w.HOME:
		gates[w.camp] = [0,clampf(100.-data[5]*5.,0.,100.)]
	for site in gates: render_gate(w,site)

func build(w,site):
	spikes[site] = true
	var gate = w.gate(site)
	for side in [-1,1]:
		for i in 9:
			var at = gate+Vector2(side*(.9+i*.33),1.14)
			w.block(w,w.pos(at,.34),Vector3(.29,.22,.82),"65472e")
			for j in 2:
				var peg = w.drum(w,w.pos(at+Vector2(0,j*.39),.48),.076,.86,"99805b",.008)
				peg.rotation.x = .62
		w.block(w,w.pos(gate+Vector2(side*2.2,1.34),.23),Vector3(3.04,.28,.24),"77593a")

func raid(w):
	var directions=[Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]
	var regular=mini(12,day+1)
	var group=w.outbreak.roaming.nearby(w)
	var count=regular+(mini(4,group.count) if group!=null else 0)
	for j in count:
		var dir=directions[(j+day)%4]
		var lane=w.daily.crossing(w,dir,2*(int(j/4)-1)) if dir!=Vector2.DOWN else []
		var at=w.gate(w.camp)+Vector2((j%3-1)*2,6+int(j/4)*2) if lane.is_empty() else lane[0]+dir*3.
		var before=w.enemies.size()
		var mutation=randi_range(1,mini(5,day-1)) if day>=3 and j%4==0 else 0
		if day>=5 and j<4 and dir==Vector2.DOWN:
			at.x=w.gate(w.camp).x
			mutation=7
		var stats=group.reserve.back() if j>=regular else []
		if stats.is_empty(): w.spawn(at,-1,mutation,true)
		else: w.spawn(at,stats[0],stats[1],true)
		if w.enemies.size()>before:
			var e=w.enemies.back()
			horde.append(e)
			if j>=regular:
				if not stats.is_empty(): e.hp=stats[2]
				group.reserve.pop_back()
				group.count-=1
				if group.count==0: w.outbreak.roaming.groups.erase(group)
			if not lane.is_empty(): e.cross=lane
			e.last=w.gate(w.camp)
			e.mode="search"
			e.memory=12.
	w.notice="ฝูงซอมบี้บุกหลายทิศ • %d ตัว"%horde.size()
	w.notice_time = 4.
	countdown = -1.
	next = day+1
	if w.auto_save: w.checkpoint()

func tick(w,dt):
	if w.clock<dt*w.CLOCK_SPEED:
		day+=1
		w.daily.refill(w)
		w.ops.outposts.pay(w)
		w.outskirts.spread(w)
	if w.camp==w.HOME: return
	if w.distress.state==w.distress.WAIT and day>=maxi(2,next) and countdown<0 and horde.is_empty() and w.clock>=200. and (w.player.distance_to(w.camp)<65 or w.members().any(func(g):return w.supply.on_site(w,g) and g.order=="base")):
		flank = posmod(w.run_seed+day+wins*2,3)-1
		countdown = 60.
		var extra=w.outbreak.roaming.nearby(w)
		w.bonds.news(w,"วิทยุฐาน • อีก 1 ชั่วโมงจะถูกบุก"+(" • มีฝูงใกล้ฐาน อาจสมทบอีก %d ตัว"%mini(4,extra.count) if extra!=null else ""))
	if countdown>=0:
		countdown -= dt
		if countdown<=0: raid(w)
	elapsed += dt
	if elapsed<.25: return
	var delta = elapsed
	elapsed = 0.
	var gate = w.gate(w.camp)
	var door = w.openings.entries.get(gate)
	if door==null: return
	var press = 0
	var fighting = not horde.is_empty()
	for e in horde.duplicate():
		if e not in w.enemies:
			horde.erase(e)
			continue
		var at = gate+Vector2(0,1)
		if e.p.distance_to(at)<1.7 and e.p.y>=gate.y: press += 1
		if e.p.y<gate.y and Geometry2D.is_point_in_polygon(e.p-w.camp,w.forts[w.camp].outline):
			at = w.camp
		elif door.open and e.p.distance_to(at)<2.: at = gate+Vector2(0,-2)
		if not e.has("cross") and e.get("mode","")!="chase":
			e.memory = 6.
			e.last = at
			e.mode = "search"
	if press>0 and not door.open:
		next_bang-=delta
		if next_bang<=0.:
			next_bang=maxf(.35,1.11-.138*press)
			w.mixer.play(w,"slam",gate,-5.,21.,.71)

	if fighting and horde.is_empty():
		wins += 1
		w.tenure.earn(250)
		w.parts += 2
		w.notice = "ป้องกันฐานสำเร็จ • เก็บอะไหล่ได้ 2 ชิ้น"
		w.notice_time = 4.
		if w.auto_save: w.checkpoint()
	if w.camp in spikes:
		for e in w.enemies.duplicate():
			var d = (e.p-gate).abs()
			if d.x>3.9 or d.y>2.1 or e.p.y<gate.y: continue
			if e.get("thorn",0.)>0:
				e.thorn -= delta
				continue
			e.thorn = 2.
			e.hp -= 1
			e.stagger = .24
			if e.hp<=0:
				w.collapse(e.body,Vector2.DOWN)
				w.enemies.erase(e)

func tier(site):
	return gates.get(site,[0,100.])[0]

func wall_max(site):
	return 130.+70.*tier(site)

func cost(site):
	return 4+2*tier(site)

func weakest(w,site):
	var loss=0.
	for pt in w.frontier.panels:
		if w.frontier.panels[pt].site==site: loss=maxf(loss,w.frontier.damage.get(pt,0.))
	return maxi(0,roundi(wall_max(site)*(1.-loss/130.)))

func maximum(site):
	return 100.+70.*gates.get(site,[0,100.])[0]

func health(site):
	return gates.get(site,[0,100.])[1]

func render_gate(w,site):
	var door = w.openings.entries.get(w.gate(site))
	if door==null: return
	door.broken = health(site)<=0.
	if door.broken and not door.open: w.openings.flip(w,door,true)
	door.node.visible = not door.broken
	var tier = mini(2,gates[site][0])
	for i in range(door.get("braces",0),tier):
		var y = .51+i*1.27
		w.block(door.node,Vector3(0,y,.31),Vector3(1.39,.19,.079),"536065")
		for x in [-.56,.56]:
			w.block(door.node,Vector3(x,y,.36),Vector3(.067,.067,.042),"b6a57b")
	door.braces = tier

func damage(w,amount):
	var site = w.camp
	if health(site)<=0.: return
	if site not in gates: gates[site] = [0,100.]
	gates[site][1] = maxf(0.,health(site)-amount)
	if health(site)<=0.:
		w.mixer.play(w,"bench",w.gate(site),-2.,23.,.46)
		render_gate(w,site)
		w.notice = "ประตูพัง! เคลียร์ทางแล้วซ่อมที่โต๊ะจัดการฐาน"
		w.notice_time = 4.
		if w.auto_save: w.checkpoint()

func finish(w,site,upgrade):
	var rank=tier(site)+int(upgrade)
	gates[site]=[rank,100.+70.*rank]
	w.frontier.mend(w,site)
	for pt in w.frontier.panels:
		if w.frontier.panels[pt].site==site: w.frontier.reinforce(w,pt)
	for pt in w.crossings.pieces:
		if pt.distance_to(site)>w.forts[site].r+11.: continue
		var old=w.crossings.pieces[pt]
		if upgrade: old[0]=1
		old[1]=100 if old[0] else 50
		w.crossings.sync(w,pt)
	render_gate(w,site)
	var at=w.gate(site)
	if w.openings.entries.has(at) and w.openings.entries[at].open:
		w.openings.pending[at]=1.

func needs_repair(w,site):
	if health(site)<maximum(site) or w.frontier.damaged(site): return true
	for pt in w.crossings.pieces:
		var old=w.crossings.pieces[pt]
		if pt.distance_to(site)<=w.forts[site].r+11. and old[1]<(100 if old[0] else 50): return true
	return false

func order(w,upgrade):
	var site=w.camp
	var c=w.construction
	var msg=""
	if site==w.HOME: msg="ยึดฐานก่อนจัดการกำแพง"
	elif not w.ops.at_base(w) or w.driving: msg="ลงจากรถแล้วเข้าเขตฐานก่อน"
	elif not c.job.is_empty(): msg="รอให้งานก่อสร้างปัจจุบันเสร็จก่อน"
	elif w.homestead.alarm: msg="กำจัดภัยในฐานก่อน"
	elif upgrade and (health(site)<=0. or weakest(w,site)==0): msg="ซ่อมส่วนที่พังก่อนพัฒนากำแพง"
	elif not upgrade and not needs_repair(w,site): msg="กำแพงและประตูสมบูรณ์แล้ว"
	elif c.budget(w,site)<(cost(site) if upgrade else 1): msg="อะไหล่ไม่พอ • ใช้ของในคลังได้ที่โต๊ะฐาน"
	else:
		w.activities.stop(w)
		c.start(w,11 if upgrade else 10,site,w.gate(site),cost(site) if upgrade else 1,180 if upgrade else 120)
		w.crossings.shown=false
		w.ops.shown=false
		w.team_open=false
		msg="ไปที่ประตูฐานแล้วกดเข้าร่วมก่อสร้าง"
	c.report(w,msg)
	return msg

func panel(w,p):
	var site=w.camp
	w.label_at(p+Vector2(-41,-272),"กำแพง ระดับ %d  •  จุดอ่อนสุด %d/%d  •  ประตู %d/%d"%[tier(site)+1,weakest(w,site),int(wall_max(site)),ceili(health(site)),int(maximum(site))],17,Color("f2d291"))
	w.chip(w.fort_rect(12),"ซ่อมกำแพง • 1 ชิ้น" if needs_repair(w,site) else "กำแพงสมบูรณ์")
	w.chip(w.fort_rect(13),"พัฒนากำแพง • %d ชิ้น"%cost(site))

func mark(w,rect,origin,scale_px):
	if w.camp==w.HOME or (countdown<0 and horde.is_empty() and not w.homestead.alarm): return
	var red = Color("ff784f")
	for dir in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]:
		var count=w.homestead.sectors[w.homestead.sector(dir)]
		if count==0 and countdown<0: continue
		var end=origin+(w.camp+dir*w.forts[w.camp].r)*scale_px
		var start=end+dir*26.
		if rect.grow(-10).has_point(start) and rect.grow(-10).has_point(end):
			w.hud.draw_line(start,end,red,3.,true)
			w.hud.draw_colored_polygon(PackedVector2Array([end,end+dir*10+dir.orthogonal()*6,end+dir*10-dir.orthogonal()*6]),red)
	for e in w.homestead.threats+w.homestead.intruders:
		if e.hp<=0: continue
		var q = origin+e.p*scale_px
		if rect.grow(-7).has_point(q): w.hud.draw_arc(q,6,0,TAU,16,red,1.5,true)

func draw(w):
	if w.camp==w.HOME or w.map_open or w.managing: return
	var door = w.openings.entries.get(w.gate(w.camp))
	if door==null: return
	var alert = countdown>=0 or not horde.is_empty() or w.homestead.alarm
	if not alert and w.player.distance_to(door.at)>3.2: return
	var h = health(w.camp)
	var ratio = h/maximum(w.camp)
	var p = Vector2(w.hud.size.x*.5,w.hud.size.y-196 if w.traverse.stairs(w)!=null else 277)
	var col = Color("ff896e") if ratio<.35 else Color("a8e2c0")
	w.hud.draw_rect(Rect2(p-Vector2(204,0),Vector2(408,76 if alert else 46)),Color("101c21ed"))
	if alert:
		var summary=w.homestead.report()
		var msg = "บุกหลายทิศ • "+(w.construction.duration_text(countdown*w.GAME_MINUTES_PER_SECOND) if countdown>=0 else "เหลือ %d ตัว"%horde.size())
		if summary!="": msg=summary
		w.hud.draw_string(w.ui_font,p+Vector2(-200,25),msg,HORIZONTAL_ALIGNMENT_CENTER,400,16 if msg.length()>32 else 20,Color("ffbd80"))
		p.y += 30
	var status = "พัง • ซ่อมที่โต๊ะจัดการฐาน" if h<=0 else "เปิดอยู่" if door.open else "ปิดอยู่"
	w.hud.draw_string(w.ui_font,p+Vector2(-200,24),"ประตู %s    %d / %d"%[status,ceili(h),int(maximum(w.camp))],HORIZONTAL_ALIGNMENT_CENTER,400,18,col)
	w.hud.draw_rect(Rect2(p+Vector2(-188,33),Vector2(376,5)),Color("4a4941"))
	w.hud.draw_rect(Rect2(p+Vector2(-188,33),Vector2(376*ratio,5)),col)

func stairs(w,axis):
	var flight = w.city.stairs(w.player)
	if flight==null:
		landing = null
		return
	if landing==flight.room and flight.dir>0:
		if w.player.distance_to(flight.at)>1.65: landing = null
		return
	if axis.length()<.15 or w.player.distance_to(flight.at)>1.44: return
	if axis.normalized().dot(w.player.direction_to(flight.at))<.38: return
	w.city.climb(w,flight)
	if w.city.room(w.player)==flight.to or flight.to in w.forts: landing = flight.to
