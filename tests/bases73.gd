extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://bases73.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var f=w.facilities
	assert(w.forts.size()==12)
	for p in f.SITES:
		print("Testing ",p,w.daily.capacity(w,p))
		assert(p not in w.outskirts.discovered)
		for spot in w.tenure.parking(w,p): assert(w.truck_clear(spot,0.,false))
		assert(not w.nav.get_point_path(Vector2i(w.safe_tile(w.player)),Vector2i(w.gate(p))).is_empty())
		w.player=p
		w.establish(p)
		assert(not w.ops.plan.water)
		w.parts=10
		for k in [12,13]: print(w.ops.act(w,k))
		assert(w.ops.powered() and w.ops.plan.water)
		w.player=w.gate(p)+Vector2(3,-1.1)
		assert(f.height(w)>1.)
	w.establish(f.SITES[0])
	assert(w.ops.plan.water and w.ops.plan.power)
	var d=w.doors.street.values().filter(func(e):return e.window)[0]
	for i in 4: w.doors.strike(w,d)
	assert(d.open and d.wood==0)
	w.player=w.camp
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	w.parts=1
	assert(w.doors.action(w,d,false) and d.wood==4 and w.parts==0)
	var at=d.at
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://bases73.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.forts.size()==12 and w.ops.plan.water)
	assert(w.doors.street[at].wood==0 and w.doors.street[at].open)
	w.establish(w.SITES[11])
	assert(w.ops.powered() and w.ops.plan.water)
	print("PASS 73 new bases, travel, parking, steps, windows, power and water")
	w.free()
	quit()
