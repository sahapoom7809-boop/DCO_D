extends SceneTree

func _initialize(): call_deferred("test")

func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var c=w.fleet.cabin
	var team=w.guards.slice(0,3)
	var bodies=[w.hero]
	for j in 3:
		var g=team[j]
		g.hp=80
		g.in_car=true
		g["seat75"]=j+1
		g.body.hide()
		bodies.append(g.body)
	w.fleet.kind=0
	c.build(w,bodies)
	assert(c.doors.size()==2 and c.riders.size()==4)
	assert(c.seats[2].z>1. and c.riders[2].rotation.y*c.riders[3].rotation.y<0.)
	c.clear_all(w)
	w.player=w.door_point(w.hero)
	w.sync_car()
	for g in team:
		assert(not g.in_car and g.body.visible and w.floor_clear(g.p))
		assert(not w.occupied_by_actor(g.p,g.body))
	var node=Node3D.new()
	w.add_child(node)
	var center=w.player+Vector2(22,23)
	node.position=w.pos(center)
	node.rotation.y=PI*.5
	w.patrol.car_away=true
	w.patrol.travel_paths[0]={"truck":node}
	assert(w.inside_car(center+Vector2(1.5,0)))
	assert(w.fleet.collides(w,center,0.))
	node.position.x+=7.
	assert(not w.patrol.blocks(w,center,w.RADIUS))
	assert(w.inside_car(center+Vector2(7,0)))
	w.patrol.travel_paths.clear()
	w.patrol.car_away=false
	node.queue_free()
	var loft=w.loft.rooms.values()[0]
	w.player=loft+Vector2.LEFT*2
	w.defense.landing=loft
	assert(w.nearby_action()=="")
	w.defense.stairs(w,Vector2.LEFT)
	assert(not w.traverse.flight.is_empty())
	for j in 105: w.traverse.stair_tick(w,.02)
	assert(not w.city.upstairs(w.player))
	w.player=loft
	w.frontier.stance=1
	w.energy=80.
	for j in 30: w.travel(Vector2.RIGHT if j%2 else Vector2.LEFT,.025)
	assert(w.energy<77.)
	w.energy=8.
	w.travel(Vector2.RIGHT,.05)
	assert(w.winded and w.energy>8.)
	for j in 60: w.travel(Vector2.ZERO,.1)
	assert(not w.winded)
	for site in w.SITES:
		var edge=Vector2.ZERO
		for v in w.forts[site].outline: edge=edge.max(v.abs())
		for line in w.routes:
			for j in range(1,line.size()):
				if line[j].distance_squared_to(site)>900: continue
				var pt=Geometry2D.get_closest_point_to_segment(site,line[j-1],line[j])
				assert(((pt-site).abs()-edge).max(Vector2.ZERO).length()>=3.15)
	print("PASS 82 pickup, dismount, moving vehicle, stamina, stairs and fort clearance")
	w.free()
	quit()
