extends SceneTree
func _initialize():
	call_deferred("test")
func press(w,k):
	var e = InputEventKey.new()
	e.keycode = k
	e.pressed = true
	w._input(e)
func tap(w,r):
	var e = InputEventScreenTouch.new()
	e.pressed = true
	e.index = 1
	e.position = r.get_center()
	w._input(e)
	e.pressed = false
	w._input(e)
func approach(w,point):
	var center = w.caches[point].room
	for i in range(4,17):
		for j in 32:
			var pt = point+Vector2.from_angle(j*TAU/32)*i*.1
			if not w.floor_clear(pt) or w.room_at(pt)!=center: continue
			w.player = pt
			if w.nearest_loot()==point: return true
	print("No approach to ",point," ",w.caches[point].kind," plan ",w.homes.layouts[center])
	return false

const SLOT="user://test_scavenging_38.save"
func start(resume):
	var w = load("res://main.tscn").instantiate()
	w.slot = SLOT
	w.run_seed = 76
	w.auto_save = resume
	root.add_child(w)
	w.auto_save = false
	if resume: press(w,KEY_ENTER)
	else: w.journey.choose(w,0)
	w.set_physics_process(false)
	w.set_process(false)
	return w

func test():
	var w = start(false)
	var s = w.scavenging
	var p = w.journal.points[0]
	assert(approach(w,p) and s.target(w)==p)
	var initial_contents=w.caches[p].items.duplicate(true)
	var original = w.caches[p].face.position.z
	var xp = w.xp[1]
	var normal = s.seconds(w,p,0)
	var actual = w.enemies
	w.enemies = [{"p":w.player+Vector2(.55,0)},{"p":w.player+Vector2(3.,0)},{"p":w.player+Vector2(12.,0)}]
	w.mixer.volumes[0]=0
	press(w,KEY_F)
	assert(w.searching==p and s.mode==1 and is_equal_approx(w.duration,normal*1.6))
	assert(w.enemies[0].has("heard") and not w.enemies[1].has("heard"))
	w.advance_search(w.duration*.25)
	w.animate_player(.1,0)
	assert(w.caches[p].face.position.z>original)
	tap(w,s.button(w,2))
	assert(w.searching==p and s.mode==2 and is_equal_approx(w.duration,normal*.5))
	assert(w.enemies[1].heard==w.player and not w.enemies[2].has("heard"))
	assert(is_equal_approx(w.elapsed/w.duration,.25))
	press(w,KEY_X)
	assert(s.mode==0 and is_equal_approx(w.elapsed/w.duration,.25))
	press(w,KEY_E)
	assert(w.searching==null and s.progress[p]==.25 and w.xp[1]==xp)
	w.enemies=actual
	w.mixer.volumes[0]=90
	press(w,KEY_M)
	press(w,KEY_F)
	assert(w.map_open and w.searching==null)
	press(w,KEY_M)
	var m=InputEventMouseButton.new()
	m.position=s.button(w,1).get_center()
	m.button_index=MOUSE_BUTTON_LEFT
	m.pressed=true
	w._input(m)
	m.pressed=false
	w._input(m)
	assert(s.mode==1 and not w.shooting and w.searching==p)
	w.advance_search(.37*w.duration)
	assert(is_equal_approx(s.progress[p],.62))
	w.fingers[0]={"left":true,"start":Vector2.ZERO,"at":Vector2(65,0)}
	w._physics_process(.016)
	w.fingers.clear()
	assert(w.searching==null and w.opened==null and w.xp[1]==xp and not w.caches[p].seen)
	w.checkpoint()
	assert(w.save_status=="SAVED")
	print("Quiet, normal, rush, AI while muted, touch, mouse, keyboard and interruption passed")
	w.free()
	w=start(true)
	s=w.scavenging
	assert(w.searching==null and is_equal_approx(s.progress[p],.62))
	assert(is_equal_approx(w.caches[p].face.position.z,original+.21*.62))
	var data=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(data))==data)
	for bad in [-.05,1.,1.3,NAN,INF,0,"1"]:
		data[24][23].search_progress[p]=bad
		assert(w.transfer.decode(w.transfer.encode(data)).is_empty())
	assert(approach(w,p))
	assert(w.caches[p].items==initial_contents)
	# Give the restored fixture a known item so it can be reopened even on an empty roll.
	w.caches[p].items={"Food":1}
	tap(w,s.button(w,0))
	assert(s.mode==0 and is_equal_approx(w.elapsed/w.duration,.62))
	w.advance_search(.39*w.duration)
	assert(w.opened==p and w.journal.shown and not s.progress.has(p))
	assert(is_equal_approx(w.caches[p].face.position.z,original+.21))
	var after=w.xp[1]
	assert(after>xp)
	press(w,KEY_ESCAPE)
	w.opened=null
	var items=w.caches[p].items.duplicate(true)
	assert(items.has("Food"))
	press(w,KEY_F)
	assert(w.searching==null and w.opened==null)
	press(w,KEY_E)
	assert(w.opened==p and w.xp[1]==after and w.caches[p].items==items)
	print("0.38 restore, transfer, invalid import, drawer, discovery and reward passed")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	quit()
