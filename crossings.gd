extends RefCounted

const ISLES=[Vector2(-158,-321),Vector2(158,-321)]
const NAMES=["เกาะคลังเวชภัณฑ์","เกาะอู่ขนส่ง"]
var rooms=[]
var claimed=[]
var pieces={}
var nodes={}
var shown=false
var cursor=Vector2.ZERO
var msg=""

func build(w):
	for i in 2:
		var c=ISLES[i]
		for x in range(-37,38):
			for y in range(-37,38):
				if x*x+y*y<=36*36: w.grid.set_point_solid(Vector2i(c+Vector2(x,y)),false)
		var edge=-235 if i==0 else -204
		var start=Vector2(c.x,edge+8)
		w.make_road([start,c+Vector2.DOWN*4],false)
		for y in range(-288,edge+9):
			for x in range(-3,4): w.grid.set_point_solid(Vector2i(c.x+x,y),false)
			for side in [-1,1]:
				var q=Vector2(c.x+side*3.74,y)
				w.grid.set_point_solid(Vector2i(q.round()))
				w.prop(w.pos(q,.66),Vector3(.17,.22,1.01),"8a9899")
				w.prop(w.pos(q-Vector2(.38*side,0),.04),Vector3(.64,.07,1.01),"817868")
				if y%4==0:
					w.prop(w.pos(q,.53),Vector3(.25,1.08,.26),"46575a")
					w.prop(w.pos(q,1.12),Vector3(.29,.16,.31),"ffb951")
		w.make_road([c+Vector2(-27,0),c+Vector2(27,0)],false)
		for j in 4:
			var p=c+Vector2(-15 if j%2==0 else 15,-12 if j<2 else 13)
			var k=[[5,4,6,0],[14,13,10,3]][i][j]
			rooms.append(p)
			w.city.build(w,p,k,0,true,1)
		# Signal beacons at the crossroads.
		var beacon=c+Vector2(4,-4)
		w.grid.set_point_solid(Vector2i(beacon))
		for j in 6: w.prop(w.pos(beacon,.5+j),Vector3(.55,1.,.55),"db703b" if j%2 else "e7dfb6")
		w.prop(w.pos(beacon,6.35),Vector3(1.1,.65,1.1),"f8c451")
		for j in 12:
			var p=c+Vector2.from_angle(j*TAU/12.+.12)*30.
			w.prop(w.pos(p,.28),Vector3(2.,.8,1.6),"817c69",Vector3(.17,j,.1),true)
		var found=false
		for pt in w.caches:
			if w.caches[pt].room==rooms[i*4]:
				w.caches[pt].items={"Cure":2,"Medkit":3} if i==0 else {"Parts":10,"Rifle rounds":24}
				found=true
				break
		if not found: push_warning("No island supply cache")
	w.flush_scenery()

func save():
	return [claimed,pieces]

func valid(d):
	if not d is Array or d.size()!=2 or not d[0] is Array or not d[1] is Dictionary or d[1].size()>64 or d[0].size()>2: return false
	for id in d[0]:
		if not id is int or id not in [0,1] or d[0].count(id)>1: return false
	for p in d[1]:
		var v=d[1][p]
		if not p is Vector2 or not p.is_finite() or p!=p.round() or p.length()>260.: return false
		if not v is Array or v.size()!=3 or not v[0] is int or v[0] not in [0,1] or not v[1] is int or v[1]<1 or v[1]>100 or not v[2] is bool: return false
	return true

func restore(w,d):
	if d.is_empty() or not valid(d): return
	claimed=d[0].duplicate()
	for p in d[1]:
		if not w.SITES.any(func(site):return site.distance_to(p)<26.): continue
		if not w.clear_at(p) or w.openings.entries.has(p): continue
		pieces[p]=d[1][p].duplicate()
		sync(w,p)

func sync(w,p):
	if nodes.has(p):
		nodes[p].queue_free()
		nodes.erase(p)
	var solid=pieces.has(p)
	w.grid.set_point_solid(Vector2i(p),solid)
	if w.nav.region.has_point(Vector2i(p)): w.nav.set_point_solid(Vector2i(p),solid)
	w.blocked_paths.clear()
	if not solid: return
	var row=pieces[p]
	var node=Node3D.new()
	w.add_child(node)
	nodes[p]=node
	node.position=w.pos(p)
	node.rotation.y=PI/2 if row[2] else 0.
	for side in [-1,1]:
		w.block(node,Vector3(.4*side,.77,0),Vector3(.14,1.54,.21),"424f53")
		w.block(node,Vector3(.4*side,1.54,0),Vector3(.15,.10,.22),"db953b")
	for j in (5 if row[1]>30 else 3):
		w.block(node,Vector3(0,.17+.275*j,0),Vector3(.99,.255,.15),"738180" if row[0] else "956443")
	w.block(node,Vector3(0,.64,.12),Vector3(.11,1.15,.07),"3c4648").rotation.z=.69

func attack(w,e,dt):
	if not pieces or e.p.distance_squared_to(w.camp)>800. and not w.SITES.any(func(s):return e.p.distance_squared_to(s)<800.): return false
	var p=e.p.round()
	for off in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var at=p+off
		if not pieces.has(at) or e.p.distance_to(at)>1.38: continue
		e.body.rotation.y=atan2(e.p.x-at.x,e.p.y-at.y)
		w.infected.advance(w,e,dt,0.,true)
		e.smack=e.get("smack",.45)-dt
		if e.smack<=0:
			e.smack=1.05
			var row=pieces[at]
			var before=row[1]
			row[1]-=20 if e.get("variant",0)==5 else 10
			w.mixer.play(w,"pound",at,-5.,14.,.92,2)
			if row[1]<=0:
				pieces.erase(at)
				sync(w,at)
				w.bonds.news(w,"แนวกั้นถูกทำลาย • ระวังช่องโหว่")
			elif before>30 and row[1]<=30: sync(w,at)
		return true
	return false

func rect(w,i):
	var mid=w.hud.size*.5
	if i==-1: return Rect2(mid+Vector2(104,-309),Vector2(270,56))
	if i==-2: return Rect2(mid+Vector2(395,-310),Vector2(156,56))
	return Rect2(mid+Vector2(26,-183+i*90),Vector2(464,73))

func origin(w):
	return w.hud.size*.5+Vector2(-459,-234)

func build_at(w,p,i):
	if w.camp==w.HOME or p.distance_to(w.camp)>w.forts[w.camp].r+10. or p.distance_to(w.player)>10.: return "เลือกจุดใกล้ตัวภายในเขตฐาน"
	if w.driving or w.city.upstairs(w.player): return "ลงรถและอยู่ชั้นล่างก่อน"
	if i>=2:
		if not pieces.has(p): return "เลือกแนวกั้นที่สร้างไว้"
		var row=pieces[p]
		if i==3:
			if row[0]: w.parts+=1
			pieces.erase(p)
		else:
			if row[1]==100 or w.parts<1: return "สภาพเต็มหรืออะไหล่ไม่พอ"
			row[1]=100
			row[0]=1
			w.parts-=1
		sync(w,p)
		return "รื้อแล้ว" if i==3 else "เสริมเหล็กแล้ว"
	if pieces.size()>=64 or w.parts<i+1: return "ครบ 64 ช่องหรืออะไหล่ไม่พอ"
	if p.distance_to(w.camp)<w.forts[w.camp].r-1 or p.distance_to(w.gate(w.camp))<1.6: return "เว้นพื้นที่อาคารและประตู"
	for panel in w.frontier.panels:
		if p.y==panel.y and absf(p.x-panel.x)<=1.: return "เว้นตำแหน่งกำแพงหลักไว้ซ่อม"
	if not w.floor_clear(p) or w.openings.entries.has(p) or w.room_at(p)!=null or w.inside_car(p,.94): return "มีสิ่งกีดขวาง"
	for a in w.guards+w.enemies+w.townsfolk.people:
		if a.hp>0 and a.p.distance_to(p)<1.15: return "มีคนหรือซอมบี้อยู่ใกล้"
	if w.player.distance_to(p)<1.15: return "ถอยออกจากจุดก่อสร้าง"
	w.parts-=1+i
	var offset=(p-w.camp).abs()
	pieces[p]=[i,100 if i else 50,offset.x>offset.y]
	sync(w,p)
	return "สร้างแนวกั้นแล้ว"

func input(w,e,tap):
	if not shown and (not w.ops.shown or w.ops.choosing or w.ops.yard): return false
	if tap and rect(w,-2 if shown else -1).has_point(e.position):
		shown=not shown
		msg=""
		w.hud.queue_redraw()
		return true
	if not shown: return false
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		shown=false
		w.hud.queue_redraw()
	if tap:
		for i in 2:
			if rect(w,i).has_point(e.position):
				msg=w.defense.order(w,i==1)
				w.hud.queue_redraw()
	return true

func draw(w):
	var mid=w.hud.size*.5
	var gold=Color("ffce83")
	var mint=Color("90ebcb")
	w.chip(rect(w,-2),"กลับ")
	w.label_at(mid+Vector2(-495,-266),"กำแพงและประตู",32,gold)
	if w.camp==w.HOME:
		w.label_at(mid+Vector2(-495,-145),"ยังไม่มีฐาน • ยึดฐานก่อนจึงจะซ่อมหรือพัฒนากำแพงได้",23,mint)
		return
	var site=w.camp
	var d=w.defense
	w.label_at(mid+Vector2(-495,-180),w.shelters[site]+"   /   ระดับ %d"%(1+d.tier(site)),25,Color.WHITE)
	for i in 2:
		var pos=mid+Vector2(-494,-108+102*i)
		var hp=d.health(site) if i else d.weakest(w,site)
		var limit=d.maximum(site) if i else d.wall_max(site)
		w.label_at(pos,("ประตู" if i else "กำแพงส่วนที่เสียหายที่สุด")+"    %d / %d"%[ceili(hp),int(limit)],20,Color.WHITE)
		w.hud.draw_rect(Rect2(pos+Vector2(0,20),Vector2(431,12)),Color("284848"))
		w.hud.draw_rect(Rect2(pos+Vector2(0,20),Vector2(431*hp/limit,12)),mint if hp>limit*.3 else Color("ff8a66"))
	w.label_at(mid+Vector2(-495,113),"อะไหล่ที่ใช้ได้  %d ชิ้น"%w.construction.budget(w,site),22,gold)
	w.chip(rect(w,0),"ซ่อมกำแพง  •  1 ชิ้น")
	w.chip(rect(w,1),"พัฒนากำแพง  •  %d ชิ้น"%d.cost(site))
	w.label_at(mid+Vector2(26,47),"ซ่อมทั้งแนวและประตูให้เต็มในครั้งเดียว",19,mint)
	w.label_at(mid+Vector2(26,89),"พัฒนาเพิ่มความทนทานทั้งสองส่วน +70",19,mint)
	w.journey.chat.fit(w,mid+Vector2(-495,221),msg if msg!="" else "เมื่อสั่งงานแล้ว ไปที่ประตูฐานเพื่อร่วมสร้าง หรือส่งคนงานมาช่วย",990,21,gold)

func map(w,origin_pt,scale_px):
	for i in 2:
		var pt=origin_pt+ISLES[i]*scale_px
		w.hud.draw_circle(pt,37.*scale_px,Color("354d46"))
		w.hud.draw_arc(pt,37.*scale_px,0,TAU,48,Color("bbab78"),2.)
		if w.frontier.known(w,ISLES[i]):
			w.hud.draw_circle(pt,5.,Color("79eabb" if i in claimed else "ffb855"))
			w.label_at(pt+Vector2(-52,29),NAMES[i],14,Color.WHITE)

func tick(w):
	for i in 2:
		if w.player.distance_squared_to(ISLES[i])>9.: continue
		if w.driving or i in claimed or w.hp<=0: return
		if w.enemies.any(func(e):return e.p.distance_to(ISLES[i])<15.): return
		claimed.append(i)
		w.tenure.earn(100)
		w.notice=NAMES[i]+" • เปิดจุดส่งเสบียงแล้ว"
		w.notice_time=5.
		if w.auto_save: w.checkpoint()
