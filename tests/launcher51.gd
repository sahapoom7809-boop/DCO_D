extends SceneTree
func _initialize(): call_deferred("test")
func tap(p):
	for down in [true,false]:
		var e=InputEventScreenTouch.new()
		e.position=p
		e.pressed=down
		root.push_input(e,true)
func touch(id,pt,pressed):
	var e=InputEventScreenTouch.new()
	e.position=pt
	e.index=id
	e.pressed=pressed
	root.push_input(e,true)

func drag(id,pt):
	var e=InputEventScreenDrag.new()
	e.position=pt
	e.index=id
	root.push_input(e,true)

func test():
	assert(not FileAccess.file_exists("user://island13.save"),"Use a fresh test HOME")
	root.size=Vector2i(1536,716)
	var file=ProjectSettings.get_setting("application/run/main_scene")
	print("Entry ",file)
	assert(file=="res://boot.tscn")
	var b=load(file).instantiate()
	root.add_child(b)
	current_scene=b
	await process_frame
	await process_frame
	assert(b.state=="menu" and b.world==null)
	tap(b.button(0).get_center())
	assert(b.page=="fresh")
	tap(b.button(0).get_center())
	for i in 22:
		await process_frame
		if b.state=="running": break
	print("status ",b.state," ",b.problem)
	assert(b.state=="running" and b.world.startup_drawn)
	var w=b.world
	assert(w.journey.choosing and w.menu_draws>0)
	assert(w.shoulder)
	tap(w.journey.rect(w,int(w.journey.saved.is_empty())).get_center())
	for i in 15:
		await process_frame
		if w.game_ready: break
	assert(w.game_ready and w.hp>0 and w.camera.current)
	print("PASS launcher -> campaign ",w.player)
	w.set_physics_process(false)
	var cam=w.camera
	assert(cam.projection==Camera3D.PROJECTION_PERSPECTIVE and w.hero.visible)
	assert(not cam.is_position_behind(w.pos(w.player,1.32)))
	var forward=Vector2(-cam.basis.z.x,-cam.basis.z.z).normalized()
	assert(forward.dot(w.aim_world(Vector2.ZERO))>.999)
	var before=w.rig.yaw
	var pt=w.hud.size*Vector2(.62,.45)
	touch(1,pt,true)
	drag(1,pt+Vector2(88,23))
	assert(w.rig.yaw<before and w.rig.tilt>.17 and w.fingers.is_empty() and not w.shooting)
	var left=Vector2(146,w.hud.size.y-145)
	touch(2,left,true)
	drag(2,left-Vector2(0,72))
	assert(w.stick(true).length()>.8 and w.stick(false).is_zero_approx())
	touch(1,pt,false)
	touch(2,left,false)
	assert(w.rig.finger==-1)
	var trigger=Vector2(w.hud.size.x-146,w.hud.size.y-145)
	touch(3,trigger,true)
	assert(w.fingers.has(3) and not w.fingers[3].left)
	touch(3,trigger,false)
	tap(w.side_button().get_center())
	assert(w.rig.side<0.)
	tap(w.view_button().get_center())
	assert(not w.shoulder and cam.projection==Camera3D.PROJECTION_ORTHOGONAL)
	tap(w.view_button().get_center())
	assert(w.shoulder and cam.projection==Camera3D.PROJECTION_PERSPECTIVE)
	var g=w.guards.front()
	w.journey.open(w,g)
	assert(cam.projection==Camera3D.PROJECTION_ORTHOGONAL)
	w.journey.close(w)
	assert(cam.projection==Camera3D.PROJECTION_PERSPECTIVE)
	print("PASS touch pan + move, fire region, swap shoulder, overhead, dialogue")
	w.checkpoint()
	var original=w.player
	w.rig.yaw=0.
	w.rig.tilt=.17
	w.rig.reset()
	w.follow()
	var rear_cell=Vector2i(w.player.round())+Vector2i.DOWN
	var old_block=w.grid.is_point_solid(rear_cell)
	w.grid.set_point_solid(rear_cell,true)
	w.follow()
	assert(w.rig.distance<1.)
	w.grid.set_point_solid(rear_cell,old_block)
	w.driving=true
	w.player=w.car_pos
	w.rig.step(w,.016)
	w.follow()
	assert(is_equal_approx(w.rig.yaw,w.truck.rotation.y))
	w.driving=false
	w.rig.step(w,.016)
	w.auto_save=false
	print("PASS camera wall retract + driving")
	for enemy in w.enemies: enemy.body.queue_free()
	w.enemies.clear()
	w.car_pos=Vector2(8,15)
	w.player=Vector2(0,15)
	w.hero.position=w.pos(w.player)
	w.spawn(w.player+Vector2(0,-1.2),0,1)
	var enemy=w.enemies.back()
	var old=w.player.distance_to(enemy.p)
	w.energy=80.
	w.rig.yaw=0.
	w.rig.reset()
	w.follow()
	touch(4,left,true)
	drag(4,left-Vector2(0,72))
	var start_pt=w.player
	w._physics_process(.025)
	touch(4,left,false)
	assert(w.player.y<start_pt.y and abs(w.player.x-start_pt.x)<.05)
	old=w.player.distance_to(enemy.p)
	w.energy=80.
	tap(w.frontier.push_button(w).get_center())
	assert(w.energy==65. and w.player.distance_to(enemy.p)>old and enemy.stagger>0.)
	tap(w.frontier.push_button(w).get_center())
	assert(w.energy==65.)
	print("PASS forward motion, shove and cooldown")
	w.owned=["Pistol"]
	w.selected="Pistol"
	w.rounds=[5,0]
	w.cooldown=0.
	w.loading=0.
	w.swing_time=0.
	w.searching=null
	var hp=enemy.hp
	touch(3,trigger,true)
	w._physics_process(.02)
	touch(3,trigger,false)
	assert(w.rounds[0]==4 and enemy.hp<hp)
	print("PASS fire via right stick towards camera bearing")
	b.free()
	await process_frame
	b=load(file).instantiate()
	root.add_child(b)
	current_scene=b
	await process_frame
	tap(b.button(0).get_center())
	tap(b.button(0).get_center())
	assert(b.page=="replace")
	tap(b.button(0).get_center())
	tap(b.button(5).get_center())
	tap(b.button(2).get_center())
	tap(b.button(0).get_center())
	tap(b.button(5).get_center())
	tap(b.button(1).get_center())
	assert(b.page=="continue" and b.slots[0][1] and not b.slots[1][0])
	tap(b.button(0).get_center())
	for i in 24:
		await process_frame
		if b.state=="running": break
	assert(b.state=="running" and not b.world.shoulder)
	w=b.world
	assert(w.launch_mode==2)
	for i in 20:
		await process_frame
		if w.game_ready: break
	assert(w.game_ready and w.camera.projection==Camera3D.PROJECTION_ORTHOGONAL)
	assert(w.player.distance_to(original)<.5)
	print("PASS start overhead from shoulder checkpoint")
	b.free()
	quit()
