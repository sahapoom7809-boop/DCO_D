extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://upkeep84.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	var site=w.SITES[2]
	w.player=site
	w.establish(site)
	w.finish_build(3)
	var c=w.construction
	var u=c.upkeep
	var gate=w.gate(site)
	w.defense.damage(w,150.)
	var panel=gate+Vector2(3,0)
	w.frontier.damage[panel]=60.
	var tech=w.guards[1]
	var other=w.guards[0]
	for g in [other,tech]:
		g.joined=true
		w.give_order(g,"base")
		g.p=gate+Vector2(-1+2*g.id,-4)
		g.body.position=w.pos(g.p)
		g.life.preference=-1
		g.hp=100
		g.life.energy=90.
		g.life.food=90.
		g.bio.job=4
	tech.bio.job=6
	tech.life.work=48.
	w.stash.Parts=3
	var parts=w.parts
	c.tick(w,3.)
	assert(c.job.is_empty() and u.reserve== -1)
	w.command.overview=true
	var touch=InputEventScreenTouch.new()
	touch.position=w.command.button(w,"upkeep").get_center()
	touch.pressed=true
	w.command.handle(w,touch)
	assert(u.reserve==2)
	w.homestead.alarm=true
	c.tick(w,3.)
	assert(c.job.is_empty() and w.stash.Parts==3)
	w.homestead.alarm=false
	w.stash.Parts=2
	c.tick(w,3.)
	assert(c.job.is_empty())
	w.begin_shift(other,3)
	other.active=true
	other.p=other.life.target
	w.command.tick(w,.1)
	assert(not w.command.batches.has(3))
	w.end_shift(other)
	w.stash.Parts=3
	c.tick(w,3.)
	assert(c.job.kind==10 and u.worker==tech.id and w.parts==parts and w.stash.Parts==2)
	print("PASS opt-in, storage reserve, alarm and worker choice")
	for i in 240:
		c.work(w,tech,.05)
		if tech.active: break
	assert(tech.active and w.homestead.inside(w,site,tech.p))
	c.tick(w,3.)
	var done=c.job.done
	assert(done>0.)
	w.homestead.alarm=true
	c.tick(w,80.)
	assert(c.job.done==done)
	w.homestead.alarm=false
	w.checkpoint()
	var saved=w.read_run()
	assert(w.transfer.valid(saved))
	var bad=saved.duplicate(true)
	bad[24][23].reserve84=99
	assert(not w.transfer.valid(bad))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://upkeep84.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	c=w.construction
	assert(w.game_ready and c.upkeep.reserve==2 and c.job.done==done)
	w.auto_save=false
	w.homestead.alarm=false
	for i in 400:
		c.tick(w,.5)
		if c.job.is_empty(): break
		for g in w.members(): c.work(w,g,.5)
	assert(c.job.is_empty() and not w.defense.needs_repair(w,site))
	assert(w.stash.Parts==2 and w.parts==parts)
	w.player=gate
	w.openings.tick(w,2.)
	assert(w.openings.entries[gate].open)
	w.player=site
	w.openings.tick(w,1.)
	assert(not w.openings.entries[gate].open)
	print("PASS repair, safe closing, save migration and single payment")
	w.free()
	quit()
