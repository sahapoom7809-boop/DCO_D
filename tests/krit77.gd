extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var w=load("res://main.tscn").instantiate()
	w.run_seed=76
	w.auto_save=false
	w.slot="user://field_krit.save"
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.scout(w)
	w.journey.choose(w,0)
	var r=w.hero.get_node("KritRig")
	assert(w.people[0].scout77 and r.tree.active)
	for i in 4:
		assert(r.select_level(i))
		assert(r.skeleton.get_bone_count()==17)
		var triangles=0
		for m in r.skeleton.find_children("*","MeshInstance3D",true,false):
			triangles+=m.mesh.get_faces().size()/3
		print("LOD ",i," triangles ",triangles)
		assert(triangles>=[15000,5000,1000,300][i] and triangles<=[25000,10000,3000,800][i])
		for j in 15:
			w.hero.set_meta("travel_delta",Vector2(0,-.05))
			w.stride(w.hero,.033,.86)
			w.combat_pose(w.hero,j>8,.033)
			r.update_pose()
			for k in r.skeleton.get_bone_count(): assert(r.skeleton.get_bone_global_pose(k).is_finite())
	r.select_level(0)
	w.checkpoint()
	var data=w.read_run()
	assert(w.transfer.valid(data) and data[24][19].scout77)
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://field_krit.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.hero.has_node("KritRig"))
	print("PASS Krit selection, pose, budgets and reload")
	w.free()
	quit()
