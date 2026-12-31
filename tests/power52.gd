extends SceneTree
const SLOT="user://power52.save"
func _initialize(): call_deferred("test")
func press(w,k):
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	w._input(e)
func tap(w,r):
	var e=InputEventScreenTouch.new()
	e.position=r.get_center()
	e.pressed=true
	e.index=3
	w._input(e)
	e.pressed=false
	w._input(e)
func start(resume):
	var w=load("res://main.tscn").instantiate()
	w.run_seed=76
	w.auto_save=resume
	w.slot=SLOT
	root.add_child(w)
	w.auto_save=false
	if resume: press(w,KEY_ENTER)
	else: w.journey.choose(w,0)
	w.set_process(false)
	w.set_physics_process(false)
	return w
func move(w,p):
	w.player=p
	w.hero.position=w.pos(p)
	w.follow()
	w.tenure.tick(w,.05,false)
func clear(w):
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
func redraw(w):
	w.hud.queue_redraw()
	await process_frame
	await process_frame

func test():
	var w=start(false)
	w.change_view()
	for i in 4:
		w.quality=i
		w.apply_detail(true)
		assert(Engine.max_fps==[24,30,40,60][i])
		assert(Engine.physics_ticks_per_second==(30 if i<2 else 60))
		assert(is_equal_approx(root.scaling_3d_scale,[.70,.82,.90,1.][i]))
		assert(w.sun.shadow_enabled==(i>1))
		assert(w.atmosphere.visible==(i>0))
		assert(w.camera.far==[40.,54.,68.,82.][i])
		print("verified settings ",i," FPS ",Engine.max_fps," scale ",root.scaling_3d_scale)
	w.quality=1
	w.apply_detail(true)
	var before=w.clock
	for i in 30: w._physics_process(1./30.)
	assert(absf((w.clock-before)*w.MINUTES_PER_TICK-1.)<.001)
	print("PASS mobile graphics profiles and simulation speed")
	w.free()
	quit()
