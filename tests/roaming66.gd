extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://roam66.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var r=w.outbreak.roaming
	r.create(w)
	assert(r.groups.is_empty())
	w.defense.day=2
	w.player=w.HOME
	r.create(w)
	assert(r.groups.size()==1)
	var g=r.groups[0]
	var start=g.p
	var goal=g.next
	for j in 290: r.tick(w,1.)
	assert(g.next!=goal and g.p.distance_to(start)>100.)
	print("PASS day one quiet and persistent district migration")
	w.defense.day=6
	r.create(w)
	assert(r.groups.size()==2)
	var total=g.count+r.groups[1].count
	r.groups[1].p=g.p+Vector2(3,0)
	var source=g.p+Vector2.RIGHT*40
	w.senses.noise(w,source,6.)
	assert(g.time==0.)
	w.senses.noise(w,source,25.)
	assert(g.noise==source and g.time>0)
	r.tick(w,1.)
	assert(r.groups.size()==1 and g.count==total)
	print("PASS noise threshold and merge")
	g.p=Vector2(0,-160)
	g.time=0.
	w.player=Vector2(0,-130)
	r.tick(w,.6)
	assert(g.members.size()>=2)
	g.members[0].hp=1
	var before=g.count
	var victim=g.members.back()
	w.enemies.erase(victim)
	victim.body.queue_free()
	r.tick(w,.6)
	assert(g.count==before-1)
	w.map_open=true
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	w.map_open=false
	w.checkpoint()
	var save=w.transfer.decode(w.transfer.encode(w.read_run()))
	assert(not save.is_empty())
	var data=save[24][23].groups66
	assert(data[0][5].size()==before-1)
	data[0][5][0]=999
	assert(not w.transfer.valid(save))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://roam66.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	w.auto_save=false
	r=w.outbreak.roaming
	assert(w.game_ready and r.groups.size()==1 and r.groups[0].members.size()==before-1)
	g=r.groups[0]
	w.player=w.SITES[2]
	r.tick(w,1.)
	assert(g.members.is_empty() and g.count==before-1)
	assert(g.reserve.any(func(a):return a.size()==3 and a[2]==1))
	assert(w.transfer.valid(w.read_run()))
	print("PASS encounter, map, death count, reload and distant simulation")
	w.establish(w.player)
	g.p=w.camp+Vector2.RIGHT*42.
	g.time=0.
	r.hear(w,w.camp,30.)
	assert(g.time==0.)
	var extra=mini(4,g.count)
	w.defense.day=15
	w.defense.raid(w)
	assert(w.defense.horde.size()>12 and g.count==before-1-extra)
	assert(w.defense.horde.any(func(e):return e.has("cross")))
	w.checkpoint()
	assert(not w.transfer.decode(w.transfer.encode(w.read_run())).is_empty())
	print("PASS safe zone and shared raid count")
	w.free()
	quit()
