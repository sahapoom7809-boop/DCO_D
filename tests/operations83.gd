extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	var site=w.SITES[2]
	w.player=site
	w.establish(site)
	w.supply.automatic=false
	w.finish_build(3)
	var g=w.guards[0]
	g.joined=true
	w.give_order(g,"base")
	g.hp=100
	g.p=site+Vector2.RIGHT
	w.stash.Parts=3
	w.begin_shift(g,3)
	var c=w.command
	c.tick(w,1.)
	assert(not c.batches.has(3))
	g.active=true
	g.p=g.life.target
	g.body.position=w.pos(g.p)
	w.homestead.alarm=true
	c.tick(w,10.)
	assert(not c.batches.has(3))
	w.homestead.alarm=false
	c.tick(w,.1)
	assert(c.batches.has(3) and w.stash.Parts==2)
	var left=c.batches[3]
	g.active=false
	c.tick(w,3.)
	assert(c.batches[3]==left)
	g.active=true
	var stock=w.stash.get("Rifle rounds",0)
	c.tick(w,200.)
	assert(w.stash["Rifle rounds"]>stock and not c.batches.has(3))
	c.tick(w,.1)
	assert(w.stash.Parts==1 and c.batches.has(3))
	w.end_shift(g)
	print("PASS 83 automatic batches, alarm, pause, repeat and stock")
	var pair=w.daily.crossing(w,Vector2.RIGHT,0)
	assert(not pair.is_empty())
	w.spawn(pair[0],0,1,true)
	var e=w.enemies.back()
	e.p=pair[0]
	e.hp=999
	assert(w.frontier.assault(w,e,.05,null) and e.has("cross"))
	w.daily.attack(w,e,3.5)
	assert(w.homestead.inside(w,site,e.p))
	var panel=w.gate(site)+Vector2(3,0)
	e.p=panel+Vector2.DOWN
	for i in 40:
		if not w.frontier.panels[panel].node.visible: break
		assert(w.frontier.assault(w,e,1.2,null))
	assert(not w.frontier.panels[panel].node.visible and w.clear_at(panel))
	w.frontier.mend(w,site)
	assert(not w.clear_at(panel))
	print("PASS 83 ambient climb, breach and repair")
	e.p=pair[0]
	var buddy=w.guards[1]
	for a in [g,buddy]:
		a.joined=true
		w.give_order(a,"base")
		a.hp=100
		a.ammo=100 if a==g else 0
		a.p=site+Vector2(1 if a==g else -1,0)
		a.body.position=w.pos(a.p)
	buddy.ammo=8
	buddy.bio.weapon80=2
	for i in 300:
		w.defend(.05)
		w.openings.tick(w,.05)
	print(g.p-site," ",buddy.p-site," ",g.body.position.y)
	assert(g.ramp83.key==[1,true] and buddy.ramp83.key==[1,false])
	assert(g.body.position.y>1. and buddy.p.x>site.x+4 and buddy.body.position.y<.25)
	assert(w.homestead.inside(w,site,buddy.p))
	print("PASS 83 armed on east steps, melee waiting inside")
	w.free()
	quit()
