extends RefCounted

# Use the same actor factory and geometry as the live map. These small
# isolated viewports only render when a character or a camera pose changes.
var views = {}
var full = false
var angle = 0

func clear():
	stage = false
	touch_id = -3
	for entry in views.values(): entry.viewport.queue_free()
	views.clear()
	full = false
	angle = 0

func prepare(w,bio,id,standing=false):
	if DisplayServer.get_name()=="headless": return
	var v = SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_DISABLED
	v.size = Vector2i(360,660) if standing else Vector2i(504,452)
	w.add_child(v)
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d4df")
	env.ambient_light_energy = .72
	var cam = Camera3D.new()
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	v.add_child(cam)
	cam.current = true
	for j in 2:
		var sun = DirectionalLight3D.new()
		v.add_child(sun)
		sun.rotation_degrees = Vector3(-27,-34 if j==0 else 136,0)
		sun.light_color = Color("ffe4c9" if j==0 else "aacbe4")
		sun.light_energy = 1.26 if j==0 else 1.68
	var model = w.actor(Vector2.ZERO,true,id,bio,v)
	model.get_node("Head").rotation = Vector3.ZERO
	var entry = {"viewport":v,"model":model,"cam":cam}
	views[bio.face] = entry
	full = standing
	angle = 1 if standing else 0
	pose(entry,standing,angle)

func pose(entry,standing,turn):
	var cam = entry.cam
	cam.size = 2.08 if standing else (.53 if entry.viewport.size.x<400 else .419)
	cam.position = Vector3(0,.98 if standing else entry.model.scale.y*1.624-.045,2.9)
	entry.model.rotation.y = PI+turn*PI/6
	entry.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func paint(w,bio,r):
	w.hud.draw_rect(r,Color("182425"))
	if not views.has(bio.face):
		w.tailor.cast.picture(w.hud,bio.face,r)
		return
	var view = views[bio.face].viewport
	var ratio = float(view.size.x)/view.size.y
	var scaled = Vector2(r.size.y*ratio,r.size.y)
	if scaled.x>r.size.x: scaled *= r.size.x/scaled.x
	w.hud.draw_texture_rect(view.get_texture(),Rect2(r.get_center()-scaled/2,scaled),false)

func reset(w,person):
	clear()
	prepare(w,w.people[0] if person==null else person.bio,0 if person==null else person.id+1)

func turn_view(side):
	if views.is_empty(): return
	if side==0: full = not full
	else: angle = wrapi(angle+side,-6,6)
	pose(views.values()[0],full,angle)

# Use the same skeleton, coat pivot and leg solver as play. The stage
# has its own viewport. No map actor or inventory slot is repurposed.
var stage = false
var mode = 1
var clock = 0.
var frame_time = 0.
var previous_angle = 0
var previous_full = true
var touch_id = -3
var drag_x = 0.
const MODES = ["ยืนพัก","เดิน","วิ่ง"]

func open_stage(w):
	if views.is_empty(): return
	stage = true
	mode = 1
	frame_time = .1
	previous_full = full
	previous_angle = angle
	full = true
	angle = 2
	var entry = views.values()[0]
	entry.viewport.size = Vector2i(560,640)
	pose(entry,true,angle)
	tick(w,0.)

func leave(w):
	stage = false
	touch_id = -3
	var entry = views.values()[0]
	angle = previous_angle
	full = previous_full
	entry.viewport.size = Vector2i(360,660)
	w.motion.walk(w,entry.model,0.,0.)
	w.combat_pose(entry.model,false,0.)
	entry.model.position.y = 0.
	entry.model.get_node("Head").rotation = Vector3.ZERO
	pose(entry,full,angle)
	w.hud.queue_redraw()

func tick(w,dt):
	if not stage or views.is_empty(): return
	frame_time += dt
	if frame_time<1./30.: return
	var delta = minf(.066,frame_time)
	frame_time = fmod(frame_time,1./30.)
	clock += delta
	var entry = views.values()[0]
	var model = entry.model
	var saved = w.breath
	w.breath = clock
	w.motion.walk(w,model,delta,[0.,.425,1.31][mode])
	w.combat_pose(model,false,delta)
	w.breath = saved
	entry.model.rotation.y = PI+angle*PI/6.
	entry.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func control(w,i):
	var mid = w.hud.size*.5
	if i==5: return Rect2(mid+Vector2(308,-290),Vector2(190,66))
	if i>=3: return Rect2(mid+Vector2(200+(i-3)*155,195),Vector2(144,74))
	return Rect2(mid+Vector2(200,-104+i*91),Vector2(299,73))

func action(w,e):
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var touch = e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT
	var drag = e is InputEventScreenDrag or e is InputEventMouseMotion
	if key in [KEY_ESCAPE,KEY_X,KEY_ENTER,KEY_KP_ENTER]:
		leave(w)
		return
	if key in [KEY_1,KEY_2,KEY_3]: mode = key-KEY_1
	if key in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT]:
		angle += -1 if key in [KEY_A,KEY_LEFT] else 1
	if touch:
		var id = e.index if e is InputEventScreenTouch else -1
		if not e.pressed:
			if id==touch_id: touch_id = -3
			return
		for i in 6:
			if not control(w,i).has_point(e.position): continue
			if i==5:
				leave(w)
				return
			if i<3: mode = i
			else: angle += -1 if i==3 else 1
		if e.position.x<w.hud.size.x*.5+147:
			touch_id = id
			drag_x = e.position.x
	elif drag and touch_id!=-3:
		var id = e.index if e is InputEventScreenDrag else -1
		if id!=touch_id: return
		angle += (e.position.x-drag_x)*.016
		drag_x = e.position.x
	angle = wrapf(float(angle),-6.,6.)
	w.hud.queue_redraw()

func draw_stage(w,bio):
	var mid = w.hud.size*.5
	var r = Rect2(mid+Vector2(-447,-320),Vector2(560,640))
	w.hud.draw_rect(Rect2(Vector2.ZERO,w.hud.size),Color("091414"))
	paint(w,bio,r)
	w.hud.draw_rect(Rect2(r.position,Vector2(4,r.size.y)),Color("54736a"))
	w.label_at(mid+Vector2(200,-171),bio.name,33,Color("f2c481"))
	w.label_at(mid+Vector2(200,-132),"%d ซม.   •   "%roundi(177*bio.height)+w.tailor.cast.FRAME[bio.face],20,Color("b7d1ca"))
	for j in 3:
		var rect = control(w,j)
		w.chip(rect,"%d    "%(j+1)+MODES[j])
		if mode==j:
			w.hud.draw_rect(rect,Color("85e5bf"),false,2.)
			w.hud.draw_circle(rect.end-Vector2(26,36),6.,Color("85e5bf"))
	w.chip(control(w,3),"หมุนซ้าย A")
	w.chip(control(w,4),"หมุนขวา D")
	w.chip(control(w,5),"กลับ  [X]")
	w.label_at(mid+Vector2(200,310),"ลากบนตัวละครเพื่อหมุนดูรอบตัว",18,Color("b7d1ca"))
