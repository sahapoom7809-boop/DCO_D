extends SceneTree
var cap
var w
var failed=0
func _initialize(): call_deferred("test")
func check(condition,reason):
	if not condition:
		failed+=1
		print("FAIL ",reason)
func tap(rect):
	var e=InputEventScreenTouch.new()
	e.position=rect.get_center()
	e.pressed=true
	w._input(e)
	e.pressed=false
	w._input(e)

func measure(seconds):
	await create_timer(seconds).timeout
	var frames=cap.get_buffer(cap.get_frames_available())
	var peak=Vector2.ZERO
	for p in frames: peak=peak.max(p.abs())
	cap.clear_buffer()
	return peak

func test():
	w=load("res://main.tscn").instantiate()
	w.run_seed=76
	w.slot="user://sound-test36.save"
	w.auto_save=false
	var m=w.mixer
	m.settings_path="user://mix-test36.cfg"
	root.add_child(w)
	w.journey.choose(w,0)
	w.set_physics_process(false)
	w.set_process(false)
	m.volumes=m.DEFAULTS.duplicate()
	m.configure()
	check(m.samples.size()==30,"sample count")
	for k in m.samples:
		check(m.samples[k].get_length()>.22,k+" duration")
		if k in m.LOOPS: check(m.samples[k].loop_end>12000,k+" loop")
	check(m.listener.is_current(),"listener")
	cap=AudioEffectCapture.new()
	cap.buffer_length=1.6
	AudioServer.add_bus_effect(0,cap)
	await create_timer(.18).timeout
	cap.clear_buffer()
	var at=w.player
	for i in [-1,0,1]:
		var pos=at+Vector2(4.*i,0.).rotated(-w.YAW)
		check(m.play(w,"pave0",pos,-6.,12.),"voice")
		var peaks=await measure(.53)
		print("stereo ",i," ",peaks)
		check(peaks.length()>.003,"output")
		if i<0: check(peaks.x>peaks.y,"left")
		if i>0: check(peaks.x<peaks.y,"right")
		if i==0: check(absf(peaks.x-peaks.y)<.004,"centre")
	check(not m.play(w,"pave0",at+Vector2(50,0)),"distance culling")
	var driver=w.townsfolk.groups[0].members[1]
	var saved=driver.p
	driver.in_car=true
	driver.p=at+Vector2.RIGHT*7
	m.truck_mix(w,.1)
	check(m.delivery.playing,"courier engine")
	driver.p=at+Vector2.RIGHT*32
	m.truck_mix(w,.1)
	check(not m.delivery.playing,"courier cutoff")
	driver.in_car=false
	driver.p=saved
	w.clock=210.
	w.rain=.82
	m.tick(w,.37)
	check(m.loops.night.playing and m.loops.rain.playing,"weather")
	var rain=await measure(.31)
	check(rain.length()>.002,"rain output")
	w.driving=true
	m.tick(w,.4)
	var idle=m.loops.engine.pitch_scale
	w.velocity=Vector2(10,0)
	m.tick(w,.32)
	check(m.loops.engine.pitch_scale>idle and m.loops.tires.playing,"engine")
	w.driving=false
	w.velocity=Vector2.ZERO
	w.pause_game()
	tap(m.button(w))
	check(m.shown and w.waiting and m.suspended,"pause menu")
	tap(m.control(w,1))
	check(m.volumes[1]==50,"touch volume")
	var zero=m.control(w,0)
	zero.size.x=12
	tap(zero)
	check(m.volumes[0]==0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(m.BUSES[0])),"mute")
	m.volumes[0]=77
	m.read_settings()
	check(m.volumes[0]==0 and m.volumes[1]==50,"persistent mix")
	await measure(.23)
	w.sounds[0].play()
	var silent=await measure(.53)
	print("night rain ",rain," muted gun ",silent)
	check(silent.length()<.0001,"combat mute")
	tap(m.nav(w,0))
	tap(m.nav(w,2))
	tap(w.pause_rect(0))
	check(m.volumes==m.DEFAULTS and not w.waiting and not m.suspended,"resume")
	w.clock=113.
	w.rain=0.
	m.tick(w,4.)
	check(not m.loops.engine.playing and not m.loops.rain.playing and not m.loops.night.playing,"loop cleanup")
	w.enemies.clear()
	for i in 3:
		w.spawn(Vector2(0.,15.+i),i)
		var e=w.enemies.back()
		var v=w.infected.speed(e,true,.81)
		var after=w.infected.speed(e,true,2.2)
		check(v>after if i==2 else v==after,"burst")
		e.hp=1
		check(w.infected.speed(e,true,.01)<v,"injury")
		for j in 90:
			w.infected.advance(w,e,.02,.034,false)
			check(e.body.get_node("Head").transform.is_finite(),"head")
			for side in 2: check(e.body.get_child(side).get_child(1).get_child(1).global_position.y>.08,"ankle")
		var phase=e.body.get_meta("gait")
		w.infected.advance(w,e,.02,0.,false)
		check(phase==e.body.get_meta("gait"),"idle")
	w.checkpoint()
	var state=w.read_run()
	check(state[24][23].strains==[0,1,2] and w.transfer.valid(state),"traits save")
	state[24][23].strains[1]=77
	check(not w.transfer.valid(state),"reject invalid traits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.slot))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	AudioServer.remove_bus_effect(0,0)
	w.free()
	print("Sound and infection errors ",failed)
	quit(0 if failed==0 else 1)
