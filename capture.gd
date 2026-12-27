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
	scene.player = Vector2(-6,5.35)
	scene.hero.position = scene.pos(scene.player)
	scene.follow()
	scene.interact()
	scene.advance_search(3)
	scene.hud.queue_redraw()
	await frame("ROOM")
	scene.opened = null
	scene.player = scene.shelters.keys()[0]
	scene.parts = 4
	scene.follow()
	scene.interact()
	scene.player += Vector2(0,6)
	scene.hero.position = scene.pos(scene.player)
	scene.follow()
	scene.hud.queue_redraw()
	await frame("FRAME")
	scene.toggle_map()
	await frame("MAP")
	quit()
