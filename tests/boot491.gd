extends SceneTree
const SLOT="user://cold491-test.save"
func _initialize(): call_deferred("test")
func touch(p,down):
	var e=InputEventScreenTouch.new()
	e.index=0
	e.pressed=down
	e.position=p
	root.push_input(e,true)
func tap(r):
	touch(r.get_center(),true)
	touch(r.get_center(),false)
func start():
	var w=load("res://main.tscn").instantiate()
	w.slot=SLOT
	var t=Time.get_ticks_msec()
	root.add_child(w)
	current_scene=w
	print("ready ms ",Time.get_ticks_msec()-t," seed ",w.run_seed," nodes ",w.get_child_count()," memory ",OS.get_static_memory_usage())
	return w
func test():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	root.size=Vector2i(1536,716)
	var w=start()
	await process_frame
	await process_frame
	print("menu draws ",w.menu_draws," hud ",w.hud.size)
	assert(w.menu_draws>0 and w.hud.get_parent() is CanvasLayer and w.journey.choosing and w.city.buildings.is_empty() and not w.camera.is_inside_tree())
	var face=w.journey.candidates[0].face
	tap(w.journey.styling_rect(w,0))
	assert(face!=w.journey.candidates[0].face)
	tap(w.journey.rect(w,0))
	assert(w.journey.rolls==2)
	var bio=w.journey.candidates[0].duplicate()
	tap(w.journey.rect(w,1))
	assert(w.boot_step>0)
	for i in 12:
		await process_frame
		if w.game_ready or w.launch_error: break
	print("game ",w.game_ready," step ",w.boot_step," camera ",w.camera.position)
	assert(w.game_ready and w.camera.current and w.hero.visible and w.people[0].face==bio.face)
	var before=w.player
	var p=Vector2(160,518)
	touch(p,true)
	var drag=InputEventScreenDrag.new()
	drag.index=0
	drag.position=p+Vector2(73,0)
	root.push_input(drag,true)
	assert(w.stick(true).length()>.5)
	for i in 5: w._physics_process(.033)
	touch(drag.position,false)
	print("movement ",before.distance_to(w.player))
	assert(before.distance_to(w.player)>.01 and w.fingers.is_empty())
	w.checkpoint()
	var data=w.read_run()
	assert(w.transfer.valid(data))
	w.free()
	await process_frame
	root.size=Vector2i(1280,720)
	w=start()
	await process_frame
	await process_frame
	assert(not w.journey.saved.is_empty() and w.menu_draws>0)
	tap(w.journey.rect(w,0))
	for i in 12:
		await process_frame
		if w.game_ready or w.launch_error: break
	assert(w.game_ready and w.people[0].face==bio.face)
	print("PASS 491 touch, save, resume")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	quit()
