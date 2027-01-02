extends SceneTree

func _initialize(): call_deferred("test")

func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://search72.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var p=w.patrol
	var field=w.field
	w.player=w.SITES[2]
	w.establish(w.player)
	var before=field.mass(w)
	w.parts+=40
	assert(field.mass(w)>before+30. and field.strain(w)==1.)
	w.parts-=40
	assert(w.caches.values().any(func(c):return c.kind=="ตู้เสื้อผ้า"))
	assert(w.fleet.parked.any(func(c):return c.cargo[3]+c.cargo[4]+c.cargo[5]>0))
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	w.frontier.surveyed=[0,1,2,3]
	field.options(w)
	assert(not field.list.is_empty())
	var site=null
	var fridge=null
	for b in field.list:
		if b not in w.city.buildings or w.city.buildings[b].kind!=0: continue
		for pt in w.cache_rooms[b]:
			if pt in w.caches and w.caches[pt].kind=="FRIDGE":
				site=b
				fridge=pt
				break
		if site!=null: break
	assert(site!=null)
	assert(field.click(w,field.button(w,-1).get_center()))
	assert(field.picking)
	field.page=int(field.list.find(site)/4)
	assert(field.click(w,field.button(w,field.list.find(site)%4).get_center()))
	assert(field.selected==site)
	w.team_open=true
	p.panel=true
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	field.reset()
	p.panel=false
	w.team_open=false
	for pt in w.cache_rooms[site]:
		if pt in w.caches: w.caches[pt].items.clear()
	w.caches[fridge].items={"Food":2}
	var g=w.guards[0]
	g.joined=true
	g.hp=90
	g.order="base"
	g.p=w.camp+Vector2.RIGHT
	g.ammo=0
	var food=w.stash.get("Food",0)
	print("Destination ",site," cabinet ",fridge)
	w.car_pos=w.tenure.parking(w,w.camp)[0]
	w.truck.position=w.pos(w.car_pos)
	w.truck.rotation.y=0.
	w.refresh_vehicle()
	w.player=w.car_pos+Vector2(0,2.12)
	assert(field.trunk(w)==-1)
	field.open_trunk(w)
	assert(w.ops.shown and w.ops.section==1 and is_instance_valid(field.hatch))
	w.ops.shown=false
	w.team_open=false
	field.close_trunk(w,.6)
	w.player=w.camp
	w.ops.car[0]=49.
	assert("50%" in p.launch(w,[0],2,true,0,false,-1,site))
	w.ops.car[0]=100.
	print(p.launch(w,[0],2,true,0,false,-1,site))
	assert(p.car_away)
	var cost=g.life.trip.fuel_cost
	p.tick(w,g,g.life.trip.leg*.5/w.GAME_MINUTES_PER_SECOND)
	p.recall(w,g.life.trip)
	p.tick(w,g,200.)
	assert(not p.car_away and is_equal_approx(w.ops.car[0],100.-cost*.5))
	g.p=w.camp+Vector2.RIGHT
	w.ops.car[0]=100.
	p.launch(w,[0],2,true,0,false,-1,site)
	assert(p.car_away and g.in_car)
	var route83=p.travel_paths[0]
	p.tick(w,g,(g.life.trip.leg+.01)/w.GAME_MINUTES_PER_SECOND)
	assert(not g.in_car and g.body.visible and not w.inside_car(g.p))
	var parked83=route83.truck.position
	p.tick(w,g,(route83.search.get_baked_length()/3.+.15)/w.GAME_MINUTES_PER_SECOND)
	assert(w.room_at(g.p)==site and g.body.visible and not g.in_car)
	assert(route83.truck.position==parked83)
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	p.recall(w,g.life.trip)
	p.tick(w,g,300.)
	assert(not p.car_away and not g.in_car)
	print("PASS car team exits, walks inside, saves and returns")
	g.p=w.camp+Vector2.RIGHT
	var result=p.launch(w,[0],2,false,0,false,-1,site)
	print(result)
	assert(g.life.has("trip"))
	var t=g.life.trip
	assert(t.stop==fridge and t.site==site)
	var path=p.travel_paths[0]
	assert(path.route.point_count>1 and path.search.point_count>1)
	w.map_open=true
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	w.map_open=false
	p.tick(w,g,(t.leg+path.search.get_baked_length()/3.+2.)/w.GAME_MINUTES_PER_SECOND)
	print("At cabinet ",g.p," ",t)
	assert(g.body.visible and w.room_at(g.p)==site and t.load==0)
	w.spawn(g.p+Vector2(.8,0),0,0,true)
	assert(not w.enemies.is_empty())
	w.enemies.back().p=g.p
	field.encounter(w,t,[g])
	assert(t.sos>0. and g.hp<90)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	w.player=g.p
	p.tick(w,g,12.)
	print("Collected ",t)
	assert(t.sos==0. and t.load==2 and t.haul.Food==2)
	assert(w.caches[fridge].seen and w.caches[fridge].items.is_empty())
	w.player=w.camp
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.valid(state))
	var bad=state.duplicate(true)
	bad[18][0][6].trip.haul.Food=99
	assert(not w.transfer.valid(bad))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://search72.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.caches[fridge].items.is_empty())
	g=w.guards[0]
	w.patrol.tick(w,g,400.)
	assert(not g.life.has("trip") and w.stash.Food==food+2)
	w.free()
	print("PASS 72 road, indoor search, shared loot, injury, radio, carried weight and return after save")
	quit()
