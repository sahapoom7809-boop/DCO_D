extends RefCounted

var route=[]
var burst=0.
var dodge=false
var direction=Vector2.ZERO
var rest=0.

var decks=[]

func build(w):
	for site in w.SITES:
		for axis in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
			var best=null
			var score=-INF
			for n in range(-8,9):
				var side=axis.orthogonal()
				for depth in range(20,7,-1):
					var panel=site+axis*depth+side*n
					if w.daily.boundary.get(Vector2i(panel))!=site: continue
					if panel.distance_to(w.forts[site].rear)<2.6: break
					var room=true
					for k in 9:
						if not w.floor_clear(panel-axis*(1.+k*.25)): room=false
					if not room: break
					var value=-absf(n-4.)*.1
					if w.floor_clear(panel+axis*1.2): value+=3.
					for sign_side in [-1,1]:
						for offset in [1.,2.,3.]:
							if w.floor_clear(panel-axis*offset+side*sign_side*.79): value+=1.
					if value>score:
						best=panel
						score=value
					break
			if best==null: continue
			var high=axis==Vector2.UP and w.rooms.style(w.SITES.find(site))==3
			var deck={"panel":best,"axis":axis,"high":high}
			decks.append(deck)
			var root=Node3D.new()
			w.add_child(root)
			root.position=w.pos(best)
			root.rotation.y=atan2(axis.x,axis.y)
			var height=3.24 if high else 1.36
			var width=3.4 if high else 2.1
			var steps=10 if high else 6
			for j in steps:
				var t=float(j+1)/steps
				w.block(root,Vector3(0,height*t-.082,-2.77+1.45*t),Vector3(1.56,.16,1.45/steps+.025),"926c48")
			w.block(root,Vector3(0,height-.105,-.86),Vector3(width,.21,1.04),"71583e")
			for sign_side in [-1,1]:
				for z in [-.44,-1.29]:
					w.block(root,Vector3(sign_side*(width*.5-.08),height*.5+.43,z),Vector3(.14,height+.86,.14),"484e47")
				w.block(root,Vector3(sign_side*(width*.5-.08),height+.86,-.86),Vector3(.1,.1,1.),"aa9166")
			if high:
				for y in [.46,.87]:
					w.block(root,Vector3(0,height+y,-.44),Vector3(width,.08,.08),"977353")

# Local coordinates relative to the centre of a wall panel.
func stairs(w):
	if w.driving: return null
	for site in w.SITES:
		if not w.forts.has(site): continue
		var delta=w.player-w.gate(site)
		if delta.y< -4.35 or delta.y>-.6 or absf(absf(delta.x)-3.)>1.84: continue
		var panel=w.gate(site)+Vector2(3*signf(delta.x),0)
		return {"panel":panel,"local":w.player-panel,"axis":Vector2.DOWN,"high":false}
	for d in decks:
		var v=w.player-d.panel
		var q=Vector2(v.dot(d.axis.orthogonal()),v.dot(d.axis))
		if q.y>=-3.6 and q.y<=-.58 and absf(q.x)<1.84:
			return {"panel":d.panel,"local":q,"axis":d.axis,"high":d.high}
	return null

func elevation(w):
	var a=stairs(w)
	if a==null: return 0.
	var v=a.local
	if a.high: return (1.-smoothstep(1.4,1.84,absf(v.x)))*clampf((v.y+2.77)*2.235,0.,3.24)
	return (1.-smoothstep(.84,1.22,absf(v.x)))*clampf((v.y+2.77)*.94,0.,1.36)

func label(w):
	if not route.is_empty(): return "หยุดปีน"
	var a=stairs(w)
	if a==null: return ""
	if a.high: return "ลงชั้นล่าง" if elevation(w)>1.1 else "ขึ้นชั้นสอง"
	return "ลงบันได" if elevation(w)>1.1 else "ปีนขึ้นจุดยิง"

func start(w):
	if not route.is_empty():
		route.clear()
		return
	var a=stairs(w)
	if a==null or burst>0.: return
	if elevation(w)>1.1:
		route=[a.panel-a.axis*2.98]
	else:
		if absf(a.local.x)>.86: route.append(a.panel-a.axis*2.9)
		route.append(a.panel-a.axis*1.08)
	w.fingers.clear()
	w.shooting=false
	w.aim_time=0.

func advance(w,dt):
	var old=w.player
	var dest=route[0]
	var next=old.move_toward(dest,dt*2.65)
	w.player=w.move_actor(old,next-old)
	if w.player.distance_to(next)>.005:
		route.clear()
		w.notice="ทางขึ้นลงติดสิ่งกีดขวาง"
		w.notice_time=1.6
	elif w.player.distance_to(dest)<.01: route.pop_front()
	var delta=w.player-old
	w.hero.position=w.pos(w.player)
	w.hero.set_meta("travel_delta",delta)
	if delta.length()>.001: w.hero.rotation.y=atan2(-delta.x,-delta.y)
	w.stride(w.hero,dt,1.)
	w.animate_player(dt,1.)

func over_wall(w):
	var a=stairs(w)
	if a==null or a.high or elevation(w)<1.24 or absf(a.local.x)>.86: return false
	var dest=a.panel+a.axis*1.2
	if not w.floor_clear(dest) or w.occupied_by_actor(dest,w.hero):
		w.notice="ไม่มีที่ลงนอกรั้ว"
		w.notice_time=1.6
		return true
	w.openings.vault={"from":w.player,"to":dest,"t":0.,"wall":true}
	w.energy-=10. if w.skills.unlocked(w,2) else 14.
	return true

func button(w,i):
	return Rect2(w.hud.size.x-385+103*i,408,97,55)

func draw(w):
	if w.driving or not route.is_empty(): return
	w.chip(button(w,0),"ข้ามรั้ว" if elevation(w)>=1.24 and not stairs(w).high else "กระโดด")
	w.chip(button(w,1),"หลบ")

func handle(w,e):
	if w.driving or w.searching!=null or w.swing_time>0 or w.loading>0 or w.frontier.climb>=0 or not route.is_empty(): return false
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else KEY_NONE
	for i in 2:
		if key!=[KEY_O,KEY_ALT][i] and not (tap and button(w,i).has_point(e.position)): continue
		if rest>0.: return true
		var cost=10 if w.skills.unlocked(w,2) else 14
		if w.energy<cost:
			w.notice="ต้องใช้แรง %d หน่วย"%cost
			w.notice_time=1.4
			return true
		w.activities.stop(w)
		w.shooting=false
		if i==0 and over_wall(w): return true
		dodge=i==1
		direction=w.walking.normalized() if w.walking.length()>.1 else Vector2.UP.rotated(-w.hero.rotation.y)*(-1 if dodge else 1)
		burst=.32 if dodge else .5
		rest=.88
		w.energy-=10. if w.skills.unlocked(w,2) else 14.
		return true
	return false

func move(w,dt):
	var period=.32 if dodge else .5
	var old=w.player
	w.player=w.move_actor(old,direction*minf(dt,burst)*(7.6 if dodge else 4.2))
	burst=maxf(0.,burst-dt)
	var arc=sin(PI*burst/period)
	w.hero.position=w.pos(w.player)
	w.hero.set_meta("travel_delta",w.player-old)
	w.stride(w.hero,dt,1.)
	w.animate_player(dt,1.)
	if burst<=0.: return
	var body=w.hero
	body.get_node("Gun").hide()
	for item in w.hand_models.values(): item.hide()
	w.sling_weapon()
	var travel=direction.rotated(body.rotation.y)
	var side_lean=travel.x if dodge else .12
	var lift=arc*(.76 if not dodge else -.245)
	body.position.y+=lift
	var coat=body.get_node("Coat")
	coat.rotation=Vector3(-arc*(.78 if dodge else .43),-.28*arc,-side_lean*arc*.48)
	var pivot=Vector3(0,.921,0)
	coat.position=pivot-coat.basis*pivot
	var head=body.get_node("Head")
	head.position=coat.transform*Vector3(0,1.624,-.052)
	head.rotation=coat.rotation*.6
	for i in 2:
		var sign_side=i*2-1
		var lead=1. if i==0 else -1.
		var foot=Vector3(sign_side*(.12+.11*arc),.116+arc*(.245 if dodge else .28+.1*lead),-.31*lead*arc)
		if dodge: foot+=Vector3(travel.x,0,travel.y)*lead*arc*.34
		w.motion.stance(body,i,foot,.39*arc,-sign_side*.13,sign_side*.14)
		var elbow=coat.transform*Vector3(sign_side*(.25+.17*arc),1.12,-.08+lead*.2*arc)
		var hand=coat.transform*Vector3(sign_side*(.24+.21*arc),.91+.36*arc,-.21+lead*.28*arc)
		w.bend_arm(body,i,elbow,hand)

func behind(w,e):
	if not w.senses.quiet or e.has("faction") or e.get("variant",0)==5 or e.has("over"): return false
	var forward=Vector2.UP.rotated(-e.body.rotation.y)
	return e.p.distance_to(w.player)<1.32 and forward.dot(e.p.direction_to(w.player))<-.72

# During the crossing the simulation stays on a valid landing. Save files
# never contain a position in the stair collider or between floor maps.
var flight={}
var rise=0.

func stairs_begin(w,f):
	if not flight.is_empty() or w.driving: return
	var outside=f.has("exit")
	var down=f.dir<0
	var at=f.at
	if outside and down:
		w.city.arrive(w,f)
		if w.city.upstairs(w.player): return
		at=w.loft.up[f.to].at
	var bottom=at+Vector2.DOWN*(1.62 if outside else .85)
	var top=at+Vector2.UP*(1.22 if outside else .85)
	var height=3.67 if outside else 1.2
	if down and not outside:
		bottom=at+Vector2.UP*.85
		top=at+Vector2.DOWN*.85
	w.fingers.clear()
	w.shooting=false
	w.aim_time=0.
	w.activities.stop(w)
	flight={"f":f,"start":w.player,"bottom":bottom,"top":top,"height":height,
		"reverse":outside and down,"time":0.,"duration":1.85 if outside else 1.04}
	w.hero.rotation.y=PI if down else 0.

func stair_tick(w,dt):
	if flight.is_empty(): return
	var a=flight
	a.time+=dt
	var t=clampf(a.time/a.duration,0.,1.)
	if a.reverse: t=1.-t
	var u=clampf((t-.27)/.73,0.,1.)
	var pt=a.start.lerp(a.bottom,minf(1.,t/.27)) if t<.27 else a.bottom.lerp(a.top,u)
	var before=Vector2(w.hero.position.x,w.hero.position.z)
	var delta=pt-before
	w.hero.set_meta("travel_delta",delta)
	if delta.length_squared()>.00001: w.hero.rotation.y=atan2(-delta.x,-delta.y)
	w.hero.position=w.pos(pt)
	w.stride(w.hero,dt,.84)
	w.animate_player(dt,.84)
	rise=a.height*u
	w.hero.position.y+=rise
	if a.time<a.duration: return
	flight={}
	rise=0.
	w.hero.position=w.pos(w.player)
	if not a.reverse: w.city.arrive(w,a.f)
	w.defense.landing=a.f.to
	w.stride(w.hero,dt,0.)
