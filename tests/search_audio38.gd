extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	root.size=Vector2i(1280,720)
	w.run_seed=76
	w.auto_save=false
	w.mixer.settings_path="user://test_sound38.cfg"
	root.add_child(w)
	w.journey.choose(w,0)
	w.set_physics_process(false)
	w.set_process(false)
	w.mixer.volumes=w.mixer.DEFAULTS.duplicate()
	w.mixer.configure()
	w.mixer.rng.seed=3838
	var cap=AudioEffectCapture.new()
	cap.buffer_length=2.
	AudioServer.add_bus_effect(0,cap)
	w.player=Vector2(6,5)
	w.hero.position=w.pos(w.player)
	w.follow()
	var p=w.nearest_loot()
	assert(p!=null)
	var s=w.scavenging
	assert(not s.button(w,0).intersects(s.button(w,1)))
	assert(not s.button(w,0).intersects(s.button(w,2)))
	assert(s.button(w,1).position.x>229. and s.button(w,2).end.x<w.hud.size.x-229.)
	print("HUD size ",w.hud.size," ",w.caches[p].kind)
	var energy=[]
	for mode in [1,0,2]:
		await create_timer(.5).timeout
		cap.clear_buffer()
		w.begin_search(p,mode)
		w.hud.queue_redraw()
		await create_timer(.95).timeout
		var frames=cap.get_buffer(cap.get_frames_available())
		var sum=0.
		for frame in frames: sum+=frame.length_squared()
		energy.append(sum)
		print("Mode ",mode," captured ",frames.size()," stereo frames, energy ",sum)
		w.interact()
	assert(energy[2]>energy[1] and energy[1]>energy[0] and energy[0]>.001)
	print("Three search loudness levels passed")
	AudioServer.remove_bus_effect(0,0)
	w.free()
	quit()
