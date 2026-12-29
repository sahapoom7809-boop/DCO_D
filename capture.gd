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
	var g = scene.guards[0]
	var site = scene.district_sites[0][0]
	place(scene,site+Vector2(-.25,4.75),146,-1.49,6.2)
	g.p = scene.player+Vector2(1.6,.34)
	g.body.position = scene.pos(g.p)
	g.body.rotation.y = 1.29
	scene.journey.open(scene,g)
	await frame("TALK")
	scene.journey.answer(scene,0)

	scene.journey.close(scene)
	scene.hud.visible = false
	for n in [0,1]:
		var house = scene.district_sites[n][0]
		place(scene,house+Vector2(0,.54),114,-1.11,8.08)
		await frame("HOME" if n==0 else "FLAT")
	scene.hud.visible = true
	scene.pack = true
	for item in scene.stock.EXTRA:
		if item in scene.stock.STACK: scene.stock.counts[item] = 2
		else: scene.owned.append(item)
	scene.stock.page = 1
	scene.selection = 15
	scene.hud.queue_redraw()
	await frame("BAG")
	scene.pack = false
	quit()
