extends SceneTree
func _initialize(): call_deferred("check")
func check():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://residents65.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var x=w.outskirts
	assert(x.active.is_empty())
	w.defense.day=4
	x.spread(w)
	assert(x.active.size()==2)
	for p in w.roofs: assert((p in x.homes)==w.residential(p))
	for p in w.city.buildings:
		assert((p in x.homes)==(w.city.buildings[p].kind in [0,1,2,7] and p not in w.city.landmarks))
	for group in w.coastlands.HOUSES:
		for p in group: assert(p in x.homes)
	for p in x.homes:
		assert(w.room_at(x.homes[p])==p)
		if not w.floor_clear(x.homes[p]): print("Blocked: ",p)
		assert(w.floor_clear(x.homes[p]))
	print("PASS residential sites and clear ground floor entrances ",x.homes.size())
	var site=x.active[0]
	w.player=x.homes[site]
	x.tick(w)
	w.tenure.purge(w,site)
	assert(site not in x.active and site not in x.alerted)
	w.player=w.SITES[2]
	for i in [5,6]:
		w.defense.day=i
		x.spread(w)
		assert(not x.eligible(w,site))
		var n=x.active.size()
		x.spread(w)
		assert(x.active.size()==n)
	w.defense.day=7
	assert(x.eligible(w,site) and x.infect(w,site))
	assert(not x.infect(w,site))
	w.player=x.homes[site]
	x.tick(w)
	w.player=w.SITES[2]
	w.establish(w.player)
	w.finish_build(0)
	w.finish_build(4)
	var doc=w.guards[0]
	var patient=w.guards[1]
	var tech=w.guards[2]
	for g in [doc,patient,tech]:
		g.p=w.camp+Vector2(0,1)
		w.give_order(g,"base")
		g.life.preference=-1
		g.life.energy=90.
		g.life.food=80.
		g.hp=100
	doc.bio.job=2
	tech.bio.job=1
	patient.bio.fever=120.
	w.stash.erase("Cure")
	w.stash.erase("Medkit")
	assert(not w.recovery_team.can_admit(w,patient))
	w.stash.Medkit=1
	assert(w.choose_job(doc)==0)
	w.begin_shift(doc,0)
	doc.p=w.recovery_team.ward(w)
	doc.active=true
	var work=doc.life.work
	doc.life.work=0.
	var novice=w.recovery_team.speed(w)
	assert(is_equal_approx(novice,2.25*1.1))
	doc.life.work=48.
	assert(w.recovery_team.speed(w)>novice)
	doc.life.work=work
	w.homestead.alarm=true
	assert(w.recovery_team.speed(w)==1.5)
	w.homestead.alarm=false
	w.end_shift(doc)
	w.car_pos=w.gate(w.camp)+Vector2(0,6)
	w.fleet.hp=w.fleet.HP[w.fleet.kind]-50
	w.stash.Parts=3
	w.stash.ToolKit=1
	assert(w.choose_job(tech)==4)
	w.begin_shift(tech,4)
	tech.active=true
	w.patrol.car_away=true
	assert(not w.command.repair_car(w,tech))
	w.patrol.car_away=false
	assert(w.command.repair_car(w,tech))
	assert(w.stash.Parts==3 and not w.stash.has("ToolKit") and not w.command.repair_car(w,tech))
	w.end_shift(tech)
	print("PASS doctor, medicine, alarms, mechanic and resource reserve")
	var ids=x.active.duplicate()
	w.checkpoint()
	var saved=w.transfer.decode(w.transfer.encode(w.read_run()))
	assert(not saved.is_empty())
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://residents65.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.outskirts.active==ids and site in w.outskirts.alerted)
	print("PASS re-infection, day limits and persistent alerts")
	w.free()
	quit()
