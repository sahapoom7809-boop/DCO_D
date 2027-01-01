extends RefCounted

var route=[]
var burst=0.
var dodge=false
var direction=Vector2.ZERO
var rest=0.

# Local coordinates relative to the centre of a wall panel.
func stairs(w):
	if w.driving: return null
	for site in w.SITES:
		if not w.forts.has(site): continue
		var delta=w.player-w.gate(site)
		if delta.y< -4.35 or delta.y>-.6 or absf(absf(delta.x)-3.)>1.84: continue
		var panel=w.gate(site)+Vector2(3*signf(delta.x),0)
		return {"panel":panel,"local":w.player-panel}
	return null

func elevation(w):
	var a=stairs(w)
	if a==null: return 0.
	var v=a.local
	return (1.-smoothstep(.84,1.22,absf(v.x)))*clampf((v.y+2.77)*.94,0.,1.36)

func label(w):
	if not route.is_empty(): return "หยุดปีน"
	var a=stairs(w)
	if a==null: return ""
	return "ลงบันได" if elevation(w)>1.1 else "ปีนขึ้นจุดยิง"

func start(w):
	if not route.is_empty():
		route.clear()
		return
	var a=stairs(w)
	if a==null or burst>0.: return
	if elevation(w)>1.1:
		route=[a.panel+Vector2(0,-2.98)]
	else:
		if absf(a.local.x)>.86: route.append(a.panel+Vector2(0,-2.9))
		route.append(a.panel+Vector2(0,-1.08))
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
	if a==null or elevation(w)<1.24 or absf(a.local.x)>.86: return false
	var dest=a.panel+Vector2(0,1.2)
	if not w.floor_clear(dest) or w.occupied_by_actor(dest,w.hero):
		w.notice="ไม่มีที่ลงนอกรั้ว"
		w.notice_time=1.6
		return true
	w.openings.vault={"from":w.player,"to":dest,"t":0.,"wall":true}
	w.energy-=14.
	return true

func button(w,i):
	return Rect2(w.hud.size.x-385+103*i,408,97,55)

func draw(w):
	if w.driving or not route.is_empty(): return
	w.chip(button(w,0),"ข้ามรั้ว" if elevation(w)>=1.24 else "กระโดด")
	w.chip(button(w,1),"หลบ")

func handle(w,e):
	if w.driving or w.searching!=null or w.swing_time>0 or w.loading>0 or w.frontier.climb>=0 or not route.is_empty(): return false
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else KEY_NONE
	for i in 2:
		if key!=[KEY_O,KEY_ALT][i] and not (tap and button(w,i).has_point(e.position)): continue
		if rest>0.: return true
		if w.energy<14.:
			w.notice="ต้องใช้แรง 14 หน่วย"
			w.notice_time=1.4
			return true
		w.activities.stop(w)
		w.shooting=false
		if i==0 and over_wall(w): return true
		dodge=i==1
		direction=w.walking.normalized() if w.walking.length()>.1 else Vector2.UP.rotated(-w.hero.rotation.y)*(-1 if dodge else 1)
		burst=.32 if dodge else .5
		rest=.88
		w.energy-=14.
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
	w.hero.position.y+=(-.24 if dodge else .83)*arc
	w.hero.get_node("Coat").rotation.x-=arc*(.62 if dodge else .22)
	for i in 2:
		var leg=w.hero.get_child(i)
		leg.rotation.x+=arc*(.52 if dodge else .63+i*.25)
		leg.get_child(1).rotation.x-=arc*.79

func behind(w,e):
	if not w.senses.quiet or e.has("faction") or e.get("variant",0)==5 or e.has("over"): return false
	var forward=Vector2.UP.rotated(-e.body.rotation.y)
	return e.p.distance_to(w.player)<1.32 and forward.dot(e.p.direction_to(w.player))<-.72
