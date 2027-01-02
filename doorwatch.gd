extends RefCounted

# Street doors and windows take impacts. Only doors accept braces.
const WOOD=4
const PLANK=4
var street={}
var closed={}
var shaking={}
var prep={}
var knock_wait=0.
var marks={}

func register(w,pt):
	var door=w.openings.entries[pt]
	street[pt]=door
	door.wood=WOOD
	door.plank=0
	door.shake=0.
	if not door.open: closed[pt]=door

func toggled(d):
	if not street.has(d.at): return
	if d.open: closed.erase(d.at)
	else: closed[d.at]=d

func save():
	var out={}
	for p in street:
		var d=street[p]
		if d.wood<WOOD or d.plank>0: out[p]=[d.wood,d.plank]
	return out

func restore(w,data):
	for p in data:
		if p not in street: continue
		var d=street[p]
		d.wood=data[p][0]
		d.plank=data[p][1] if not d.open else 0
		if d.wood==0 and not d.open:
			d.plank=0
			w.openings.flip(w,d,true)
		refresh(w,d)

func refresh(w,d):
	if d.window: d.node.visible=d.wood>0
	if marks.has(d.at):
		var old=marks[d.at]
		old.visible=false
		old.queue_free()
		marks.erase(d.at)
	if d.wood==WOOD and d.plank==0: return
	var panel=Node3D.new()
	d.node.get_parent().add_child(panel)
	marks[d.at]=panel
	if d.wood==0:
		for j in 6:
			var q=w.block(panel,Vector3((j%2*2-1)*(.52+.052*(j%3)),.077+j*.005,(j-2.5)*.16),Vector3(.12,.044,.39),"9f7548" if j%2 else "624132")
			q.rotation.y=j*2.13
		return
	if d.plank:
		for s in [-1,1]:
			var board=Node3D.new()
			panel.add_child(board)
			board.position=Vector3(0,1.21+.27*s,-.053)
			board.rotation.z=s*.174
			w.block(board,Vector3.ZERO,Vector3(1.96,.177,.075),"98693c" if s==1 else "b78c55")
			for i in [-1,1]:
				w.block(board,Vector3(.806*i,0,0),Vector3(.113,.185,.086),"3f4442")
				for y in [-.053,.053]: w.block(board,Vector3(.806*i,y,-.051),Vector3(.034,.03,.02),"b8b6a9")
		if d.plank<=2: panel.get_child(0).rotation.z-=.32
	for j in WOOD-d.wood:
		for s in [-1,1]:
			var cut=w.block(panel,Vector3(.19-j*.172,1.67-j*.14,.477+.048*s) if d.window else Vector3(.19-j*.172,1.23-j*.14,.142+.146*s),Vector3(.034,.41,.015),"392925")
			cut.rotation.z=.53-.165*j
			if d.window:
				w.block(cut,Vector3(.061,-.05,0),Vector3(.018,.18,.01),"b7e0dc").rotation.z=.85

func tell(w,msg):
	w.notice=msg
	w.notice_time=2.2
	w.hud.queue_redraw()

func action(w,d,secondary):
	if not street.has(d.at): return false
	if d.wood==0:
		if secondary: return false
		if w.parts<1: tell(w,"ต้องใช้อะไหล่ 1 ชิ้นเพื่อซ่อม")
		else:
			w.parts-=1
			d.wood=WOOD
			refresh(w,d)
			w.mixer.play(w,"bench",d.at,-7.,9.,.85)
			w.senses.noise(w,d.at,6.)
			tell(w,"ซ่อมหน้าต่างแล้ว" if d.window else "ซ่อมกลอนแล้ว • ปิดประตูได้")
			if w.auto_save: w.checkpoint()
		return true
	if d.window or d.open: return false
	if not secondary:
		if d.plank==0: return false
		tell(w,"ปลดไม้ค้ำก่อนเปิดประตู")
		return true
	if d.plank>0:
		if d.plank==PLANK: w.parts+=1
		tell(w,"เก็บไม้ค้ำคืน • อะไหล่ +1" if d.plank==PLANK else "ถอดไม้ค้ำที่เสียหายแล้ว")
		d.plank=0
		refresh(w,d)
		w.mixer.play(w,"grab",d.at,-8.,6.)
		if w.auto_save: w.checkpoint()
	elif w.player.y>=d.at.y:
		# Draw a listener towards the latch without revealing who knocked.
		if knock_wait<=0.:
			knock_wait=1.6
			w.mixer.play(w,"pound",d.at,-8.,11.,1.43,2)
			w.senses.noise(w,d.at,10.)
			tell(w,"เคาะแล้ว • ถอยออกจากหน้าประตู")
	elif w.parts<1:
		tell(w,"ต้องใช้อะไหล่ 1 ชิ้น")
	else:
		prep={"at":d.at,"start":w.player,"time":0.}
		w.shooting=false
		w.hud.queue_redraw()
	return true

func tick(w,dt):
	knock_wait=maxf(0.,knock_wait-dt)
	for pt in shaking.keys():
		var d=street[pt]
		d.shake=maxf(0.,d.shake-dt)
		var amplitude=.052*(d.shake/.27)
		d.node.get_parent().position.z=pt.y+sin(d.shake*69.)*amplitude
		if d.shake==0.: shaking.erase(pt)
	if prep.is_empty(): return
	var d=street[prep.at]
	if d.open or d.plank>0 or w.parts<1 or w.player.distance_to(prep.start)>.17 or w.searching!=null or w.shooting or w.aim_time>0. or w.openings.nearby(w)!=d:
		prep={}
		tell(w,"หยุดค้ำประตู • ยังไม่ใช้อะไหล่")
		return
	prep.time+=dt
	if prep.time<1.2: return
	prep={}
	w.parts-=1
	d.plank=PLANK
	refresh(w,d)
	w.mixer.play(w,"bench",d.at,-7.,10.,.88)
	w.senses.noise(w,d.at,5.)
	tell(w,"ค้ำประตูแล้ว • รับแรงทุบเพิ่ม 4 ครั้ง")
	if w.auto_save: w.checkpoint()

func label(w,d):
	if not street.has(d.at): return false
	var r=w.openings.button(w,0)
	if d.wood==0:
		w.chip(r,"ซ่อม 1 ชิ้น [V]")
		if d.window: w.chip(w.openings.button(w,1),"ปีนข้าม [U]")
		return true
	if d.window or d.open: return false
	var next=w.openings.button(w,1)
	w.chip(r,"มีไม้ค้ำ" if d.plank>0 else "เปิดประตู [V]")
	var busy=prep.get("at")==d.at
	if d.plank>0: w.chip(next,"ปลดไม้ค้ำ [U]")
	elif w.player.y<d.at.y:
		w.chip(next,"กำลังค้ำประตู" if busy else "ค้ำ 1 ชิ้น [U]")
		if busy: w.hud.draw_rect(Rect2(next.position+Vector2(0,50),Vector2(215*prep.time/1.2,5)),Color("ffcd76"))
	else: w.chip(next,"เคาะล่อ [U]" if knock_wait<=0. else "รอสักครู่")
	var p=r.position+Vector2(0,-33)
	w.hud.draw_rect(Rect2(p,Vector2(215,31)),Color("101d22e6"))
	w.label_at(p+Vector2(10,22),"ประตู",16,Color("dbdedb"))
	for i in 8:
		var c=Color("435358")
		if i<d.wood: c=Color("e97554" if d.wood==1 else "8cd3bf")
		elif i>=WOOD and i<WOOD+d.plank: c=Color("efbc69")
		w.hud.draw_rect(Rect2(p+Vector2(69+i*17,9),Vector2(14,13)),c)
	return true

# A remembered target can be the latch itself or a point on the other side.
# Never query the hidden player's current position. Hits make playback
# sounds, but never generate new memories that keep the attacker here.
func barrier(w,e,goal):
	if closed.is_empty(): return null
	for pt in closed:
		if e.p.distance_squared_to(pt)>28.: continue
		var a=e.p-pt
		var b=goal-pt
		if absf(a.y)<.64 or a.y*b.y>.001: continue
		if b.length_squared()>.18:
			var dx=lerpf(a.x,b.x,absf(a.y)/(absf(a.y)+absf(b.y)))
			if absf(dx)>.79: continue
		var near=pt+Vector2(0,signf(a.y)*.94)
		if not w.floor_clear(near) or not w.clear_line(e.p,near): continue
		return closed[pt]
	return null

func attack(w,e,contact,dt):
	if contact==null or contact[2] or closed.is_empty():
		e.erase("knock")
		return false
	var goal=contact[0]
	var d=barrier(w,e,goal)
	if d==null:
		e.erase("knock")
		return false
	var side=signf(e.p.y-d.at.y)
	var approach=d.at+Vector2(0,side*.94)
	var delta=approach-e.p
	if delta.length()>.19:
		e.erase("knock")
		var prev=e.p
		var axis=delta.normalized()
		e.p=w.move_actor(e.p,delta.limit_length(1.39*dt),e.body)
		e.body.position=w.pos(e.p)
		e.body.rotation.y=atan2(-axis.x,-axis.y)
		w.infected.advance(w,e,dt,prev.distance_to(e.p),false)
		return true
	var cycle=.48 if e.get("variant",0)==7 else .84 if e.hp>1 else 1.04
	e.knock=e.get("knock",0.)+dt
	e.body.rotation.y=0. if side>0 else PI
	w.infected.advance(w,e,dt,0.,true)
	var reach=smoothstep(.05,.52,e.knock/cycle)*(1.-smoothstep(.56,.9,e.knock/cycle))
	for j in 2:
		var hand=Vector3((j*2-1)*.152,1.262+.161*(1.-reach),-.316-.408*reach)
		w.loadout.grip(w,e.body,j,hand)
	if e.knock>=cycle*.54 and e.knock-dt<cycle*.54:
		strike(w,d)
	if e.knock>=cycle: e.knock=fmod(e.knock,cycle)
	if d.open:
		e.delay=0.
		e.erase("knock")
	return true

func strike(w,d):
	if d.open or d.wood==0: return
	if d.plank>0: d.plank-=1
	else: d.wood-=1
	d.shake=.27
	shaking[d.at]=true
	w.mixer.play(w,"pound",d.at,-3.,17.,.93 if d.plank else 1.04,3)
	refresh(w,d)
	if d.wood==0:
		w.openings.flip(w,d,true)
		w.openings.moving.erase(d.at)
		w.mixer.play(w,"slam",d.at,-3.,19.,.63,3)
		if w.player.distance_to(d.at)<9.: tell(w,"หน้าต่างแตก!" if d.window else "ประตูถูกพังแล้ว!")
		if w.auto_save: w.checkpoint()
