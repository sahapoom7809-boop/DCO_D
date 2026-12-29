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
	var street = Vector2(0,14)
	var road = scene.city.HUBS[0]+Vector2(0,10)
	road.x += 1.75
	for i in 4:
		var node = scene.truck if i==0 else scene.fleet.parked[i-1].node
		node.position = scene.pos(road+Vector2(-4.2+i*2.8,0))
		node.rotation.y = -2.97
	place(scene,road+Vector2(0,2.34),127.,-2.71,7.28)
	scene.camera.rotation.x = -.651
	scene.camera.position = scene.pos(road,.85)+scene.camera.basis.z*28
	await frame("FRAME")
	place(scene,street,131.,-2.54,2.97)
	scene.camera.rotation.x = -.335
	scene.camera.position = scene.pos(street,.92)+scene.camera.basis.z*28
	scene.owned.append("Hammer")
	scene.choose_weapon("Hammer")
	scene.animate_player(.016,0)
	await frame("GRIP")
	scene.hp = 26
	scene.motion.soil(scene.hero,26,100)
	scene.stride(scene.hero,.087,.78)
	scene.begin_swing(Vector2(.39,.92),"Hammer")
	scene.animate_player(.155,0.)
	await frame("STRIKE")
	scene.animate_player(.6,0.)
	scene.hp = 100
	scene.motion.soil(scene.hero,100,100)
	scene.camera.rotation.x = deg_to_rad(-46)
	scene.car_pos = street
	scene.driving = true
	scene.truck.rotation.y = PI
	scene.sync_car()
	place(scene,street,191.,0.,8.5)
	scene.camera.position = scene.pos(street+Vector2(0,2.52),.5)+scene.camera.basis.z*28
	await frame("RAIN")
	scene.driving = false
	scene.sync_car()
	scene.slot = "user://preview22.save"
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
	scene.hud.visible = true
	scene.hud.queue_redraw()
	await frame("BACKUP")
	quit()
