extends SceneTree

func _initialize():
	call_deferred("capture")

func frame(tag):
	for i in 4:
		await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if tag=="FRAME":
		if image.save_jpg("build/Last-Frontier.jpg",.85)!=OK: quit(1)
		return
	var jpeg = Marshalls.raw_to_base64(image.save_jpg_to_buffer(.81))
	for offset in range(0,jpeg.length(),3000):
		print(tag+":",jpeg.substr(offset,3000))

func capture():
	var scene = load("res://main.tscn").instantiate()
	scene.auto_save = false
	root.add_child(scene)
	scene.set_physics_process(false)
	for enemy in scene.enemies: enemy.body.queue_free()
	scene.enemies.clear()
	var p = scene.SITES[0]
	scene.player = scene.gate(p)+Vector2.DOWN
	scene.parts = 28
	scene.interact()
	scene.player = p+Vector2(0,1)
	scene.hero.position = scene.pos(scene.player)
	scene.follow()
	scene.interact()
	for k in [0,1,2,1]: scene.improve(k)
	for i in 112: scene.defend(.05)
	scene.notice_time = 0
	scene.camera.size = 11.6
	scene.hud.queue_redraw()
	await frame("FRAME")
	scene.camera.position = scene.pos(scene.guards[4].p,.69)+scene.camera.basis.z*28
	scene.camera.size = 5.8
	scene.hud.queue_redraw()
	await frame("ROOM")
	scene.team_open = true
	scene.hud.queue_redraw()
	await frame("MAP")
	quit()
