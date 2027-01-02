extends RefCounted

# Long-term state is indexed by island coordinates so older map layouts work.
var influence = 0
var checked = {}
var cleansed = []
var nests = {}
var points = {}
var focus = null
var panel = null
var remote = false
var confirm = false
var reward_time = 0.
var reward = 0
const GOLD = Color("ffd183")
const MINT = Color("89e4cc")
const WARN = Color("ff997b")
const FAINT = Color("acbfc3")
const INK = Color("102128")
const SECTORS = ["อาคารกลาง","ลานตะวันตก","ลานตะวันออก","แนวรั้วด้านหลัง","ลานหน้า"]
const COST = {3:500,4:1000,6:1500,7:2000}
const PEOPLE = {3:4,4:5,6:6,7:7}

func save():
	return [influence,checked.duplicate(),cleansed.duplicate(),focus]

func setup(w,data):
	if not data.is_empty():
		influence = data[0]
		checked = data[1].duplicate()
		cleansed = data[2].duplicate()
		focus = null
	elif w.camp!=w.HOME:
		influence = 100*w.members().size()+250*w.defense.wins
	for site in w.SITES:
		var f = w.forts[site]
		if not f.fixed and not (w.construction.job.get("kind")==7 and w.construction.job.site==site):
			w.repair(site,true)
		if site==w.camp:
			checked[site]=full(w,site)
			if site not in cleansed: cleansed.append(site)
		if f.slots>3 and site not in cleansed:
			build_nest(w,site)

func full(w,site):
	return (1<<mini(5,w.forts[site].slots))-1

func required(w,site):
	if site==w.camp: return [1,0]
	var slots = w.forts[site].slots
	if w.camp==w.HOME and slots==3: return [1,0]
	return [7,2000] if w.forts[site].r>10 else [PEOPLE[slots],COST[slots]]

func population(w):
	return 1+w.members().size()

func earn(amount):
	influence += amount
	reward = (reward if reward_time>0 else 0)+amount
	reward_time = 2.6

func build_nest(w,site,indoor=null):
	var root = Node3D.new()
	w.add_child(root)
	var at = w.gate(site)+Vector2(2,1) if indoor==null else indoor
	for offset in [Vector2(3,1),Vector2(-3,1),Vector2(3,2),Vector2(-3,2),Vector2(0,3)]:
		if indoor!=null: break
		var q = w.gate(site)+offset
		if w.floor_clear(q) and w.floor_clear(q+Vector2.DOWN):
			at = q
			break
	root.position = w.pos(at,.055)
	nests[site] = {"root":root,"at":at,"hp":12}
	for j in 13:
		var v = Vector2.from_angle(j*2.4)*sqrt(j)*.23
		var a = w.oval(root,Vector3(v.x,.11,v.y),Vector3(.46,.55-.029*j,.42),"762d2b" if j%2 else "4d2029")
		a.rotation.y=j*.8
		w.oval(a,Vector3(.06,.36,.04),Vector3(.21,.22,.26),"fb9b44")
	var light = OmniLight3D.new()
	root.add_child(light)
	light.position.y=.59
	light.omni_range=2.45
	light.light_color=Color("ff4926")
	light.light_energy=1.6

func near_nest(w):
	if w.driving: return null
	for site in nests:
		var at=nests[site].at
		if w.player.distance_squared_to(at)<3.24 and w.clear_line(w.player,at): return site
	return null

func target(w,dir,distance,width):
	var best=null
	for site in nests:
		var v=nests[site].at-w.player
		if v.length()>distance or (not dir.is_zero_approx() and (dir.dot(v)<0. or absf(dir.cross(v))>width)): continue
		if not w.clear_line(w.player,nests[site].at): continue
		distance=v.length()
		best=site
	return best

func smash(w):
	var site=near_nest(w)
	if site!=null and w.cooldown<=0. and w.swing_time<=0.:
		w.begin_swing(w.player.direction_to(nests[site].at),w.selected if w.selected in w.CLOSE else "Fists")

func hit(w,site,damage):
	if not nests.has(site): return
	var n=nests[site]
	n.hp-=damage
	w.mixer.play(w,"pound",n.at,-4.,17.,.8,3)
	w.senses.noise(w,n.at,12.)
	if n.hp<=0:
		purge(w,site)
		return
	n.root.scale.y=.52+.04*n.hp
	w.notice="รังเชื้อ • %d / 12"%n.hp
	w.notice_time=1.4

func purge(w,site):
	if not nests.has(site): return
	var at=nests[site].at
	nests[site].root.queue_free()
	nests.erase(site)
	if site in w.forts: cleansed.append(site)
	else: w.outskirts.clean(w,site)
	earn(150)
	w.mixer.play(w,"slam",at,-4.,19.,.69)
	w.senses.noise(w,at,18.)
	w.notice="ทำลายรังแล้ว • อิทธิพล +150"
	w.notice_time=2.7
	if w.auto_save: w.checkpoint()

func sectors(w,site):
	if points.has(site): return points[site]
	var f=w.forts[site]
	var result=[site]
	var dist=f.r-2.
	for offset in [Vector2(-dist,0),Vector2(dist,0),Vector2(0,-dist),Vector2(0,dist-1.)]:
		if result.size()>=mini(5,f.slots): break
		var best=null
		var score=INF
		for x in range(-4,5):
			for y in range(-4,5):
				var p=site+offset+Vector2(x,y)
				var cost=p.distance_squared_to(site+offset)
				if cost>=score or not w.floor_clear(p) or not w.homestead.inside(w,site,p): continue
				if result.any(func(other):return p.distance_squared_to(other)<6.25): continue
				if w.nav.get_point_path(Vector2i(site),Vector2i(p)).is_empty(): continue
				best=p
				score=cost
		result.append(best if best!=null else site+offset)
	points[site]=result
	return result

func left(w,site):
	var n=0
	for i in mini(5,w.forts[site].slots):
		if (checked.get(site,0)&(1<<i))==0: n+=1
	return n

func tick(w,dt,_moving):
	reward_time=maxf(0.,reward_time-dt)
	if w.driving: return
	for site in w.SITES:
		if site==w.camp or not w.forts[site].fixed or not w.homestead.inside(w,site,w.player): continue
		var list=sectors(w,site)
		for i in list.size():
			if checked.get(site,0)&(1<<i): continue
			if w.player.distance_squared_to(list[i])>2.56 or not w.clear_line(w.player,list[i]): continue
			checked[site]=checked.get(site,0)|(1<<i)
			w.notice="ตรวจแล้ว • "+SECTORS[i]
			w.notice_time=1.6
			if left(w,site)==0: earn(75)
		break

func blockers(w,site):
	var n=0
	for e in w.enemies:
		if e.hp>0 and (w.homestead.inside(w,site,e.p) or e.p.distance_squared_to(w.gate(site))<10.): n+=1
	return n

func reason(w,site):
	if w.guards.any(func(g):return g.life.has("trip")): return "รอทีมกลับจากหาเสบียงก่อนย้ายฐาน"
	if site==w.camp: return "ฐานปัจจุบัน"
	if site in nests: return "ทำลายรังเชื้อข้างทางเข้าก่อน"
	if site not in w.homestead.surveyed or left(w,site)>0: return "เดินตรวจพื้นที่ให้ครบทุกจุด"
	if blockers(w,site)>0: return "กำจัดซอมบี้ในรั้วและหน้าประตู"
	var req=required(w,site)
	if population(w)<req[0]: return "ชวนคนเพิ่มอีก %d คน"%(req[0]-population(w))
	if influence<req[1]: return "ขาดอิทธิพลอีก %d"%(req[1]-influence)
	if not w.construction.job.is_empty(): return "รอให้งานก่อสร้างเสร็จก่อน"
	if w.defense.countdown>=0 or not w.defense.horde.is_empty(): return "ป้องกันฐานเดิมก่อนย้าย"
	if not w.homestead.at_table(w,site) or not w.forts[site].fixed: return "ไปที่โต๊ะแผนที่ในอาคารกลาง"
	return ""

func next_point(w,site):
	if site in nests: return nests[site].at
	if not w.homestead.inside(w,site,w.player): return w.gate(site)
	var list=sectors(w,site)
	for i in list.size():
		if (checked.get(site,0)&(1<<i))==0: return list[i]
	return site

func refund(w,site):
	if site==w.HOME: return 0
	var f=w.forts[site]
	var n=0
	for id in w.daily.home_addons.get(site,[]): n+=w.daily.COST[id]
	for k in f.levels:
		for level in f.levels[k]: n+=2+level-int(k==f.bonus)
	return n

func dismantle(w,site):
	w.command.refund(w)
	var f=w.forts[site]
	w.supply.store(w,"Parts",refund(w,site))
	w.daily.home_addons.erase(site)
	for model in f.models.values():
		if is_instance_valid(model): model.queue_free()
	f.models.clear()
	f.levels.clear()
	for cell in f.get("built_cells",[]):
		w.grid.set_point_solid(cell,false)
		if not w.terrain.blocked.has(cell) and not w.homes.blocked.has(cell): w.nav.set_point_solid(cell,false)
	f.built_cells=[]
	w.blocked_paths.clear()
	points.erase(site)

func parking(w,site):
	return [w.gate(site)+Vector2(-4,4),w.gate(site)+Vector2(4,4)]

func paint_parking(w,site):
	for at in parking(w,site):
		w.prop(w.pos(at,.055),Vector3(2.94,.046,4.95),"4a4840")
		for side in [-1.,1.]:
			w.prop(w.pos(at+Vector2(side*1.36,0),.084),Vector3(.08,.015,4.82),"dbc484")
		w.prop(w.pos(at+Vector2(0,-2.38),.084),Vector3(2.76,.015,.08),"dbc484")
		for j in 4:
			w.prop(w.pos(at+Vector2(-1.05+.7*j,2.32),.084),Vector3(.42,.015,.08),"dbc484")
		for stroke in [[-.29,0.,.12,1.16],[.02,-.52,.64,.12],[.29,-.25,.12,.55],[.02,.02,.64,.12]]:
			w.prop(w.pos(at+Vector2(stroke[0],stroke[1]),.085),Vector3(stroke[2],.014,stroke[3]),"d7ceb1")

func relocate_cars(w,old,site):
	if old==w.HOME: return
	var spaces=parking(w,site)
	for i in range(-1,w.fleet.parked.size()):
		var c=w.fleet.parked[i] if i>=0 else {"p":w.car_pos,"yaw":w.truck.rotation.y,"node":w.truck}
		if c.has("owner") or not parking(w,old).any(func(slot):return c.p.distance_to(slot)<2.15): continue
		for dest in spaces:
			if i>=0 and dest.distance_to(w.car_pos)<4.1: continue
			if not w.truck_clear(dest,0.,true,true,i): continue
			c.p=dest
			c.yaw=0.
			c.node.position=w.pos(dest)
			c.node.rotation.y=0.
			if i<0: w.car_pos=dest
			spaces.erase(dest)
			break
	w.last_pose=Vector3.INF
	w.parked_stamp=-1
	w.refresh_vehicle()

func commit(w):
	if panel==null or remote or not confirm: return
	var site=panel
	if reason(w,site)!="":
		confirm=false
		return
	var old=w.camp
	var cost=required(w,site)[1]
	var credit=refund(w,old)
	w.city.target=null
	close(w)
	influence-=cost
	focus=null
	for g in w.members(): w.end_shift(g)
	if old!=w.HOME: dismantle(w,old)
	relocate_cars(w,old,site)
	w.establish(site)
	for g in w.members():
		if g.order=="retired" or g.in_car: continue
		var q=w.free_place(site+Vector2(0,3),g.body)
		if q!=null:
			g.p=q
			g.body.position=w.pos(q)
		g.order="base"
		g.watch=site
		g.goal=site
		g.next=g.p
		g.visited.clear()
		g.repath=0.
		g.task="เข้าประจำฐาน"
		if g.body==w.medic: w.stationed=true
	w.notice="ย้ายเข้าฐาน "+w.shelters[site]+" • คืนอะไหล่ %d ชิ้น"%credit if old!=w.HOME else "ตั้งฐานแรกที่ "+w.shelters[site]
	w.notice_time=4.
	w.mixer.play(w,"grab",w.player,-7.,5.,.95)
	if w.auto_save: w.checkpoint()

func open(w,site,preview):
	panel=site
	remote=preview
	confirm=false
	w.fingers.clear()
	w.pinch.clear()
	w.shooting=false
	w.hud.queue_redraw()

func close(w):
	panel=null
	confirm=false
	remote=false
	w.fingers.clear()
	w.hud.queue_redraw()

func map_button(w):
	return Rect2(w.hud.size*.5+Vector2(-614,-12),Vector2(264,56))

func row(w,i):
	return Rect2(w.hud.size*.5+Vector2(-546,-193+i*40),Vector2(345,38))

func button(w,i):
	return Rect2(w.hud.size*.5+Vector2(-175+248*i,203),Vector2(225 if i==0 else 467,65))

func handle(w,e):
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if panel==null:
		if not w.map_open or w.journal.shown: return false
		if key==KEY_B or tap and map_button(w).has_point(e.position):
			var found=w.SITES.filter(func(p):return p==w.camp or p in w.outskirts.discovered)
			if found.is_empty():
				w.notice="เดินสำรวจเพื่อค้นหาฐานก่อน"
				w.notice_time=3.
				return true
			open(w,found[0],true)
			return true
		if tap:
			for site in w.SITES:
				if e.position.distance_to(w.hud.size*.5+site*w.frontier.SCALE)<22.:
					if site==w.camp or site in w.outskirts.discovered: open(w,site,true)
					return true
		return false
	if key in [KEY_ESCAPE,KEY_M] or tap and button(w,0).has_point(e.position):
		if confirm: confirm=false
		else: close(w)
	elif key in [KEY_ENTER,KEY_KP_ENTER] or tap and button(w,1).has_point(e.position):
		if remote:
			focus=null
			w.city.target=null
			close(w)
			w.toggle_map()
		elif confirm: commit(w)
		elif reason(w,panel)=="": confirm=true
	elif remote:
		for i in w.SITES.size():
			if (key==KEY_1+i or tap and row(w,i).has_point(e.position)) and (w.SITES[i]==w.camp or w.SITES[i] in w.outskirts.discovered): panel=w.SITES[i]
	w.hud.queue_redraw()
	return true

func draw(w):
	var c=w.hud.size*.5
	var site=panel
	var f=w.forts[site]
	var req=required(w,site)
	var can=reason(w,site)
	var n=blockers(w,site)
	var known=site in w.homestead.surveyed
	var a=c+Vector2(-170,-220)
	w.hud.draw_rect(Rect2(Vector2.ZERO,w.hud.size),Color("040b0fe8"))
	w.hud.draw_rect(Rect2(c-Vector2(577,311),Vector2(1154,622)),INK)
	w.hud.draw_rect(Rect2(c-Vector2(577,311),Vector2(1154,5)),GOLD)
	w.label_at(c+Vector2(-544,-250),"เลือกที่มั่น" if remote else "โต๊ะแผนที่",30,GOLD)
	w.label_at(c+Vector2(-544,-211),"ชุมชน %d คน   •   อิทธิพล %d"%[population(w),influence],20,MINT)
	for i in w.SITES.size():
		var p=w.SITES[i]
		var r=row(w,i)
		var active=site==p
		w.hud.draw_rect(r,Color("284546" if active else "142c31"))
		if active: w.hud.draw_rect(Rect2(r.position,Vector2(5,38)),GOLD)
		var q=r.position+Vector2(12,16)
		if p!=w.camp and p not in w.outskirts.discovered:
			w.label_at(q,"ยังไม่พบ • เดินสำรวจ",19,FAINT)
			continue
		var cost=required(w,p)
		w.label_at(q,"%d    %s  •  %s"%[i+1,w.shelters[p],w.forts[p].size],16,GOLD if active else Color.WHITE)
		var summary="ฐานของเรา" if p==w.camp else "ฐานแรก  •  ฟรี" if cost[1]==0 else "%d คน   •   %d อิทธิพล"%cost
		w.label_at(q+Vector2(31,17),summary,14,MINT if p==w.camp else FAINT)
	w.label_at(a+Vector2(0,-30),w.shelters[site]+"   /   "+f.title,29,Color.WHITE)
	var cap=w.daily.capacity(w,site)
	w.journey.chat.fit(w,a+Vector2(0,5),"ห้อง %d • ลาน %d • รวม %d   |   โบนัส "%[cap[0],cap[1],cap[0]+cap[1]]+w.daily.bonus(w,site),680,19,FAINT)
	if confirm:
		w.label_at(a+Vector2(0,71),"ยืนยันย้ายชุมชน" if w.camp!=w.HOME else "ยืนยันตั้งฐานแรก",28,GOLD)
		w.label_at(a+Vector2(0,122),"จ่าย %d อิทธิพล   •   เหลือ %d"%[req[1],influence-req[1]],23,MINT)
		w.label_at(a+Vector2(0,178),"สมาชิกทั้งหมดจะกลับฐานใหม่พร้อมของในคลัง",21,Color.WHITE)
		if w.camp!=w.HOME:
			w.label_at(a+Vector2(0,225),"สละฐานเดิมและรื้ออาคาร คืนอะไหล่ %d ชิ้นเข้าคลัง"%refund(w,w.camp),21,Color.WHITE)
			w.label_at(a+Vector2(0,269),"ป้อมและแนวป้องกันอยู่ที่เดิม ย้ายเฉพาะรถในช่องจอดที่มีที่ว่าง",18,FAINT)
		w.label_at(a+Vector2(0,355),"กดยืนยันอีกครั้งเพื่อย้ายเข้า",20,GOLD)
	else:
		var zone="รังเชื้อยังอยู่" if site in nests else "ปลอดเขตเชื้อ"
		var labels=[zone,"ตรวจพื้นที่ %d / %d"%[mini(5,f.slots)-left(w,site),mini(5,f.slots)],"ซอมบี้เหลือ %d ตัว"%n if known else "ยังไม่ได้สำรวจซอมบี้","สมาชิก %d / %d คน"%[population(w),req[0]],"อิทธิพล %d / %d"%[influence,req[1]]]
		var ready=[site not in nests,left(w,site)==0,known and n==0,population(w)>=req[0],influence>=req[1]]
		for i in 5:
			var at=a+Vector2(0,60+i*44)
			w.hud.draw_circle(at+Vector2(7,-7),6,MINT if ready[i] else WARN)
			w.label_at(at+Vector2(24,0),labels[i],20,MINT if ready[i] else WARN)
		var mid=a+Vector2(538,150)
		var scale_px=102./maxf(11.,f.r+2.)
		var poly=PackedVector2Array()
		for point in f.outline: poly.append(mid+point*scale_px)
		w.hud.draw_colored_polygon(poly,Color("284238"))
		w.hud.draw_polyline(poly,FAINT,2.,true)
		var list=sectors(w,site)
		for i in list.size():
			var pt=mid+(list[i]-site)*scale_px
			w.hud.draw_circle(pt,11.,Color("12302c"))
			w.label_at(pt+Vector2(-5,6),str(i+1),16,MINT if checked.get(site,0)&(1<<i) else GOLD)
		w.label_at(a+Vector2(0,310),can if can!="" else "พร้อมตั้งฐาน",22,GOLD)
		w.label_at(a+Vector2(0,352),"หาอิทธิพลจากการสำรวจ ชวนคน ช่วยค่าย และป้องกันฐาน",18,FAINT)
		w.label_at(a+Vector2(0,381),"เลือกฐานจากรายการด้านซ้ายเพื่อดูเงื่อนไข" if remote else "เปิดแผนที่แล้วกด B เพื่อเปรียบเทียบที่มั่น",17,FAINT)
	w.chip(button(w,0),"กลับ [Esc]")
	var title="ปิดแผนที่" if remote else "ยืนยันย้ายเข้า" if confirm else "ตรวจสอบก่อนย้าย" if can=="" else "ยังยึดไม่ได้"
	w.chip(button(w,1),title+("  [Enter]" if remote or can=="" else ""))

func markers(w,site):
	if site in nests:
		var at=w.camera.unproject_position(w.pos(nests[site].at,1.15))
		w.label_at(at-Vector2(45,6),"รังเชื้อ",18,WARN)
	if site==w.camp or not w.forts[site].fixed: return
	if left(w,site)==0 and blockers(w,site)==0 and site not in nests:
		var pt=w.camera.unproject_position(w.pos(site+Vector2.UP,1.9))
		w.hud.draw_circle(pt,16.,INK)
		w.hud.draw_polyline(PackedVector2Array([pt+Vector2(-9,-2),pt+Vector2(0,-10),pt+Vector2(9,-2),pt+Vector2(7,-2),pt+Vector2(7,7),pt+Vector2(-7,7),pt+Vector2(-7,-2),pt+Vector2(-9,-2)]),MINT,2.,true)
	var list=sectors(w,site)
	for i in list.size():
		if checked.get(site,0)&(1<<i): continue
		if w.camera.is_position_behind(w.pos(list[i],.47)): continue
		var at=w.camera.unproject_position(w.pos(list[i],.47))
		w.hud.draw_circle(at,14.,Color("101d25eb"))
		w.hud.draw_arc(at,14.,0.,TAU,24,GOLD,2.,true)
		w.label_at(at+Vector2(-5,6),str(i+1),16,GOLD)

func hud(w):
	if reward_time>0.:
		w.label_at(Vector2(29,391),"อิทธิพล +%d  •  %d"%[reward,influence],18,GOLD)
