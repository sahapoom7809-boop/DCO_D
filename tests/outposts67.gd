extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://out67.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	w.player=w.SITES[2]
	w.establish(w.player)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	var o=w.ops.outposts
	var targets={}
	for p in w.city.buildings:
		if o.item(w,p)!=null and p not in w.tenure.nests: targets[o.item(w,p)]=p
	print(targets)
	assert(targets.size()==4)
	w.tenure.influence=500
	w.stash={"Parts":12}
	for key in targets:
		var p=targets[key]
		w.player=p
		assert(o.here(w)==p)
		w.enemies.append({"p":p})
		w.ops.act(w,15)
		assert(p not in o.sites)
		w.enemies.clear()
		print(w.ops.act(w,15))
		assert(p in o.sites)
		w.ops.act(w,15)
		assert(w.daily.buffer(w,p))
		w.spawn(p)
		assert(w.enemies.is_empty())
	assert(w.tenure.influence==100 and w.stash.is_empty())
	o.pay(w)
	assert(w.stash.is_empty())
	w.clock=0.
	w.defense.tick(w,.1)
	o.pay(w)
	assert(w.stash.Food==3 and w.stash.Medkit==1 and w.stash["Rifle rounds"]==12 and o.fuel==45)
	w.player=targets.fuel
	var old=w.car_pos
	w.car_pos=w.player
	w.ops.car[0]=60.
	w.ops.act(w,0)
	assert(w.ops.car[0]==100. and o.fuel==5)
	w.car_pos=old
	w.player=w.camp
	w.checkpoint()
	var run=w.transfer.decode(w.transfer.encode(w.read_run()))
	assert(not run.is_empty())
	w.map_open=true
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	run[24][23].ops[0].outposts67[2]=101
	assert(not w.transfer.valid(run))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://out67.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	o=w.ops.outposts
	assert(w.game_ready and o.sites.size()==4 and o.fuel==5)
	var snapshot=w.ops.save(w)
	o.sites.clear()
	w.ops.restore(w,snapshot)
	assert(o.sites.size()==4 and o.fuel==5)
	o.pay(w)
	assert(o.fuel==5)
	snapshot[0].erase("outposts67")
	w.ops.restore(w,snapshot)
	assert(o.sites.is_empty() and o.fuel==0)
	print("PASS outposts, protection, supply, fuel, saves and legacy defaults")
	w.free()
	quit()
