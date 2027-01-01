extends SceneTree
func _initialize(): call_deferred("run")
func frame(tag):
	for i in 3: await RenderingServer.frame_post_draw
	var shot=root.get_texture().get_image()
	assert(shot.save_png(OS.get_environment("LF_IMAGE")+tag+".png")==OK)
	print("Captured ",tag)
func run():
	var w=load("res://main.tscn").instantiate()
	w.run_seed=76
	w.auto_save=false
	root.add_child(w)
	w.set_physics_process(false)
	if w.journey.has_method("scout"): w.journey.scout(w)
	w.journey.choose(w,0)
	w.quality=2
	w.apply_detail()
	w.clock=110.
	w.apply_light()
	w.hud.visible=false
	w.hero.rotation.y=.12
	w.rig.yaw=.12
	w.shoulder=true
	w.follow()
	w.animate_player(.01,0.)
	print("position ",w.player," hero ",w.hero.position)
	await frame("shoulder")
	w.shoulder=false
	w.follow()
	w.camera.size=6.
	await frame("overhead")
	var pos=w.hero.position
	w.camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	w.camera.fov=40.
	w.camera.position=pos+Vector3(-.8,1.28,-2.90)
	w.camera.look_at(pos+Vector3(0,.92,0))
	await frame("front")
	w.camera.position=pos+Vector3(-.19,1.63,-.69)
	w.camera.look_at(pos+Vector3(0,1.565*w.hero.scale.y,0))
	await frame("portrait")
	print("PASS in-game cameras")
	w.free()
	quit()
