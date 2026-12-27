extends SceneTree

func _initialize():
	call_deferred("capture")

func capture():
	var scene = load("res://main.tscn").instantiate()
	scene.auto_save = false
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.defend(.51)
	for frame in 5:
		await RenderingServer.frame_post_draw
	var shot = root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	if shot.save_jpg("build/Last-Frontier.jpg",.89)!=OK:
		quit(1)
		return
	scene.player = Vector2(-6,5.35)
	scene.hero.position = scene.pos(scene.player)
	scene.follow()
	scene.defend(.21)
	scene.interact()
	scene.advance_search(3)
	scene.hud.queue_redraw()
	for frame in 5:
		await RenderingServer.frame_post_draw
	var indoor = root.get_texture().get_image()
	indoor.convert(Image.FORMAT_RGB8)
	var jpeg = Marshalls.raw_to_base64(indoor.save_jpg_to_buffer(.87))
	for offset in range(0,jpeg.length(),3000):
		print("ROOM:",jpeg.substr(offset,3000))
	quit()
