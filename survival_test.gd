extends SceneTree

func _initialize():
	call_deferred("test")

func test():
	var w = load("res://main.tscn").instantiate()
	w.run_seed = 76
	w.auto_save = false
	root.add_child(w)
	w.journey.choose(w,0)
	w.set_physics_process(false)
	var s = w.survival
	assert(s.day==1 and w.enemies.size()<=4)
	var point = w.SUPPLY_ROOMS[0]+Vector2(0,-2)
	var drawer = w.caches[point].face.transform
	w.open_drawer(point)
	w.caches[point].items.clear()
	w.caches[point].seen = true
	w.clock = 239.
	s.advance(w,1.)
	assert(s.day==2 and w.clock==0. and w.caches[point].face.transform==drawer)
	assert(not w.caches[point].seen and w.caches[point].items.has("Parts"))
	assert(s.limit()>4 and s.damage()>0 and s.pace()>1.)
	for e in w.enemies.duplicate(): s.remove(w,e)
	w.parts = 999
	w.player = w.SITES[0]
	w.repair(w.player,true)
	w.claim(w.player)
	w.clock = 209.
	s.day = 1
	s.advance(w,1.)
	assert(w.enemies.is_empty())
	s.day = 2
	w.clock = 209.95
	s.advance(w,.1)
	assert(w.enemies.size()==3)
	w.grace = 25.
	for i in 115: w._physics_process(.1)
	var crossed = w.enemies.filter(func(e):return e.has("approach") and e.approach.is_empty())
	print("Raiders across the fence: ",crossed.size())
	assert(crossed.size()>=2)
	s.secure(w,true)
	s.day = 5
	for base in w.SITES:
		w.repair(base,true)
		w.player = base
		w.claim(base)
		var f = w.forts[base]
		for i in range(6,9): w.improve(i)
		for i in 6: w.improve(i)
		assert(w.built(f,true).size()==f.plots and w.built(f,false).size()==f.slots)
		for door in f.doors+[w.gate(base)+Vector2.DOWN]:
			assert(not w.nav.get_point_path(Vector2i(base),Vector2i(door)).is_empty())
		assert(w.spawn(w.gate(base)+Vector2.DOWN)==null)
		s.raid(w)
		var sides = []
		var can_shoot = false
		for e in w.enemies:
			assert(e.hp==s.health() and e.hp>2)
			var pair = e.approach
			if not pair[0] in sides: sides.append(pair[0])
			if not w.clear_line(pair[1],pair[0]) and w.shot_line(pair[1],pair[0]):
				assert(not w.shot_line(pair[0],pair[1]))
				can_shoot = true
		print("Perimeter ",w.SITES.find(base)," • ",sides.size()," directions")
		assert(sides.size()>=2 and can_shoot)
		s.secure(w,true)
	assert(w.enemies.is_empty())
	w.camp = w.SITES[3]
	w.player = w.camp
	var a = w.guards[4]
	var b = w.guards[5]
	for g in [a,b]:
		g.p = w.camp+Vector2.DOWN*(g.id-3)
		g.hp = 48
		g.life.energy = 80.
		w.give_order(g,"base")
	w.kits = 2
	w.stash.clear()
	b.life.infected = true
	assert(w.choose_job(b)!=0)
	w.begin_shift(a,0)
	w.store_supply("Medkit",1)
	assert(w.choose_job(b) not in [0,6] and w.stash.Medkit==1)
	w.improve(0)
	assert(w.choose_job(b)==0 and w.level(0)==2)
	w.begin_shift(b,0)
	assert(w.stash.Medkit==1 and not w.available_job(0))
	b.p = b.life.target
	w.routine(b,.05)
	assert(b.active and w.kits==2 and not w.stash.has("Medkit") and b.life.dosed)
	w.routine(b,14.)
	assert(not b.life.infected and not b.life.dosed)
	w.end_shift(a)
	w.begin_shift(a,6)
	assert(not w.available_job(6))
	w.improve(6)
	assert(w.available_job(6))
	w.end_shift(a)
	for i in 2: w.improve(6)
	assert(w.level(6)==3)
	var pair = []
	for i in 32:
		pair = s.crossing(w,Vector2.RIGHT.rotated(TAU*i/32))
		if not pair.is_empty() and w.shot_line(pair[1],pair[0]): break
	assert(not pair.is_empty())
	w.player = pair[1]
	w.owned.append("Pistol")
	w.choose_weapon("Pistol")
	w.rounds[0] = 3
	var z = w.spawn(pair[0],true)
	var life = z.hp
	w.fire(w.player.direction_to(z.p))
	assert(z.hp<life and w.rounds[0]==2)
	s.remove(w,z)
	w.player = w.camp
	w.car_pos = w.gate(w.camp)+Vector2.DOWN*4.
	w.truck.rotation.y = 0.
	w.truck.position = w.pos(w.car_pos)
	w.refresh_vehicle()
	var start = w.stash.get("Food",0)
	var ammo = w.stored_ammo()+w.stash.get("Shells",0)
	var rounds = w.expedition.gather(w,{"kind":0,"car":null,"start":w.camp})
	assert(rounds==12 and w.stored_ammo()+w.stash.get("Shells",0)==ammo+12)
	var touch = InputEventScreenTouch.new()
	touch.pressed = true
	w.team_open = true
	touch.position = w.member_row(0).position+Vector2(1000,25)
	w._input(touch)
	assert(w.expedition.selected==a)
	touch.position = w.expedition.button(w,5).get_center()
	w._input(touch)
	assert(a.life.has("trip") and not w.truck.visible and not a.body.visible)
	assert(w.expedition.depart(w,b,1,true)!="")
	assert(w.expedition.depart(w,b,1,false)=="")
	w.team_open = false
	w.clock = 209.94
	s.last_raid = 0
	s.advance(w,.1)
	assert(s.raid_time>0 and not w.enemies.is_empty())
	w.slot = "user://survival24-test.save"
	w.checkpoint()
	var data = w.transfer.decode(w.transfer.encode(w.read_run()))
	assert(not data.is_empty())
	var bad = data.duplicate(true)
	bad[18][4][6].trip.kind = 9
	assert(not w.transfer.valid(bad))
	var old = data.duplicate(true)
	old[24][23].erase("survival")
	old[14].clear()
	for row in old[18]:
		row[6].erase("trip")
		row[9] = "base"
		row[15] = false
	for fort in old[22].values():
		for id in [6,7,8]: fort[1].erase(id)
	assert(w.transfer.valid(old))
	var copy = load("res://main.tscn").instantiate()
	copy.slot = w.slot
	root.add_child(copy)
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ENTER
	copy._input(key)
	copy.set_physics_process(false)
	copy.auto_save = false
	assert(copy.survival.day==5 and copy.survival.raid_time>0 and copy.enemies.size()==w.enemies.size())
	assert(copy.fort_save()==w.fort_save() and not copy.truck.visible)
	copy.defend(25.)
	assert(copy.truck.visible and not copy.guards[4].in_car and copy.stash.Food==start+9 and copy.meals==w.meals)
	copy.defend(12.)
	assert(copy.stash.Medkit==1 and copy.kits==2 and not copy.guards[5].in_car)
	copy.survival.advance(copy,31.)
	assert(copy.enemies.is_empty() and copy.survival.day==6)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.slot))
	print("Survival checks passed")
	quit()
