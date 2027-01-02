extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://motor75.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var f=w.fleet
	var m=f.motor
	var locations=[w.car_pos]
	var seen={}
	var quadrants=[0,0,0,0]
	var minimum=INF
	for i in f.parked.size():
		var c=f.parked[i]
		if c.has("owner"): continue
		seen[c.kind]=true
		quadrants[int(c.p.x>0)+2*int(c.p.y>0)]+=1
		for point in locations: minimum=minf(minimum,c.p.distance_to(point))
		locations.append(c.p)
		assert(m.accessible(w,c.p,c.yaw,i))
	assert(minimum>=m.GAP and seen.size()==7 and locations.size()==29 and quadrants.min()>=3)
	print("PASS distribution ",quadrants," nearest ",minimum)
	var other=f.parked[6]
	w.player=other.p+Vector2(1.43,-.22).rotated(-other.yaw)
	w.parts=12
	var ops=w.ops
	print(ops.act(w,22))
	assert(f.kind==7 and ops.car[9] and w.truck.has_node("Guard75"))
	assert("25" in ops.act(w,23) and ops.car[0]==45.)
	f.damage(w,20,"impact")
	assert(ops.car[6]==78 and ops.car[7]==100 and ops.car[8]==89)
	f.damage(w,5)
	assert(ops.car[7]==85 and ops.car[8]==79)
	w.stock.counts.ToolKit=1
	print(ops.act(w,3))
	assert(not m.needs(ops.car))
	for j in 48:
		w.meals=1
		ops.act(w,4)
	assert(ops.car[3]==48)
	var slot=f.parked[4]
	w.player=slot.p+Vector2(1.43,-.22).rotated(-slot.yaw)
	print(ops.act(w,24))
	assert(f.kind==5 and ops.car[0]==95. and ops.plan.can75==0.)
	var g=w.guards[0]
	g.p=w.car_pos+Vector2(-1.43,-1.65).rotated(-w.truck.rotation.y)
	g.order="follow"
	g.hp=100
	g.joined=true
	w.player=w.car_pos
	w.driving=true
	w.sync_car()
	assert(not g.in_car)
	for j in 45:
		if not g.in_car: m.board(w,g,.03)
	assert(g.in_car)
	f.cabin.tick(w,.05)
	assert(f.cabin.riders.size()==2 and f.cabin.doors.size()==4)
	for j in [1,2]:
		var friend=w.guards[j]
		friend.order="follow"
		friend.hp=100
		friend.joined=true
		friend.p=w.car_pos+Vector2(1.43 if j==1 else -1.43,.61).rotated(-w.truck.rotation.y)
		assert(m.board(w,friend,.03) and friend.in_car)
		f.cabin.tick(w,.05)
		assert(friend.seat75==j+1 and f.cabin.riders.size()==j+2)
	assert(not f.cabin.free_seat(w))
	w.driving=false
	w.player=f.cabin.driver_point(w)
	w.sync_car()
	f.cabin.tick(w,.1)
	print("PASS boarding, components, repairs, fuel and cargo")
	w.checkpoint()
	var saved=w.read_run()
	assert(w.transfer.valid(saved))
	var positions=f.parked.map(func(c):return c.p)
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://motor75.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.fleet.kind==5 and w.ops.car[0]==95.)
	assert(w.fleet.parked.map(func(c):return c.p)==positions)
	assert(w.fleet.parked[4].cargo[9] and w.fleet.parked[4].node.has_node("Guard75"))
	print("PASS 75 position, bumper and cargo continuity")
	w.free()
	quit()
