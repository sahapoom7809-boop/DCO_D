extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://field70.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	assert(w.SITES.size()==8 and w.forts.size()==8)
	for site in w.NEW_BASES:
		assert(w.forts[site].fixed)
		for p in w.tenure.parking(w,site):
			assert(w.truck_clear(p,0.,false))
		print(w.shelters[site]," ",w.daily.capacity(w,site)," ",w.daily.bonus(w,site))
	var station_count=0
	var pistol=null
	for site in w.city.buildings:
		var b=w.city.buildings[site]
		if b.kind!=3: continue
		station_count+=1
		var guns=[]
		for room in b.floors:
			for p in w.cache_rooms.get(room,[]):
				if not w.caches.has(p): continue
				var c=w.caches[p]
				if c.get("loose",false): pistol=p
				for item in c.items:
					if item in w.stock.GUNS: guns.append(item)
		print(site," ",guns)
		assert(guns.size()>=3)
	assert(station_count>=1 and pistol!=null)
	w.player=pistol
	w.hero.position=w.pos(pistol)
	assert(w.nearest_loot()==pistol)
	var before=w.reserve[0]
	w.interact()
	assert(w.reserve[0]>before and w.caches[pistol].seen and not w.caches[pistol].face.visible)
	assert(w.opened==null and w.searching==null)
	w.player=w.SITES[6]
	w.establish(w.player)
	assert(w.camp==w.SITES[6])
	w.finish_build(3)
	w.car_pos=w.gate(w.camp)+Vector2.DOWN*5.
	w.truck.position=w.pos(w.car_pos)
	w.refresh_vehicle()
	assert(w.ops.local_car(w)==-2 and -1 not in w.patrol.choices(w))
	var g=w.guards[0]
	g.joined=true
	g.hp=90
	g.p=w.camp+Vector2.RIGHT
	g.order="base"
	w.patrol.launch(w,[0],1,true,0,false)
	assert(not w.patrol.car_away)
	w.car_pos=w.tenure.parking(w,w.camp)[1]
	w.truck.position=w.pos(w.car_pos)
	w.refresh_vehicle()
	w.ops.car[0]=0.
	w.player=w.door_point(w.hero)
	assert(w.ops.local_car(w)==-1 and -1 in w.patrol.choices(w))
	w.player=w.camp
	w.patrol.launch(w,[0],1,true,0,false)
	assert(w.patrol.car_away and w.ops.car[0]==0.)
	w.patrol.tick(w,g,500.)
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://field70.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.camp==w.SITES[6] and w.level(3)==1)
	assert(w.caches[pistol].seen and not w.caches[pistol].face.visible)
	w.daily.refill(w)
	assert(w.caches[pistol].face.visible and not w.caches[pistol].seen)
	print("PASS parking, inspection, police equipment, loose loot, bases and saves")
	w.free()
	quit()
