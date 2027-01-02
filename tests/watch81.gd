extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://watch81.save"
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
	var h=w.homestead
	var team=w.guards.slice(0,2)
	for i in 2:
		var g=team[i]
		g.p=site+Vector2(i*2-1,0)
		g.body.position=w.pos(g.p)
		w.give_order(g,"base")
		g.hp=100
		g.ammo=6
		g.fire=0.
		w.spawn(site+Vector2(-13 if i==0 else 14,0),0,1,true)
		w.enemies.back().hp=40
	h.cooldown=0.
	w.defend(.05)
	print(h.report()," posts ",h.posts.keys())
	assert(h.posts.size()==2 and h.sectors==[0,1,0,1])
	assert(h.posts[0].p.x<site.x and h.posts[1].p.x>site.x)
	for i in 260:
		w.defend(.05)
		w.openings.tick(w,.05)
		if team.all(func(g):return g.ammo<6): break
	for g in team:
		print(g.title," ",g.p-site," rounds ",g.ammo)
		assert(g.ammo<6 and h.inside(w,site,g.p))
	assert(team[0].aim.x<site.x and team[1].aim.x>site.x)
	var enemy=w.enemies[0]
	enemy.p=site+Vector2.UP
	h.tick(w,.3)
	assert(h.posts.is_empty() and h.intruders.has(enemy))
	print("PASS simultaneous flank coverage and breach priority")
	var p=w.patrol
	var doc=team[0]
	var scout=team[1]
	doc.bio.job=2
	scout.bio.job=4
	doc.life.work=0.
	var initial=p.pace(w,doc,false,0,1)
	var food=p.pace(w,doc,false,0,2)
	doc.life.work=48.
	assert(p.pace(w,doc,false,0,1)<initial and p.pace(w,doc,false,0,2)==food)
	assert(p.team_rate(w,team,1)>p.team_rate(w,[scout],1))
	for g in team:
		g.p=site
		g.body.show()
		g.ammo=0
		g.hp=100
	enemy.p=site
	var t={"sos":0.,"risk":true}
	w.field.encounter(w,t,[scout,doc])
	assert(scout.hp>88 and scout.hp<100 and t.sos>0)
	doc.life.shots=0.
	scout.life.shots=48.
	doc.ammo=4
	scout.ammo=4
	w.field.encounter(w,t,team)
	assert(scout.ammo==3 and doc.ammo==4)
	print("PASS matching professions, triage and marksman selection")
	w.free()
	quit()
