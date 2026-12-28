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
	scene.run_seed = 103511
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.quality = 3
	scene.apply_detail()
	scene.hud.visible = false
	scene.notice_time = 0
	scene.truck.visible = false
	for g in scene.guards: g.body.visible = false
	for e in scene.enemies: e.body.visible = false
	var site = scene.district_sites[0][0]
	scene.view_mode = 1
	place(scene,site+Vector2(1,4.44),154,-2.17,4.05)
	scene.owned.append("Axe")
	scene.choose_weapon("Axe")
	scene.stride(scene.hero,.066,.67)
	scene.animate_player(.06,.67)
	await frame("DETAIL")
	place(scene,scene.TOWNS[3]+Vector2(5.5,12.8),141,-.7,11.2)
	await frame("PALM")
	place(scene,scene.TOWNS[0]+Vector2(-9,-1),157,-.85,12.3)
	await frame("CEDAR")
	place(scene,Vector2(0,9),fposmod(18.-scene.run_seed%240,240.),.87,9.5)
	scene.spawn(scene.player+Vector2(-2.6,-2.3))
	scene.enemies.back().body.rotation.y = -2.44
	await frame("RAIN")
	place(scene,site+Vector2(-1,1),167,-1.2,4.7)
	scene.interact()
	scene.advance_search(.56)
	scene.animate_player(.56,0)
	await frame("LOOT")
	scene.searching = null
	scene.choose_weapon("Fists")
	scene.view_mode = 0
	place(scene,scene.TOWNS[4]+Vector2(-6,15),164,-.6,10.672)
	scene.stride(scene.hero,.2,.8)
	scene.animate_player(.23,.8)
	scene.hud.visible = true
	scene.hud.queue_redraw()
	await frame("FRAME")
	quit()
