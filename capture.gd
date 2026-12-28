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
	scene.player = Vector2(-18,7)
	scene.hero.position = scene.pos(scene.player)
	scene.follow()
	scene.parts = 7
	scene.kits = 3
	scene.unlocked = true
	scene.gear.Vest = 1
	scene.activate_slot(9)
	scene.interact()
	scene.advance_search(3)
	scene.selection = 16
	scene.hud.queue_redraw()
	await frame("ROOM")
	scene.opened = null
	var p = scene.SITES[2]
	scene.player = scene.gate(p)+Vector2.DOWN
	scene.hero.position = scene.pos(scene.player)
	scene.parts = 40
	scene.follow()
	scene.hud.queue_redraw()
	scene.interact()
	scene.player = p
	scene.hero.position = scene.pos(scene.player)
	scene.follow()
	scene.interact()
	for k in [0,2,1,5,3,4,0,1,2,2]: scene.improve(k)
	scene.notice_time = 0
	scene.camera.size = 24
	scene.hud.queue_redraw()
	await frame("FRAME")
	scene.interact()
	await frame("MAP")
	quit()
