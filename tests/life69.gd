extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://life69.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	for site in w.SITES:
		w.repair(site,true)
		var fort=w.forts[site]
		var exit=fort.rear
		for offset in [-1,0,1]:
			var pos=exit+Vector2(0,offset)
			assert(w.clear_at(pos)==(offset!=0))
		assert(w.openings.flip(w,w.openings.entries[exit],true))
		assert(w.clear_at(exit))
		assert(w.openings.flip(w,w.openings.entries[exit],true))
		assert(not w.clear_at(exit))
		for door in fort.doors: assert(door in w.openings.entries)
	print("PASS six rear exits and interior doors")
	var site=w.SITES[2]
	w.player=site
	w.establish(site)
	w.daily.refresh(w)
	var safe=w.gate(site)+Vector2.DOWN*2.
	w.spawn(safe)
	assert(w.enemies.is_empty())
	w.spawn(safe,-1,-1,true)
	w.defense.tick(w,.35)
	assert(not w.enemies.is_empty())
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	print("PASS protected spawn and walk-in survival")
	for k in [0,2,3,5]: w.finish_build(k)
	w.energy=4.
	w.player=w.pad_at(site,2)+Vector2.DOWN
	w.daily.rest(w)
	assert(w.activities.active==7)
	w.activities.tick(w,.3,false,false)
	w.activities.pose(w)
	assert(w.energy>4 and absf(w.hero.rotation.x)>1.)
	w.activities.stop(w)
	assert(w.hero.get_node("Contact").visible)
	w.player=w.pad_at(site,3)+Vector2.DOWN*2.6
	w.command.batches[3]=150.
	assert(3 not in w.activities.options(w))
	w.player=w.pad_at(site,3)+Vector2.DOWN
	assert(3 in w.activities.options(w))
	w.activities.start(w,3)
	assert(w.command.speed(w,3)>0)
	w.activities.stop(w)
	print("PASS rest on bed and bench gate")
	w.managing=true
	w.command.overview=true
	w.command.selected=5
	for key in ["intel","checkin"]:
		var tap=InputEventScreenTouch.new()
		tap.pressed=true
		tap.position=w.command.button(w,key).get_center()
		w.command.handle(w,tap)
		assert(w.command.note!="")
	w.managing=false
	var g=w.guards[0]
	g.joined=true
	g.hp=100
	g.order="base"
	g.p=site
	g.body.position=w.pos(site)
	w.player=site+Vector2.RIGHT
	w.car_pos=w.tenure.parking(w,w.camp)[0]
	w.truck.position=w.pos(w.car_pos)
	w.refresh_vehicle()
	w.ops.car[0]=0.
	w.truck.rotation.y=0.
	w.player=w.car_pos+Vector2(-1.48,0)
	w.hero.position=w.pos(w.player)
	assert(not w.fleet.cabin.approach_car(w))
	assert(not w.fleet.cabin.approach.is_empty())
	for j in 160:
		if w.fleet.cabin.approach.is_empty(): break
		w.fleet.cabin.walk_in(w,.03)
	assert(w.driving and w.fleet.cabin.side==1)
	w.fleet.cabin.tick(w,1.)
	w.interact()
	w.fleet.cabin.tick(w,1.)
	assert(not w.driving)
	print("PASS walk around to driver door")
	w.ops.car[0]=100.
	print(w.patrol.launch(w,[0],1,true,0,false))
	assert(g.life.has("trip"))
	w.patrol.tick(w,g,5.)
	assert(0 in w.patrol.travel_paths and w.patrol.travel_paths[0].truck.visible)
	w.patrol.recall(w,g.life.trip)
	w.patrol.tick(w,g,100.)
	assert(not w.patrol.car_away)
	print(w.patrol.launch(w,[0],0,false,1,false))
	w.patrol.tick(w,g,8.)
	assert(g.body.visible and g.p.distance_to(site)>1.)
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	print("PASS radio, refueled dispatch and visible expedition")
	w.free()
	quit()
