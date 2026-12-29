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
	scene.run_seed = 10732
	root.add_child(scene)
	scene.set_physics_process(false)
	await frame("FRAME")
	scene.journey.choose(scene,1)
	scene.quality = 3
	scene.apply_detail()
	scene.notice_time = 0
	scene.truck.visible = false
	for e in scene.enemies: e.body.queue_free()
	scene.enemies.clear()
	scene.hud.visible = false
	var center = scene.city.HUBS[0]
	var hospital = center+Vector2(-10,20)
	var market = center+Vector2(10,0)
	var villa = center+Vector2(-30,-20)
	for tag in ["CITY","WARD","MARKET","HOUSE","SECOND"]:
		match tag:
			"CITY":
				place(scene,center+Vector2(0,9),145,.0,48.)
			"WARD":
				place(scene,hospital+Vector2(0,7.75),139,.21,17.9)
				scene.camera.position = scene.pos(hospital,3.2)+scene.camera.basis.z*28
			"MARKET":
				place(scene,market+Vector2(.08,1),149,1.24,14.)
			"HOUSE":
				place(scene,villa+Vector2(0,6),138,0,13.9)
				scene.camera.position = scene.pos(villa,2.3)+scene.camera.basis.z*28
			"SECOND":
				place(scene,scene.city.buildings[villa].floors[1]+Vector2(0,1),138,.21,11.3)
		await frame(tag)
	scene.hud.visible = true
	place(scene,hospital+Vector2(0,8),139,.21,17.9)
	scene.map_open = true
	scene.hud.queue_redraw()
	await frame("MAP")
	scene.map_open = false
	scene.pack = true
	for k in ["Rifle","Axe","Revolver"]:
		scene.owned.append(k)
		scene.choose_weapon(k)
		scene.armory.inspect(scene,k)
		scene.hud.queue_redraw()
		await frame("GUN" if k=="Rifle" else "BLADE" if k=="Axe" else "WHEEL")
	quit()
