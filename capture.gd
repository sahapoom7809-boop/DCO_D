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
	var house = scene.city.wings.keys()[0]
	var dim = scene.city.buildings[house]
	var pt = house+Vector2(.3,dim.z+1.85)
	place(scene,pt,136.,-.23,15.7)
	scene.camera.position = scene.pos(house+Vector2(.95,1.35),1.63)+scene.camera.basis.z*28
	await frame("FRAME")
	place(scene,house+Vector2(.1,1.22),142.,-.41,11.1)
	scene.camera.position = scene.pos(house+Vector2(.99,0),.5)+scene.camera.basis.z*28
	await frame("INSIDE")
	var street = Vector2(0,14)
	place(scene,street,131.,-2.55,4.45)
	scene.owned.append("Hammer")
	scene.choose_weapon("Hammer")
	scene.animate_player(.016,0)
	await frame("GRIP")
	var road = scene.city.HUBS[0]+Vector2(0,10)
	for i in 4:
		var node = scene.truck if i==0 else scene.fleet.parked[i-1].node
		node.position = scene.pos(road+Vector2(-4.2+i*2.8,0))
		node.rotation.y = -2.74
	place(scene,road+Vector2(0,2.44),132.,2.6,9.)
	scene.camera.position = scene.pos(road,.73)+scene.camera.basis.z*28
	await frame("FLEET")
	scene.car_pos = road+Vector2(-4.2,0)
	scene.truck.rotation.y = -2.74
	var site = scene.SITES[2]
	scene.parts = 108
	scene.repair(site,true)
	place(scene,site,132.,0.,25.)
	scene.claim(site)
	for k in 6:
		for i in 3: scene.improve(k)
	scene.managing = true
	scene.hud.visible = true
	scene.hud.queue_redraw()
	await frame("BASE")
	scene.scan_radio()
	scene.map_open = true
	scene.hud.queue_redraw()
	await frame("RADIO")
	quit()
