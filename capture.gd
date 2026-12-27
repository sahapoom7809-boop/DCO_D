extends SceneTree

func _initialize():
	call_deferred("capture")

func capture():
	var scene = load("res://main.tscn").instantiate()
	scene.auto_save = false
	root.add_child(scene)
	scene.set_physics_process(false)
	for frame in 5:
		await RenderingServer.frame_post_draw
	var shot = root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	if shot.save_jpg("build/Last-Frontier.jpg",.89)!=OK:
		quit(1)
	else:
		quit()
