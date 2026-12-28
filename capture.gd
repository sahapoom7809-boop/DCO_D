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
	for g in scene.guards:
		g.body.visible = false
	scene.clock = 151
	scene.apply_light()
	scene.player = Vector2(-4.6,10.92)
	scene.hero.position = scene.pos(scene.player)
	scene.hero.rotation.y = -2.43
	scene.stride(scene.hero,.16,.88)
	scene.animate_player(.2,.88)
	scene.view_mode = 1
	scene.follow()
	scene.hud.queue_redraw()
	await frame("ROOM")
	for location in [Vector2(18,4),Vector2(-8,7),Vector2(4,7),Vector2(-14,-8)]:
		scene.player = location
		scene.follow()
		scene.interact()
		scene.advance_search(4)
		scene.take(-1)
	scene.player = Vector2(-4.6,10.92)
	scene.hero.position = scene.pos(scene.player)
	scene.follow()
	scene.notice_time = 0
	scene.stride(scene.hero,0,0)
	scene.spawn(scene.player+Vector2(1.44,.25))
	scene.spawn(scene.player+Vector2(3.1,-.52))
	for e in scene.enemies: e.body.rotation.y = 1.35
	scene.choose_weapon("Bat")
	scene.fire(Vector2(1,.14))
	scene.animate_player(.306,0)
	scene.hud.queue_redraw()
	await frame("FRAME")
	scene.animate_player(.6,0)
	scene.toggle_pack()
	scene.selection = scene.pockets.find("Bat")
	await frame("MAP")
	quit()
