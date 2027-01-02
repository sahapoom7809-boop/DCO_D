extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://growth79.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var s=w.skills
	var c=preload("res://character79.gd")
	for roll in 997:
		var b={"roll":roll,"face":roll%24,"perk":roll%6,"job":roll%10,"keen":roll%5,"weak":(roll+1)%5}
		c.reconcile(b,true)
		assert(b.keen!=b.weak and b.weak!=[2,1,3,3,0,2][b.perk])
		assert(not (c.nature(b)==0 and b.weak==1))
		assert(not (5 in c.traits(b) and 6 in c.traits(b)))
	w.player=w.SITES[2]
	w.establish(w.player)
	var g=w.guards[0]
	g.joined=true
	g.order="base"
	g.p=w.camp+Vector2.RIGHT
	g.hp=100
	g.life.job=-1
	w.selected="Pistol"
	w.xp[0]=0.
	var delay=w.reload_seconds()
	w.xp[0]=32.
	assert(is_equal_approx(w.reload_seconds(),delay*.8))
	var b=w.people[0]
	for job in 10:
		g.bio.job=job
		b.job=job
		w.xp[4]=32.
		g.life.work=0.
		var k=s.JOB_OUTPUT[job]
		assert(s.expertise(w,k)>s.expertise(w,k,g) and s.expertise(w,k,g)>0.)
		assert(s.expertise(w,(k+1)%6,g)==0.)
	print("PASS ten careers, worker-specific speed and consistent traits")
	w.xp[4]=0.
	for i in 700: s.work(w,1,2)
	assert(s.branches[4] in [1,2] and w.xp[4]==56 and s.mastery[4]>0.)
	var door=w.openings.entries[w.gate(w.camp)]
	assert(w.openings.flip(w,door,true))
	assert(absf(door.node.rotation.y)>1.5 and door.node.scale.x>.99)
	var homes=[]
	for site in w.outskirts.streets:
		var house=w.city.buildings[site]
		if house.kind not in [0,2] or house.height!=2: continue
		homes.append(house.kind)
		var at=site+Vector2(house.x-1,house.z-2)
		w.player=at+Vector2.LEFT
		assert(w.floor_clear(w.player))
		w.interact()
		assert(not w.traverse.flight.is_empty())
		for j in 33: w.traverse.stair_tick(w,.02)
		assert(w.traverse.rise>.4)
		for j in 30: w.traverse.stair_tick(w,.02)
		assert(w.city.room(w.player)==house.floors[1])
		w.interact()
		for j in 60: w.traverse.stair_tick(w,.02)
		assert(w.city.room(w.player)==site)
	print("Homes ",homes)
	assert(0 in homes and 2 in homes)
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	print("PASS professional mastery, hinges and two-storey variants")
	w.free()
	quit()
