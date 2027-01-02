extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://community80.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	var site=w.SITES[2]
	w.player=site
	w.establish(site)
	for k in [0,2,5]: w.finish_build(k)
	for size in ["เล็ก","กลาง","ใหญ่","ใหญ่มาก"]:
		assert(w.forts.values().filter(func(f):return f.size==size).size()>1)
	assert(w.daily.beds(w)==2)
	for count in [4,6]:
		w.finish_build(2)
		assert(w.daily.beds(w)==count)
	var g=w.guards[0]
	g.joined=true
	g.order="base"
	g.p=site+Vector2.RIGHT
	g.hp=100
	g.life.job=-1
	var old=w.people[0].name
	w.player=w.pad_at(site,2)+Vector2.DOWN
	w.energy=4.
	w.daily.rest(w)
	print("sleep ",w.notice," ",g.life.job)
	assert(g.life.job==6 and g.active and g.bio.name==old and w.activities.active<0)
	w.end_shift(g)
	w.player=w.recovery_team.ward(w)+Vector2.DOWN
	w.hp=91
	w.activities.start(w,6)
	assert(g.life.job==0 and g.active and g.hp==91)
	w.recovery_team.care(w,g,10.)
	assert(g.hp>=100)
	print("PASS handover and care")
	w.scan_radio()
	assert(w.radio_contact()!=null)
	print(w.invite_contact())
	assert(w.radio_contact().invited)
	var visitor=w.radio_contact()
	var destination=w.gate(w.camp)+Vector2(0,2)
	assert(visitor.p.distance_to(destination)>110.)
	for i in 9000:
		var dt=1./Engine.physics_ticks_per_second
		w.orders(visitor,dt)
		w.openings.tick(w,dt)
		if visitor.p.distance_to(destination)<1.5: break
	assert(visitor.p.distance_to(destination)<1.5)
	print("PASS long-distance radio arrival")
	if w.townsfolk.raider==null: assert(w.townsfolk.intercept(w))
	w.townsfolk.visit(w,.03)
	var door=w.openings.entries[w.gate(site)]
	assert(w.openings.flip(w,door,true))
	w.player=door.at
	w.openings.tick(w,4.)
	assert(door.open)
	w.player=site
	w.openings.tick(w,.6)
	assert(not door.open)
	g.order="follow"
	g.ammo=6
	g.bio.weapon80=2
	assert(not w.patrol.can_shoot(g) and g.ammo==6)
	g.bio.weapon80=1
	assert(w.patrol.can_shoot(g))
	g.order="base"
	w.end_shift(g)
	g.fire=0.
	g.p=site+Vector2(-9,0)
	g.body.position=w.pos(g.p)
	w.spawn(site+Vector2(-13,0),0,1,true)
	assert(w.enemies.size()==1)
	var z=w.enemies[0]
	z.hp=20
	w.homestead.cooldown=0.
	w.defend(.04)
	print("Flank ",w.homestead.alarm," ",g.task," ",g.ammo," ",z.p," ",g.p)
	assert(w.homestead.alarm and g.ammo==5 and g.p.distance_to(site)<11.)
	g.p=site
	g.body.position=w.pos(site)
	w.defend(.04)
	assert(g.has("cover_at") and w.homestead.inside(w,site,g.cover_at) and w.daily.shot(w,g.cover_at,z.p))
	w.player=site+Vector2(1,1)
	w.supply.automatic=false
	for off in [Vector2(-13,0),Vector2(14,0),Vector2(0,-15),Vector2(4,12)]:
		z.p=site+off
		g.p=site
		g.next=site
		g.ammo=6
		g.fire=0.
		for i in 250:
			w.defend(.05)
			w.openings.tick(w,.05)
			if g.ammo<6: break
		assert(g.ammo==5 and w.homestead.inside(w,site,g.p))
	print("PASS radio, occupancy, loadout and fire from all four sides")
	quit()
