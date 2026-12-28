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
	await frame("ORDERS")
	scene.journey.close(scene)
	scene.team_open = true
	scene.skills.shown = true
	scene.fitting.reset(scene,null)
	scene.skills.focus = 4
	scene.skills.award(scene,4,80)
	scene.hud.queue_redraw()
	await frame("STATS")
	scene.fitting.turn_view(1)
	scene.fitting.turn_view(0)
	scene.hud.queue_redraw()
	await frame("BODY")
	scene.fitting.clear()
	scene.team_open = false
	scene.hud.visible = false
	scene.camera.rotation = Vector3(0,0,0)
	scene.camera.position = scene.hero.position+Vector3(0,scene.hero.scale.y*1.645-.046,1.76)
	scene.camera.size = .49
	scene.hero.rotation.y = PI+.16
	await frame("FACE")
	var models = [scene.hero,g.body,scene.guards[2].body,scene.guards[4].body,scene.guards[5].body]
	for j in models.size():
		var person = models[j]
		person.position = scene.hero.position+Vector3((j-2)*.82,0,0)
		person.rotation.y = PI+.14
	for j in range(1,models.size()): models[j].position.x += 1.64
	scene.camera.position = scene.hero.position+Vector3(1.64,.955,3.1)
	scene.camera.size = 2.36
	await frame("LINEUP")
	for guard in scene.guards: guard.body.position = scene.pos(guard.p)
	scene.camera.rotation = Vector3(deg_to_rad(-46),scene.YAW,0)
	scene.owned.append_array(["Axe","Rifle","Pistol"])
	scene.choose_weapon("Axe")
	g.body.visible = false
	place(scene,site+Vector2(-.25,4.75),155,-.61,3.7)
	scene.stride(scene.hero,.043,.45)
	scene.animate_player(.04,.45)
	await frame("PACK")
	scene.choose_weapon("Rifle")
	place(scene,scene.TOWNS[3]+Vector2(6,12.6),151,-1.32,4.4)
	scene.aim_time = .7
	scene.animate_player(.042,0)
	await frame("GRIP")
	scene.choose_weapon("Fists")
	var base = scene.SITES[3]
	scene.parts = 50
	scene.player = scene.gate(base)+Vector2.DOWN
	scene.interact()
	scene.player = base
	scene.interact()
	for i in [0,2,1,3]: scene.improve(i)
	g.body.visible = true
	g.p = base+Vector2(-1,1)
	g.body.position = scene.pos(g.p)
	scene.give_order(g,"base")
	g.life.preference = 1
	for i in 210: scene.defend(.05)
	place(scene,base+Vector2(0,1),145,-1.5,18.8)
	await frame("ROOMS")
	quit()
