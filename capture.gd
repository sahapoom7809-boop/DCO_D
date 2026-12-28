extends SceneTree

func _initialize():
	call_deferred("capture")

func frame(tag):
	for i in 3:
		await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if tag=="FRAME":
		if image.save_jpg("build/Last-Frontier.jpg",.86)!=OK: quit(1)
		return
	image.resize(960,540,Image.INTERPOLATE_LANCZOS)
	var jpeg = Marshalls.raw_to_base64(image.save_jpg_to_buffer(.83))
	for offset in range(0,jpeg.length(),3000):
		print(tag+":",jpeg.substr(offset,3000))

func capture():
	var scene = load("res://main.tscn").instantiate()
	scene.auto_save = false
	scene.run_seed = 103511
	root.add_child(scene)
	scene.set_physics_process(false)
	for enemy in scene.enemies: enemy.body.queue_free()
	scene.enemies.clear()
	scene.hud.visible = false
	scene.truck.visible = false
	scene.notice_time = 0
	for g in scene.guards: g.body.visible = false
	var shots = [Vector2(-7,-3),Vector2(-4,-4),Vector2(11,5),Vector2(8,12),Vector2(-6,15),Vector2(-7,2)]
	for i in 6:
		scene.clock = [161,132,151,158,165,146][i]
		scene.apply_light()
		scene.player = scene.TOWNS[i]+shots[i]
		scene.hero.position = scene.pos(scene.player)
		scene.hero.rotation.y = -.9
		scene.follow()
		scene.windmill.rotation.z = .49
		scene.camera.size = [13,13,15,14,13,15][i]
		await frame("REGION"+str(i))
	var p = scene.SITES[0]
	scene.parts = 25
	scene.player = scene.gate(p)+Vector2.DOWN
	scene.interact()
	scene.player = p
	scene.hero.position = scene.pos(p)
	scene.follow()
	scene.interact()
	for k in [0,1,2]: scene.improve(k)
	for i in 135: scene.defend(.05)
	scene.hud.visible = true
	scene.team_open = true
	scene.hud.queue_redraw()
	await frame("FRAME")
	quit()
