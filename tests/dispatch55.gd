extends SceneTree
func _initialize(): call_deferred("test")
func reload_run(state):
	var w=load("res://main.tscn").instantiate()
	w.auto_save=not state.is_empty()
	w.slot="user://dispatch55.save"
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

func redraw(w):
	w.hud.queue_redraw()
	await process_frame
	await process_frame

func test():
	var codec=load("res://transfer.gd").new()
	var state=codec.decode(FileAccess.get_file_as_string("res://tests/trip54.txt"))
	assert(state.size()==26)
	state[24][23].layouts={state[20]:[2,1,0,3,4,5]}
	assert(codec.valid(state))
	var w=reload_run(state)
	var p=w.patrol
	assert(w.forts[w.camp].layout==range(6) and w.level(0)==1 and w.level(2)==1)
	assert(p.car_away)
	p.tick(w,w.guards[0],300.)
	assert(not p.car_away and w.stash.Food==26)
	w.managing=true
	w.command.open(w)
	tap(w,w.command.tile(w,3))
	assert(w.command.selected==3)
	w.parts=100
	tap(w,w.command.button(w,"up"))
	assert(w.construction.job.kind==3 and w.construction.job.at==w.rooms.position(w,w.camp,3))
	w.managing=false
	print("PASS 54 vehicle migration and automatic room placement")
	w.car_pos=w.tenure.parking(w,w.camp)[1]
	w.truck.position=w.pos(w.car_pos)
	w.refresh_vehicle()
	for i in 5:
		var g=w.guards[i]
		g.hp=95
		g.bio.fever=0.
		g.p=w.camp+Vector2(0,1)
		g.body.position=w.pos(g.p)
		w.give_order(g,"base")
		g.life.energy=74.
		g.life.food=85.
		g.ammo=0
		assert(p.eligible(w,g))
	w.team_open=true
	tap(w,p.rect(w,-1))
	tap(w,p.rect(w,-4))
	await redraw(w)
	for i in 3: tap(w,p.rect(w,3))
	w.clock=100.
	assert(w.choose_job(w.guards[0])==8)
	w.clock=190.
	assert(w.choose_job(w.guards[0])==6)
	tap(w,p.rect(w,-4))
	for i in 5: tap(w,p.rect(w,3+i))
	assert(p.chosen.size()==4)
	tap(w,p.rect(w,20))
	tap(w,p.rect(w,-2))
	await redraw(w)
	var fuel=w.ops.car[0]
	tap(w,p.rect(w,0))
	assert(p.car_away and p.crew(w,0).size()==4 and w.ops.car[0]==fuel)
	var lead=w.guards[0]
	var t=lead.life.trip
	p.tick(w,lead,t.leg+2.)
	assert(is_equal_approx(w.ops.car[0],fuel-t.fuel_cost*.5))
	assert(t.sos>0 and p.position(w,t)==w.city.HUBS[0])
	tap(w,p.rect(w,4))
	await redraw(w)
	assert(p.viewing==0)
	w.team_open=false
	w.map_open=true
	await redraw(w)
	w.map_open=false
	w.checkpoint()
	var save=codec.decode(codec.encode(w.read_run()))
	assert(not save.is_empty())
	var bad=save.duplicate(true)
	bad[18][0][6].trip.lead=8
	assert(not codec.valid(bad))
	print("PASS shifts, 4-person limit, shared vehicle, distress, map, validation")
	w.free()
	await process_frame
	w=reload_run(save)
	p=w.patrol
	lead=w.guards[0]
	assert(lead.life.watch55==3 and p.crew(w,0).size()==4)
	t=lead.life.trip
	w.player=w.city.HUBS[0]
	p.tick(w,lead,80.)
	assert(t.sos==0 and t.load>0)
	var stash=w.supply.stored(w)
	var loads=0
	for g in p.crew(w,0): loads+=g.life.trip.load
	w.team_open=true
	tap(w,p.rect(w,-1))
	tap(w,p.rect(w,3))
	tap(w,p.rect(w,-5))
	assert(t.back>0)
	p.tick(w,lead,200.)
	assert(is_equal_approx(w.ops.car[0],fuel-t.fuel_cost))
	assert(not p.car_away and p.crew(w,0).is_empty() and w.supply.stored(w)==stash+loads*4)
	w.team_open=false
	w.clock=205.
	w.defense.next=2
	w.defense.tick(w,.1)
	assert(w.defense.countdown>0)
	print("PASS radio rescue, recall, shared return, off-site raid")
	w.free()
	quit()
