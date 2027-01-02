extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://community77.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var t=w.traverse
	assert(t.decks.size()==3*w.SITES.size())
	for d in t.decks:
		w.player=d.panel-d.axis*2.98
		t.start(w)
		for j in 60:
			if not t.route.is_empty(): t.advance(w,.02)
		print(d.panel," ",d.axis," ",t.elevation(w))
		assert(t.elevation(w)>(3. if d.high else 1.3))
		t.start(w)
		for j in 60:
			if not t.route.is_empty(): t.advance(w,.02)
		assert(t.elevation(w)==0.)
	for site in w.SITES:
		var f=w.forts[site]
		for at in f.doors+[f.rear,w.gate(site)]:
			assert(not w.openings.entries[at].open and not w.clear_at(at))
		for run in f.runs77:
			for j in int(run[0].distance_to(run[1]))+1:
				var at=site+run[0].move_toward(run[1],j)
				assert(at in f.doors or at in f.dividers)
	print("PASS 36 side and rear climbs, continuous walls, closed doors")
	w.player=w.SITES[6]
	w.establish(w.player)
	var g=w.guards[0]
	g.joined=true
	g.hp=90
	g.p=w.camp+Vector2.RIGHT
	g.order="base"
	var rookie=w.skills.accuracy(w,g,9.)
	g.life.shots=56
	assert(w.skills.accuracy(w,g,9.)>rookie)
	w.car_pos=w.tenure.parking(w,w.camp)[1]
	w.truck.position=w.pos(w.car_pos)
	w.truck.rotation.y=0.
	w.refresh_vehicle()
	w.ops.car[0]=100.
	w.patrol.launch(w,[0],1,true,-1,false)
	assert(w.patrol.away())
	var c=w.fleet.parked[4]
	w.player=c.p+Vector2(1.38,-.09).rotated(-c.yaw)
	assert(w.fleet.nearest(w)==4)
	w.interact()
	assert(w.driving and w.patrol.away(4) and not w.patrol.away())
	var tank=w.ops.car[0]
	var dest=w.car_pos
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://community77.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.patrol.away(4))
	g=w.guards[0]
	w.patrol.tick(w,g,500.)
	assert(w.car_pos==dest and w.ops.car[0]==tank and not w.patrol.car_away)
	assert(not g.in_car and not g.life.has("trip") and g.body.visible)
	assert(w.fleet.parked[4].node.visible and g.p.distance_to(w.fleet.parked[4].p)<5.)
	print("PASS player car independent of supply run across load and dismount")
	w.free()
	quit()
