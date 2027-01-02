extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://loft78.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	assert(w.loft.rooms.size()==3)
	var g=w.guards[0]
	g.joined=true
	g.order="follow"
	for site in w.loft.rooms:
		var p=w.loft.rooms[site]
		var outside=w.loft.down[p].exit
		w.player=site
		w.establish(site)
		print(w.shelters[site]," ",outside," ",w.daily.beds(w))
		assert(w.daily.beds(w)==2 and w.floor_clear(outside))
		w.player=outside
		w.follow()
		assert(w.nearby_action().contains("ชั้น 2"))
		g.order="follow"
		g.p=outside+Vector2.LEFT*2.
		g.next=g.p
		w.interact()
		for step in 105: w.traverse.stair_tick(w,.02)
		assert(w.city.room(w.player)==p and w.city.surface(w.player)==site)
		w.player=p
		w.ops.plan.power=true
		w.ops.outage=0.
		w.follow()
		assert(w.loft.lamps[p].visible)
		w.ops.outage=5.
		w.follow()
		assert(not w.loft.lamps[p].visible)
		w.ops.outage=0.
		for j in 60:
			if not w.loft.escort(w,g,.04): break
		assert(w.city.room(g.p)==p)
		w.player=p+Vector2.RIGHT*2
		w.energy=3.
		w.daily.rest(w)
		assert(w.activities.active==7)
		w.activities.tick(w,.5,false,false)
		w.activities.pose(w)
		assert(w.energy>7. and w.hero.position.distance_to(w.pos(p))<4.)
		w.activities.stop(w)
		g.p=p
		w.player=p+Vector2.LEFT*2
		if site==w.SITES[11]: break
		w.interact()
		for step in 105: w.traverse.stair_tick(w,.02)
		assert(w.player.distance_to(outside)<1.)
		w.player=outside+Vector2.LEFT*2
		for j in 60:
			if not w.loft.escort(w,g,.04): break
		assert(g.p.distance_to(outside)<1.)
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://loft78.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.city.room(w.player)==w.loft.rooms[w.camp])
	w.interact()
	for step in 105: w.traverse.stair_tick(w,.02)
	assert(w.player.distance_to(w.camp)<8.)
	print("PASS 78 dormitories, follower path, sleeping, reload and exit")
	w.free()
	quit()
