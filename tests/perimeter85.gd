extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.slot="user://perimeter85.save"
	w.auto_save=false
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	var d=w.defense
	var wire=d.wire
	for site in w.SITES:
		var rows=wire.layout(w,site)
		print(site," sections ",rows.size()," parts ",wire.price(w,site,1))
		assert(rows.size()>15 and rows.size()<96)
		for row in rows:
			for door in [w.gate(site),w.forts[site].rear]:
				assert(Geometry2D.get_closest_point_to_segment(door,row[0],row[1]).distance_to(door)>.78)
	assert(wire.minutes(w,w.SITES[3],1)>wire.minutes(w,w.SITES[0],1))
	var site=w.SITES[2]
	w.player=site
	w.establish(site)
	var c=w.construction
	w.stash.Parts=80
	var gate=w.gate(site)
	for rank in range(1,5):
		var before=w.stash.Parts
		wire.order(w)
		assert(c.job.kind==9 and c.job.total==wire.minutes(w,site,rank))
		assert(before-w.stash.Parts==wire.price(w,site,rank))
		w.checkpoint()
		assert(w.transfer.valid(w.read_run()))
		c.job.done=c.job.total
		c.tick(w,.1)
		assert(d.spikes[site]==rank and d.tier(site)==0)
		assert(wire.nearest(w,site,gate,2.)==-1 and wire.nearest(w,site,w.forts[site].rear,2.)==-1)
		for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var route=w.daily.crossing(w,dir,-4 if dir==Vector2.UP else 4)
			assert(not route.is_empty())
			var mid=route[0].lerp(route[1],.5)
			print(rank," wall ",mid-site," rate ",wire.climb_rate(w,mid))
			assert(wire.climb_rate(w,mid)<1.)
	print("PASS 12 layouts, gate clearance, costs and four upgrades")
	var pair=w.daily.crossing(w,Vector2.RIGHT,0)
	assert(w.daily.shot(w,pair[1],pair[0]))
	w.spawn(pair[0],0,0,true)
	var z=w.enemies.back()
	z.p=pair[0]
	z.cross=pair
	z.hp=100
	var at=pair[0].lerp(pair[1],.5)
	var index=wire.nearest(w,site,at,1.)
	w.ops.plan.power=true
	w.ops.outage=0.
	wire.tick(w,.3)
	assert(z.hp==98 and z.stagger>.5 and wire.live[site])
	var rate=wire.climb_rate(w,at)
	w.ops.outage=30.
	wire.tick(w,2.)
	assert(z.hp==98 and not wire.live[site] and wire.climb_rate(w,at)>rate and wire.climb_rate(w,at)<1.)
	for i in 26: wire.tick(w,2.)
	assert(wire.broken(w,site,index) and wire.climb_rate(w,at)==1.)
	assert(not wire.sections[site][index].node.visible and wire.damage[site].size()==1)
	w.enemies.clear()
	z.body.queue_free()
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.valid(state))
	var bad=state.duplicate(true)
	bad[24][23].wire85[site][0]=5
	assert(not w.transfer.valid(bad))
	print("PASS power failure, local breach and save checks")
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://perimeter85.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	w.auto_save=false
	assert(w.game_ready and w.defense.spikes[site]==4)
	wire=w.defense.wire
	assert(wire.broken(w,site,index))
	var g=w.guards[0]
	g.joined=true
	w.give_order(g,"base")
	g.p=site+Vector2(1,1)
	g.hp=100
	g.life.energy=90.
	g.life.food=90.
	g.life.preference=-1
	w.construction.upkeep.reserve=2
	w.homestead.alarm=false
	w.construction.tick(w,3.)
	assert(w.construction.job.at.distance_to(at)<2.)
	for i in 900:
		w.construction.work(w,g,.15)
		w.construction.tick(w,.15)
		if w.construction.job.is_empty(): break
	print("Repair position ",g.p," section ",at)
	assert(w.construction.job.is_empty() and g.p.distance_to(at)<4.)
	assert(not wire.damaged(site) and wire.sections[site][index].node.visible)
	print("PASS repair crew on location and saved perimeter")
	w.free()
	quit()
