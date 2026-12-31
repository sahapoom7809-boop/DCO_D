extends SceneTree
var w
var errors=0
var path="user://test37.save"
var opts="user://test37-audio.cfg"
var at=Vector2(6,9)

func _initialize(): call_deferred("run")
func check(ok,details):
	if not ok:
		errors+=1
		print("FAIL ",details)

func press(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	w._input(e)

func tap(r):
	var e=InputEventScreenTouch.new()
	e.index=2
	e.position=r.get_center()
	e.pressed=true
	w._input(e)
	e.pressed=false
	w._input(e)

func start(resume):
	w=load("res://main.tscn").instantiate()
	w.slot=path
	w.run_seed=76
	w.auto_save=resume
	w.mixer.settings_path=opts
	root.add_child(w)
	w.auto_save=false
	if resume: press(KEY_ENTER)
	else: w.journey.choose(w,0)
	w.set_physics_process(false)
	w.set_process(false)
	w.wave=100.
	for g in w.guards:
		g.hp=0
		g.down=100.
	for foe in w.enemies: foe.body.queue_free()
	w.enemies.clear()
	w.player=at+Vector2.UP*1.17
	w.hero.position=w.pos(w.player)
	w.follow()
	check(w.openings.nearby(w)!=null,"stand at front door")
	return w.openings.entries[at]

func run():
	var d=start(false)
	print("Street entrances ",w.doors.street.size())
	check(d.open and d.wood==4,"default open")
	for p in w.SITES: check(not w.doors.street.has(w.gate(p)),"base excluded")
	var m=w.mixer
	w.parts=2
	press(KEY_V)
	check(not d.open and not w.floor_clear(at) and w.nav.is_point_solid(Vector2i(at)),"closed")
	w.spawn(at+Vector2.DOWN*1.18,0)
	var foe=w.enemies.back()
	for i in 60: w._physics_process(.02)
	check(d.wood==4 and foe.mode=="idle","no hidden target")
	tap(w.openings.button(w,1))
	w.doors.tick(w,.45)
	w.player+=Vector2.UP*.25
	w.doors.tick(w,.01)
	check(d.plank==0 and w.parts==2 and w.doors.prep.is_empty(),"cancel free")
	w.player=at+Vector2.UP*1.17
	press(KEY_U)
	w.doors.tick(w,1.22)
	check(d.plank==4 and w.parts==1,"build")
	press(KEY_V)
	check(not d.open,"locked by brace")
	press(KEY_U)
	check(w.parts==2 and d.plank==0,"recover unused part")
	tap(w.openings.button(w,1))
	w.doors.tick(w,1.22)
	check(d.plank==4 and w.parts==1,"touch build")
	for i in 50: w._physics_process(.02)
	print("First knock ",d.wood," ",d.plank," ",foe.p," ",foe.mode)
	check(d.plank==3 and d.wood==4 and m.caption_text.contains("ทุบประตู"),"noise triggers impact")
	check(w.hp==100 and not w.clear_line(w.player,foe.p),"no through hit")
	w.checkpoint()
	var state=w.read_run()
	check(w.transfer.decode(w.transfer.encode(state))==state,"transfer")
	var invalid=state.duplicate(true)
	invalid[24][23].latches[at][0]=-1
	check(not w.transfer.valid(invalid),"reject negative integrity")
	w.free()
	d=start(true)
	check(not d.open and d.wood==4 and d.plank==3 and w.parts==1 and w.doors.marks.has(at),"brace reload")
	press(KEY_U)
	check(d.plank==0 and w.parts==1,"damaged brace not refunded")
	w.spawn(at+Vector2.DOWN*1.17,1)
	foe=w.enemies.back()
	w.senses.noise(w,w.player,9.)
	for i in 155: w._physics_process(.02)
	check(d.wood==0 and d.open and w.floor_clear(at) and not w.nav.is_point_solid(Vector2i(at)),"breach")
	print("Breach ",d.wood," open ",d.open," remaining health ",w.hp)
	w.checkpoint()
	check(w.transfer.valid(w.read_run()),"breach saved")
	w.free()
	d=start(true)
	check(d.wood==0 and d.open,"breach reload")
	press(KEY_V)
	check(d.wood==4 and d.open and w.parts==0,"repair")
	press(KEY_V)
	press(KEY_U)
	check(not d.open and d.plank==0 and w.doors.prep.is_empty(),"no material")
	m=w.mixer
	m.captions=true
	m.volumes[0]=0
	m.configure()
	m.play(w,"pound",w.player+Vector2.LEFT.rotated(-w.YAW)*2,-5.,12.,1.,3)
	check(m.caption_text.contains("ซ้าย"),"captions when muted")
	w.pause_game()
	tap(m.button(w))
	tap(m.caption_button(w))
	check(not m.captions,"toggle")
	m.captions=true
	m.read_settings()
	check(not m.captions,"setting persisted")
	tap(m.nav(w,0))
	press(KEY_ESCAPE)
	tap(w.pause_rect(0))
	w.player=w.city.HUBS[3]
	m.tick(w,3.)
	check(m.loops.pier.playing and not m.loops.works.playing,"docks")
	w.player=w.city.HUBS[1]
	m.tick(w,3.)
	check(not m.loops.pier.playing and m.loops.works.playing,"factory")
	w.player=at+Vector2.UP*1.17
	m.play(w,"snarl0",at+Vector2.DOWN*1.17,-9.,12.,1.,3)
	check(m.voices[(m.current_voice+11)%12].bus=="LF Infected Behind","muffled through door")
	press(KEY_V)
	m.play(w,"snarl0",at+Vector2.DOWN*1.17,-9.,12.,1.,3)
	check(m.voices[(m.current_voice+11)%12].bus=="LF Infected","clear through opening")
	press(KEY_V)
	w.player=at+Vector2.DOWN*1.16
	w.spawn(at+Vector2.UP*1.14,0)
	foe=w.enemies.back()
	var before=w.parts
	m.caption_time=0.
	tap(w.openings.button(w,1))
	check(foe.get("heard")==at and w.parts==before and m.caption_time==0.,"lure advertises only the door")
	w.senses.perceive(w,foe,.02)
	press(KEY_U)
	check(not foe.has("heard"),"knock cooldown")
	m.caption_time=0.
	m.last_snarl=0.
	m.volumes[0]=0
	m.configure()
	foe.voice_time=0.
	m.enemy(w,foe,.02,false)
	check(foe.voice_time>1. and m.caption_time>0.,"muted snarl cooldown")
	m.volumes=m.DEFAULTS.duplicate()
	m.configure()
	print("0.37 door and sound errors ",errors)
	w.free()
	for file in [path,opts]: DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit(0 if errors==0 else 1)
