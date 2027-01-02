extends SceneTree
func _initialize(): call_deferred("test")
func reload_run(state):
	var w=load("res://main.tscn").instantiate()
	w.auto_save=not state.is_empty()
	w.slot="user://check54-only.save"
	w.run_seed=857
	if not state.is_empty(): assert(w.store_run(state))
	root.add_child(w)
	w.auto_save=false
	w.set_physics_process(false)
	if state.is_empty(): w.journey.choose(w,0)
	else:
		w.journey.choosing=false
		w.journey.saved=[]
		w.prepare_world(state)
	assert(w.game_ready)
	return w

func tap(w,r):
	var e=InputEventScreenTouch.new()
	e.index=3
	e.position=r.get_center()
	e.pressed=true
	w._input(e)
	e.pressed=false
	w._input(e)

func test():
	var code=FileAccess.get_file_as_string("res://tests/community52.txt")
	var t=load("res://transfer.gd").new()
	var data=t.decode(code)
	assert(data.size()==26)
	var w=reload_run(data)
	var g=w.guards[0]
	assert(w.camp==w.SITES[2] and w.defense.day==6 and g.joined and w.level(2)==1 and w.level(0)==1 and w.stash.Food==16)
	print("0.52 migration OK ",w.people[0].name," ",w.camp)
	w.stash.Bandage=1
	g.ammo=0
	w.give_order(g,"follow")
	w.supply.prepare(w,g,.25)
	assert(g.ammo==12 and w.stash["Rifle rounds"]==8 and w.stash.Food==15 and g.life.bandage)
	for k in [0,2,1]:
		tap(w,w.patrol.button(w,k))
		assert(w.patrol.stance==k)
	w.give_order(g,"base")
	w.supply.prepare(w,g,.25)
	assert(w.stash.Food==16 and w.stash.Bandage==1)
	print("Squad HUD & inventory OK")
	g.life.sense=56
	w.team_open=true
	tap(w,w.patrol.rect(w,-1))
	assert(w.patrol.panel)
	tap(w,w.patrol.rect(w,3))
	tap(w,w.patrol.rect(w,1))
	assert(g.life.has("trip"))
	w.patrol.tick(w,g,180.)
	assert(g.life.trip.load>0 and not g.in_car and g.body.visible and not w.stash.has("Cure"))
	w.patrol.tick(w,g,180.)
	assert(w.stash.Cure==1 and w.stash.Medkit==5 and not g.in_car)
	w.car_pos=w.tenure.parking(w,w.camp)[0]
	w.truck.position=w.pos(w.car_pos)
	tap(w,w.patrol.rect(w,3))
	tap(w,w.patrol.rect(w,-2))
	tap(w,w.patrol.rect(w,2))
	assert(w.patrol.car_away and g.life.has("trip") and w.fleet.nearest(w)==-2)
	w.checkpoint()
	w.patrol.tick(w,g,110.)
	assert(g.life.trip.load>=4 and w.stash.Food==16)
	assert(not g.in_car and g.body.visible and not w.inside_car(g.p))
	w.checkpoint()
	var trip=t.decode(t.encode(w.read_run()))
	assert(not trip.is_empty())
	w.patrol.tick(w,g,145.)
	assert(w.stash.Food==26 and not w.patrol.car_away and not g.in_car)
	w.team_open=false
	w.patrol.panel=false
	print("Team dispatch on foot and by car OK")
	var h=w.guards[1]
	h.p=w.camp+Vector2(1,0)
	w.give_order(h,"base")
	g.bio.fever=100.
	g.bio.injury=110.
	w.stash.erase("Medkit")
	w.stash.erase("Cure")
	var r=w.recovery_team
	assert(not r.care(w,g,.1) and w.choose_job(g)!=0)
	w.stash.Cure=1
	assert(r.care(w,g,.1))
	g.p=g.life.target
	g.body.position=w.pos(g.p)
	r.care(w,g,.25)
	assert(g.bio.fever<100 and not w.stash.has("Cure"))
	h.bio.injury=90.
	assert(not r.care(w,h,.1) and w.choose_job(h)!=0)
	w.finish_build(0)
	assert(r.care(w,h,.1))
	w.end_shift(g)
	w.end_shift(h)
	g.life.energy=10
	w.begin_shift(g,6)
	h.life.energy=12
	assert(w.daily.beds(w)==2 and w.choose_job(h)==6)
	w.begin_shift(h,6)
	assert(not w.daily.can_sleep(w))
	w.end_shift(h)
	w.finish_build(2)
	assert(w.choose_job(h)==6)
	print("Medicine lock & concurrent beds OK")
	w.end_shift(g)
	g.bio.fever=0.
	g.bio.injury=0.
	w.finish_build(3)
	w.player=w.camp
	w.command.order(w,3)
	assert(w.command.batches.has(3))
	w.begin_shift(g,3)
	g.p=w.camp
	g.active=true
	w.command.tick(w,200.)
	assert(w.command.batches[3]==180.)
	g.p=g.life.target
	g.body.position=w.pos(g.p)
	g.active=true
	w.command.tick(w,200.)
	assert(w.stash.Shells>=3 and w.stash["Rifle rounds"]>8 and w.stash["Pistol rounds"]>=12)
	w.end_shift(g)
	w.team_open=true
	tap(w,w.ops.rect(w,-1))
	assert(w.ops.shown)
	tap(w,w.ops.rect(w,-3))
	assert(w.ops.yard and w.team_open)
	tap(w,w.ops.rect(w,16))
	tap(w,w.ops.rect(w,-2))
	assert(not w.ops.yard and w.ops.shown)
	tap(w,w.ops.rect(w,-2))
	w.team_open=false
	assert(0 in w.daily.addons(w))
	print("Combined ammo & yard OK")
	var stash=w.stash.duplicate()
	w.daily.harvest(w)
	assert(w.stash.Parts==stash.Parts+4)
	g.life.sense=0
	assert(w.patrol.eligible(w,g))
	w.patrol.send(w,g,2,false)
	var meals=w.stash.Food
	w.patrol.tick(w,g,359./w.GAME_MINUTES_PER_SECOND)
	assert(not g.in_car and g.body.visible and g.life.trip.load==4)
	w.patrol.tick(w,g,1./w.GAME_MINUTES_PER_SECOND)
	assert(not g.in_car and w.stash.Food==meals+4)
	print("Timeout with partial cargo OK")
	var p=w.caches.keys()[0]
	w.caches[p].items.clear()
	w.open_drawer(p)
	w.caches.erase(p)
	w.clock=0.
	w.defense.tick(w,.1)
	assert(w.defense.day==7 and w.caches.has(p) and not w.caches[p].seen)
	print("Daily loot OK")
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	for site in w.SITES:
		w.camp=site
		var capacity=w.daily.slots(w)
		assert(capacity==[4,[3,5,7,8,4,6,8,5,5,7,6,8][w.SITES.find(site)]])
		print("Capacity ",capacity," ",w.daily.bonus(w,site))
		w.player=site
		w.stash.Parts=200
		w.construction.job={"kind":1}
		w.construction.pending=[4]
		for j in 6: w.daily.build(w,j)
		assert(w.daily.counts(w)[1]==capacity[1] and w.daily.full(w,1))
		assert(w.daily.yard_nodes.size()==capacity[1]-2)
		w.construction.job={}
		w.construction.pending=[]
		w.daily.refresh(w)
		w.spawn(w.gate(site)+Vector2.DOWN*3)
		assert(w.enemies.is_empty())
		var a=w.gate(site)+Vector2.UP*2
		var b=w.gate(site)+Vector2.DOWN*2
		print(site," line ",w.clear_line(a,b)," bullet ",w.daily.shot(w,a,b))
		assert(w.daily.shot(w,a,b))
		w.defense.raid(w)
		var paths=w.defense.horde.filter(func(e):return e.has("cross"))
		print("Raid ",site," ",paths.size()," / ",w.defense.horde.size())
		assert(paths.size()>=2)
		var lane=paths[0].cross
		assert(not w.clear_line(lane[1],lane[0]) and w.daily.shot(w,lane[1],lane[0]))
		for e in paths:
			e.p=e.cross[0]
			w.daily.attack(w,e,3.25)
		assert(w.defense.horde.any(func(e):return w.homestead.inside(w,w.camp,e.p)))
		w.defense.horde.clear()
		for e in w.enemies: e.body.queue_free()
		w.enemies.clear()
	print("Six bases and safe zone OK")
	w.queue_free()
	await process_frame
	w=reload_run(trip)
	assert(w.patrol.car_away and not w.guards[0].in_car and w.guards[0].body.visible and not w.truck.visible)
	w.patrol.tick(w,w.guards[0],300.)
	assert(not w.patrol.car_away and w.stash.Food==26)
	w.defense.raid(w)
	w.checkpoint()
	assert(t.valid(w.read_run()))
	for j in 100: w._physics_process(1./30.)
	print("PASS Trip reload and simulated raid")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.slot))
	quit()
