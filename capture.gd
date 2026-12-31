extends SceneTree

func _initialize():
	call_deferred("capture")

func frame(tag):
	for i in 3: await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if tag=="FRAME":
		if image.save_jpg("build/Last-Frontier.jpg",.92)!=OK: quit(1)
		return
	var jpeg = Marshalls.raw_to_base64(image.save_jpg_to_buffer(.91))
	for offset in range(0,jpeg.length(),3000):
		print(tag+":",jpeg.substr(offset,3000))

func place(scene,pt,time,dir,zoom):
	scene.clock = time
	scene.player = pt
	scene.hero.position = scene.pos(pt)
	scene.hero.rotation.y = dir
	scene.follow()
	scene.camera.size = zoom
	scene.apply_light()

func capture():
	var scene = load("res://main.tscn").instantiate()
	scene.auto_save = false
	scene.run_seed = 76
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.journey.choose(scene,0)
	scene.quality = 2
	scene.apply_detail()
	scene.notice_time = 0
	scene.hud.visible = false
	for e in scene.enemies: e.body.queue_free()
	scene.enemies.clear()
	var a = scene.city.avenues
	var school = scene.rescue.site(scene,0)
	var diner = scene.rescue.site(scene,2)
	var camp = a.camps[0]
	place(scene,camp+Vector2(-.31,7.43),137.,.14,11.)
	scene.townsfolk.tick(scene,.04)
	scene.kits = 1
	scene.journey.open(scene,scene.townsfolk.people[0])
	scene.journey.answer(scene,0)
	scene.journey.answer(scene,4)
	scene.journey.close(scene)
	var g = scene.rescue.survivor(scene)
	assert(g.title=="เคซีย์")
	place(scene,school+Vector2(1.29,8.75),139.,-.75,14.4)
	scene.camera.rotation = Vector3(-.57,.37,0.)
	scene.camera.position = scene.pos(school+Vector2(0,3.),1.4)+scene.camera.basis.z*28.
	await frame("SCHOOL")
	for row in [[diner,"DINER"],[school,"FRAME"]]:
		var site = row[0]
		place(scene,site+Vector2(.05,2.22),130.,-2.6,10.2)
		scene.camera.rotation = Vector3(-.92,.41,0.)
		scene.camera.position = scene.pos(site,.52)+scene.camera.basis.z*28.
		g.body.rotation.y = 2.46
		await frame(row[1])
	scene.hud.visible = true
	scene.notice_time = 0.
	scene.journey.open(scene,g)
	await frame("MEET")
	scene.journey.answer(scene,0)
	scene.toggle_map()
	await frame("MAP")
	scene.toggle_map()
	place(scene,scene.rescue.gate(scene,0)+Vector2(1.52,1.4),123.,.6,10.)
	g.p = scene.rescue.gate(scene,0)+Vector2(.51,.32)
	g.body.position = scene.pos(g.p)
	scene.journey.open(scene,g)
	await frame("RETURN")
	scene.journey.answer(scene,0)
	scene.journey.close(scene)
	assert(g.joined)
	var base = scene.SITES[0]
	scene.repair(base,true)
	place(scene,base,130.,PI,12.)
	scene.homestead.prepare(scene,base)
	for foe in scene.enemies.duplicate():
		if scene.homestead.inside(scene,base,foe.p):
			foe.body.queue_free()
			scene.enemies.erase(foe)
	scene.establish(base)
	scene.parts = 10
	scene.construction.start(scene,6,base,scene.gate(base),3,240)
	var guard = scene.guards[5]
	guard.p = scene.gate(base)+Vector2(-1,-2)
	guard.life.energy = 90.
	guard.hp = 100
	scene.give_order(guard,"base")
	for i in 80:
		scene.defend(.04)
		if guard.active: break
	scene.construction.tick(scene,9.)
	scene.notice_time = 0.
	scene.camera.rotation = Vector3(-.52,.49,0.)
	scene.camera.position = scene.pos(scene.gate(base),1.7)+scene.camera.basis.z*28.
	scene.hud.queue_redraw()
	await frame("WORK")
	scene.construction.tick(scene,360.)
	for i in 200:
		scene.defend(.04)
		if guard.active and guard.get("tower",false): break
	scene.hud.visible = false
	scene.camera.size = 9.5
	await frame("TOWER")
	scene.slot = "user://preview25.save"
	scene.checkpoint()
	scene.waiting = true
	var key = InputEventKey.new()
	key.keycode = KEY_B
	key.pressed = true
	scene._input(key)
	var copied = scene.transfer.decode(DisplayServer.clipboard_get())
	if copied.is_empty() or copied!=scene.read_run():
		push_error("Test clipboard transfer failed")
		quit(1)
		return
	print("Clipboard save restored successfully")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.slot))
	quit()
