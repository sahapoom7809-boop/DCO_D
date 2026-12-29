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
	var diner = a.stops[0]
	var station = a.stops[1]
	var camp = a.camps[0]
	for row in [[diner,"FRAME",14.2],[station,"PUMPS",14.5],[camp,"CAMP",17.4]]:
		var site = row[0]
		place(scene,site+Vector2(1.29,8.75),141.,-.75,row[2])
		scene.camera.rotation = Vector3(-.57,.37,0.)
		scene.camera.position = scene.pos(site+Vector2(0,3.),1.4)+scene.camera.basis.z*28.
		await frame(row[1])
	place(scene,diner+Vector2(1.43,1.04),128.,1.23,10.8)
	scene.camera.rotation = Vector3(-.89,.38,0.)
	scene.camera.position = scene.pos(diner,.34)+scene.camera.basis.z*28.
	await frame("INSIDE")
	place(scene,camp+Vector2(-.31,7.43),137.,.14,11.)
	scene.camera.rotation = Vector3(deg_to_rad(-46),.51,0.)
	scene.follow()
	scene.townsfolk.tick(scene,.04)
	scene.hud.visible = true
	scene.journey.open(scene,scene.townsfolk.people[0])
	await frame("MEET")
	scene.journey.close(scene)
	scene.toggle_map()
	await frame("MAP")
	scene.toggle_map()
	scene.slot = "user://preview23.save"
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
