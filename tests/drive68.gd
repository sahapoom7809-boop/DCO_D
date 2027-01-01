extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://drive68.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var checks=0
	var parcels={}
	for p in w.roofs: parcels[p]=Vector2(3.22,3.22)
	for p in w.city.buildings:
		var b=w.city.buildings[p]
		parcels[p]=Vector2(b.x,b.z)+Vector2.ONE*.22
	for line in w.routes:
		for i in range(1,line.size()):
			var a=line[i-1]
			var b=line[i]
			for p in parcels:
				if p.distance_squared_to(a)>225: continue
				for t in [0.,.25,.5,.75,1.]:
					var delta=((a.lerp(b,t)-p).abs()-parcels[p]).max(Vector2.ZERO)
					if delta.length()<3.15: print("collision ",p,a,b,delta)
					assert(delta.length()>=3.15)
					checks+=1
	assert(checks>500)
	print("PASS ",checks," road clearance checks across ",w.routes.size()," roads")
	var c=w.fleet.cabin
	w.player=w.door_point(w.hero)
	assert(w.nearby_action()=="DRIVE")
	w.interact()
	assert(w.driving and c.remaining>0)
	w._physics_process(.31)
	assert(absf(c.doors[1].rotation.y)>1.)
	w._physics_process(.6)
	assert(c.riders.size()==1 and c.riders[0].visible and not w.hero.visible)
	var g=w.guards[0]
	g.hp=90
	g.in_car=true
	g.order="follow"
	c.tick(w,.1)
	assert(c.riders.size()==2 and c.riders[0].position!=c.riders[1].position)
	w.fleet.turn_wheels(w,.45)
	assert(c.root.rotation==Vector3.ZERO)
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	w.interact()
	assert(not w.driving and c.remaining>0)
	c.tick(w,.9)
	assert(w.hero.visible and c.root==null)
	for k in 4:
		w.fleet.kind=k
		if k not in w.fleet.shop.bodies: w.fleet.shop.bodies[k]=w.fleet.shop.panels(k,w.fleet.PAINT[k])
		c.build(w,[w.hero,g.body])
		assert(c.riders.size()==2)
		c.clear_all(w)
	w.fleet.kind=2
	w.hp=20
	w.kits=1
	w.use_kit()
	assert(w.hp>=80 and w.kits==0)
	w.fleet.kind=0
	w.ops.car[3]=36
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	var prev=0.
	for j in 90:
		w.hero.set_meta("travel_delta",Vector2.UP*.1)
		w.stride(w.hero,.02,1.)
		var phase=w.hero.get_meta("gait")
		assert(fposmod(phase-prev,TAU)<=TAU*.02*1.94)
		prev=phase
	print("PASS wheel, doors, driver, passenger, four cabins, rescue, cargo and gait")
	w.free()
	quit()
