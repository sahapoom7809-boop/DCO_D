extends SceneTree

func _initialize(): call_deferred("check")

func check():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://coast64.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var coast=w.coastlands
	assert(coast.enabled and coast.radii.size()==240 and w.city.landmarks.size()==3)
	assert(absf(w.shore(-PI)-w.shore(PI))<.01)
	var start=Vector2i(w.player.round())
	for i in 3:
		var p=coast.SITES[i]
		for site in [p]+coast.HOUSES[i]:
			var entrance=site+Vector2(0,w.city.buildings[site].z-1)
			print("Path to ",site)
			assert(w.room_at(entrance)==site)
			assert(not w.grid.get_point_path(start,Vector2i(entrance)).is_empty())
		assert(w.city.title(p)==coast.NAMES[i])
		w.player=p
		w.city.target=null
		var click=w.hud.size*.5+p*w.frontier.SCALE
		w.city.mark(w,click)
		assert(w.city.target==null)
		w.driving=true
		w.outskirts.tick(w)
		assert(p not in coast.found)
		w.driving=false
		w.outskirts.tick(w)
		w.outskirts.tick(w)
		assert(coast.found.count(p)==1)
		w.city.mark(w,click)
		assert(w.city.target==p)
		var point=p+[Vector2(-5,-4),Vector2(5,-4),Vector2(5,3)][i]
		var key=["Food","Cure","Parts"][i]
		assert(w.caches[point].items.has(key))
		w.caches[point].items.clear()
		w.daily.refill(w)
		assert(w.caches[point].items.has(key))
	for p in w.crossings.ISLES:
		assert(not w.grid.get_point_path(start,Vector2i(p)).is_empty())
	w.map_open=true
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	w.map_open=false
	var market=coast.SITES[0]
	var desk=market+Vector2(-2,2)
	assert(not w.clear_at(desk) and not w.rig.blocked(w,desk,1.55))
	assert(w.rig.blocked(w,desk,1.))
	assert(w.rig.blocked(w,market+Vector2(-4,0),1.55))
	w.player=market+Vector2(-2,1)
	w.rig.yaw=0.
	w.rig.tilt=.1
	w.rig.offset=0.
	w.rig.reset()
	w.rig.place(w)
	assert(w.rig.distance>2.)
	w.player=market+Vector2(-4,1)
	w.rig.yaw=PI
	w.rig.place(w)
	assert(w.rig.distance<1.)
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.valid(state))
	var data=state[24][23]
	data.coast64.found.append(market)
	assert(not w.transfer.valid(state))
	data.erase("coast64")
	assert(w.transfer.valid(state))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://coast64.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.coastlands.found==w.coastlands.SITES)
	print("PASS 12 coastal buildings, both island bridges, discovery, loot, camera and saved landmarks")
	w.free()
	quit()
