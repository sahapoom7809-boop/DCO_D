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
	scene.run_seed = 10731
	scene.slot = "user://preview20.save"
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.journey.reroll(scene)
	await frame("FRAME")
	scene.journey.choose(scene,0)
	scene.quality = 1
	scene.apply_detail()
	scene.notice_time = 0
	for e in scene.enemies: e.body.queue_free()
	scene.enemies.clear()
	var pt = scene.player
	for i in 2:
		var g = scene.guards[i]
		g.joined = true
		g.order = "follow"
		g.task = "ติดตาม"
		g.p = scene.free_place(pt+Vector2(-2.1 if i==0 else 2.1,.65),g.body)
		g.body.position = scene.pos(g.p)
		g.body.rotation.y = .6+i*.59
	scene.owned.append("Bat")
	scene.choose_weapon("Bat")
	place(scene,pt,226.67,-.08,scene.camera.size)
	scene.hud.queue_redraw()
	await frame("NIGHT")
	scene.checkpoint()
	scene.journey.menu(scene,scene.read_run())
	await frame("MENU")
	scene.journey.saved = []
	scene.journey.choosing = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.slot))
	place(scene,pt,135.,-.08,scene.camera.size)
	scene.set_zoom(2.)
	await frame("WIDE")
	scene.hud.visible = false
	scene.quality = 3
	scene.apply_detail()
	scene.set_zoom(.50)
	scene.spawn(pt+Vector2.RIGHT*1.44)
	var foe = scene.enemies.back()
	foe.body.rotation.y = PI/2
	scene.begin_swing(pt.direction_to(foe.p),"Bat")
	scene.animate_player(scene.CLOSE.Bat[2]*.446,0.)
	await frame("SWING")
	quit()
