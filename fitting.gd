extends RefCounted

# Use the same actor factory and geometry as the live map. These small
# isolated viewports only render when a character or a camera pose changes.
var views = {}
var full = false
var angle = 0

func clear():
	for entry in views.values(): entry.viewport.queue_free()
	views.clear()
	full = false
	angle = 0

func prepare(w,bio,id,standing=false):
	if DisplayServer.get_name()=="headless": return
	var v = SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_2X
	v.size = Vector2i(240,440) if standing else Vector2i(504,452)
	w.add_child(v)
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d4df")
	env.ambient_light_energy = 1.08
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
		sun.light_energy = 1.11 if j==0 else 1.65
	var model = w.actor(Vector2.ZERO,true,id,bio,v)
	model.get_node("Head").rotation = Vector3.ZERO
	var entry = {"viewport":v,"model":model,"cam":cam}
	views[bio.face] = entry
	pose(entry,standing,1 if standing else 0)

func pose(entry,standing,turn):
	var cam = entry.cam
	cam.size = 2.06 if standing else .419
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
