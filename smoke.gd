extends SceneTree

func _initialize():
	call_deferred("test")

func find_cache(w,site,kind):
	for point in w.caches:
		if w.caches[point].room==site and w.caches[point].kind==kind:
			return point
	return null

func approach(w,point):
	var center = w.caches[point].room
	for i in range(4,17):
		for j in 32:
			var pt = point+Vector2.from_angle(j*TAU/32)*i*.1
			if not w.floor_clear(pt) or w.room_at(pt)!=center: continue
			w.player = pt
			if w.nearest_loot()==point: return true
	print("No approach to ",point," ",w.caches[point].kind," plan ",w.homes.layouts[center])
	return false

func resume_saved(w):
	root.add_child(w)
	assert(w.hero==null and w.journey.choosing and not w.journey.saved.is_empty())
	var key = InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	w._input(key)
	assert(w.hero!=null and not w.journey.choosing)

func test():
	var game = load("res://main.tscn").instantiate()
	game.run_seed = 76
	game.auto_save = false
	root.add_child(game)
	var start_key = InputEventKey.new()
	start_key.keycode = KEY_1
	start_key.pressed = true
	game._input(start_key)
	game.set_physics_process(false)
	var finger = InputEventScreenTouch.new()
	finger.position = Vector2(100,400)
	finger.pressed = true
	game._input(finger)
	var drag = InputEventScreenDrag.new()
	drag.position = Vector2(24,400)
	game._input(drag)
	game._physics_process(.05)
	assert(game.player.x<game.origins[0].x)
	game.fingers.clear()
	var button = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	game._input(button)
	assert(game.shooting)
	button.pressed = false
	game._input(button)
	assert(game.selected=="Fists" and game.owned.is_empty())
	assert(not game.hero.get_node("Gun").visible and game.carried()["Pistol"]==0)
	assert(game.rounds==[0,0] and game.reserve==[0,0] and game.slot_key(34)=="")
	assert(game.hero.has_node("Head") and game.hero.has_node("Coat"))
	assert(game.holsters.values().all(func(obj):return not obj.visible))
	for quality in [2,3,0,1]:
		finger.position = game.graphics_button().get_center()
		game._input(finger)
		assert(game.quality==quality and game.sun.shadow_enabled==(quality>0))
	finger.position = game.torch_button().get_center()
	game._input(finger)
	assert(not game.torch.visible)
	var key = InputEventKey.new()
	key.keycode = KEY_L
	key.pressed = true
	game._input(key)
	assert(game.torch.visible)
	game.clock = fposmod(18.-game.run_seed%240,240.)
	game.apply_light()
	assert(game.rain>.99)
	game.clock = 160.
	game.apply_light()
	game.equip(false)
	game.equip(true)
	assert(game.selected=="Fists")
	# Fixed fixtures keep interaction tests independent of loot scarcity.
	var empty_count = game.caches.values().filter(func(c):return c.items.is_empty()).size()
	assert(empty_count>game.caches.size()*.23 and empty_count<game.caches.size()*.75)
	print("Unsearched empty fixtures: ",empty_count," / ",game.caches.size())
	game.caches[Vector2(18,7)].items = {"Pistol":1}
	game.player = Vector2(18,7)
	game.hero.position = game.pos(game.player)
	game.interact()
	game.advance_search(.57)
	game.animate_player(.57,0)
	assert(game.hero.position.y<-.1 and not game.hero.get_node("Gun").visible)
	game.advance_search(3)
	assert(game.opened!=null and game.container_items().has("Pistol"))
	game.take(-1)
	assert(game.holsters.Pistol.visible)
	assert(game.selected=="Pistol" and game.rounds[0]==8 and not game.hero.get_node("Gun").visible)
	game.player = game.HOME
	game.hero.position = game.pos(game.player)
	var n = game.enemies.size()
	game.fire(game.player.direction_to(Vector2(-4,11)))
	assert(game.hero.get_node("Gun").visible and game.rounds[0]==7 and not game.holsters.Pistol.visible)
	assert(game.hero.get_meta("limbs")[5].position.is_equal_approx(game.hero.get_node("Gun").position))
	print("Outfits, quality, torch, storm, search pose and holsters passed")
	game.cooldown = 0.0
	game.fire(game.player.direction_to(Vector2(-4,11)))
	assert(game.enemies.size()==n-1)
	game._physics_process(.8)
	assert(not game.hero.get_node("Gun").visible)
	finger.index = 1
	finger.position = Vector2(990,410)
	game._input(finger)
	assert(game.roofs.size()==32 and game.caches.size()>=132)
	for pt in game.caches:
		if game.homes.layouts.has(game.caches[pt].room):
			assert(approach(game,pt))
			var tile = game.safe_tile(game.player)
			assert(game.nav.get_point_path(Vector2i(game.HOME),Vector2i(tile)).size()>0)
			assert(game.move_actor(tile,game.player-tile).distance_to(game.player)<.03)
	game.player = game.HOME
	for room in game.roofs:
		assert(game.grid.get_point_path(Vector2i(game.HOME),Vector2i(room)).size()>1)
		assert(game.clear_at(room+Vector2(0,3)))
		assert(not game.clear_at(room+Vector2(1,3)))
		assert(not game.clear_line(room+Vector2(1,1),room+Vector2(1,4)))
	for destination in game.SUPPLY_ROOMS+[game.HOME]:
		var goal = destination if destination==game.HOME else destination+Vector2(0,-1)
		var route = game.nav.get_point_path(Vector2i(game.player.round()),Vector2i(goal))
		game._input(finger)
		for step in route:
			for i in 45:
				if game.player.distance_to(step)<.09 or game.result!="": break
				game.fingers[0] = {"left":true,"start":Vector2.ZERO,"at":game.player.direction_to(step).rotated(game.YAW)*76}
				game._physics_process(1.0/60)
		if destination!=game.HOME:
			assert(game.current_room==destination and not game.roofs[destination].visible)
			assert(game.nearby_action()=="SEARCH DRAWERS")
			game.fingers.clear()
			game.interact()
			game.advance_search(.5)
			assert(game.opened==null and game.elapsed==.5)
			game.advance_search(2.1)
			assert(game.opened!=null)
			game.take(0)
			assert(game.opened!=null and game.caches[game.opened].items.size()==1)
			game.take(-1)
			assert(game.caches[destination+Vector2(0,-2)].items.is_empty())
	for roof in game.roofs.values(): assert(roof.visible)
	print(game.result," hp=",game.hp," day=",game.survival.day)
	assert(game.survival.day==1 and game.result=="")
	# Validate every generated home, including the new cupboards, against a simulated previous save.
	assert(game.homes.layouts.values().size()==16)
	var all_items = {}
	for container in game.caches.values(): all_items.merge(container.items)
	for extra in game.stock.EXTRA: assert(all_items.has(extra))
	var locker = find_cache(game,Vector2(6,6),"VANITY")
	game.opened = locker
	game.caches[locker].seen = true
	game.caches[locker].items = {"Bandage":2,"Alarm":1,"Shells":4,"Shotgun":1,"Revolver":1}
	game.take(-1)
	game.hp = 41
	game.activate_slot(game.pockets.find("Bandage")-12)
	assert(game.hp==59 and game.stock.counts.Bandage==1)
	game.cooldown = 0.
	game.choose_weapon("Shotgun")
	game.fire(Vector2.DOWN)
	assert(game.mag()==2 and game.ammo()==4)
	game.reload_gun()
	game.travel(Vector2.ZERO,3.)
	assert(game.mag()==5 and game.ammo()==1)
	game.choose_weapon("Revolver")
	assert(game.mag()==6)
	game.stock.use(game,"Alarm")
	game.slot = "user://house18-test.save"
	game.checkpoint()
	var legacy_save = game.read_run()
	assert(legacy_save[24][13]==[6,5] and legacy_save[24][14].size()==1)
	legacy_save[24].resize(12)
	legacy_save[24][2].resize(16)
	legacy_save[24][5] = []
	legacy_save[24][6] = "Fists"
	legacy_save[19] = {Vector2(8,4):{"Medkit":3}}
	legacy_save[13].append(Vector2(8,4))
	var old = FileAccess.open(game.slot,FileAccess.WRITE)
	old.store_var(legacy_save)
	old.close()
	var updated = load("res://main.tscn").instantiate()
	updated.slot = game.slot
	resume_saved(updated)
	updated.set_physics_process(false)
	assert(updated.caches[locker].seen and updated.caches[locker].items=={"Medkit":3})
	assert(updated.pockets.size()==28)
	updated.auto_save = false
	updated.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.slot))
	print("Loot access, weapons, reload, pocket expansion and 0.17 cabinet migration passed")
	game.queue_free()
	var g = load("res://main.tscn").instantiate()
	g.run_seed = 76
	g.auto_save = false
	root.add_child(g)
	g.journey.choose(g,0)
	g.set_physics_process(false)
	finger.position = g.action_button().get_center()
	assert(g.guards.size()==7 and g.members().is_empty())
	for guard in g.guards: assert(guard.p.distance_to(g.player)>=13)
	g.enemies.clear()
	var guard0 = g.guards[0]
	guard0.p = Vector2(-8,11)
	guard0.body.position = g.pos(guard0.p)
	g.spawn(guard0.p+Vector2.RIGHT)
	g.defend(1)
	assert(g.guards[0].beam>0)
	var count = g.enemies.size()
	g.defend(1)
	assert(g.enemies.size()<count)
	g.player = Vector2(6,10)
	assert(g.nearest_loot()==null)
	for room in [Vector2(6,6),Vector2(-6,-6)]:
		g.caches[find_cache(g,room,"VANITY")].items = {"Medkit":1,"Bandage":1}
		g.caches[find_cache(g,room,"NIGHTSTAND")].items = {"Parts":1}
		assert(approach(g,find_cache(g,room,"VANITY")))
		g._input(finger)
		g.advance_search(3)
		finger.position = g.loot_rect(0).get_center()
		g._input(finger)
		g._input(finger)
		finger.position = g.action_button().get_center()
		g.bag_action(7)
		assert(approach(g,find_cache(g,room,"NIGHTSTAND")))
		g.interact()
		g.advance_search(3)
		g.take(-1)
	assert(g.parts==2 and g.kits==2)
	g.hp = 40
	finger.position = g.pack_button().get_center()
	g._input(finger)
	assert(g.pack)
	finger.position = g.use_button().get_center()
	g._input(finger)
	assert(g.hp==80 and g.kits==1)
	g.toggle_pack()
	g.player = g.HOME
	g.interact()
	g.aid(.1)
	assert(g.clinic and g.parts==0 and g.hp==90)
	g.player = g.guards[3].p
	g.hero.position = g.pos(g.player)
	g.journey.open(g,g.guards[3])
	g.journey.answer(g,0)
	g.journey.close(g)
	g.aid(1)
	assert(g.recruited and g.hp==95)
	print("Loot, touch inventory, clinic and medic passed")
	assert(g.grid.region.size==Vector2i(601,601))
	# Keep the doorway fixture clear of actors. Crowd collision has its own test.
	for person in g.guards:
		person.p = g.HOME+Vector2(person.id-3,7)
		person.body.position = g.pos(person.p)
	for room in g.roofs:
		g.player = room+Vector2(0,4)
		for step in 40: g.player = g.move_actor(g.player,Vector2(0,-.1))
		g.update_roofs()
		assert(g.current_room==room and not g.roofs[room].visible)
		g.player = room+Vector2(0,4)
		g.update_roofs()
		assert(g.roofs[room].visible)
	g.caches[g.ARMORY].items = {"Rifle":1,"Rifle rounds":12}
	g.player = g.ARMORY+Vector2(0,1)
	g.interact()
	g.advance_search(3)
	g.take(0)
	assert(g.unlocked and g.rifle and g.caches[g.ARMORY].items.size()==1)
	g.opened = null
	finger.position = g.weapon_button().get_center()
	g._input(finger)
	assert(not g.rifle)
	g.equip(true)
	g.clock = 220.0
	g.apply_light()
	assert(g.night() and g.lamp.light_energy>1)
	g.slot = "user://test-only.save"
	g.checkpoint()
	g.checkpoint()
	assert(g.save_status=="SAVED")
	var loaded = load("res://main.tscn").instantiate()
	loaded.slot = g.slot
	resume_saved(loaded)
	loaded.set_physics_process(false)
	assert(loaded.player==g.player and loaded.clock==g.clock)
	assert(loaded.recruited and loaded.clinic and loaded.rifle)
	assert(loaded.people==g.people and loaded.origins==g.origins and loaded.RESCUE==g.RESCUE)
	assert(loaded.enemies.size()==g.enemies.size() and loaded.caches.keys()==g.caches.keys())
	assert(loaded.caches[loaded.ARMORY].seen and loaded.caches[loaded.ARMORY].items=={"Rifle rounds":12})
	loaded.clock = 120
	loaded.apply_light()
	assert(not loaded.night() and loaded.lamp.light_energy<.1)
	loaded.hp = 10
	loaded.spawn(loaded.player)
	loaded._physics_process(.05)
	assert(loaded.result=="SIGNAL LOST" and not FileAccess.file_exists(g.slot))
	g.player = g.HOME
	g.guards[3].p = g.HOME
	g.assign_medic()
	assert(g.stationed)
	g.player = g.car_pos
	g.interact()
	assert(g.driving and not g.hero.visible)
	var before = g.player
	g.travel(Vector2.RIGHT,.1)
	assert(g.player.x>before.x and g.player==g.car_pos)
	for i in 30: g.travel(Vector2.UP,.016)
	assert(g.player.y>9.5)
	g.interact()
	assert(not g.driving and g.hero.visible)
	g.rounds[1] = 16
	g.reserve[1] = 3
	g.reload_gun()
	g.travel(Vector2.ZERO,2)
	assert(g.rounds[1]==19 and g.reserve[1]==0)
	g.food = 12
	g.energy = 2
	g.eat()
	assert(g.food==57 and g.energy==22)
	finger.position = g.radar_rect().get_center()
	g._input(finger)
	assert(g.map_open)
	var time_before = g.clock
	g._physics_process(.5)
	assert(g.clock==time_before)
	g._input(finger)
	assert(not g.map_open)
	g.checkpoint()
	var fresh = load("res://main.tscn").instantiate()
	fresh.slot = g.slot
	resume_saved(fresh)
	fresh.set_physics_process(false)
	assert(fresh.car_pos==g.car_pos and fresh.stationed and fresh.rounds==g.rounds and fresh.food==57)
	fresh.auto_save = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.slot))
	print("Truck, map, medic duty, hunger, reload and save passed")
	var ai = load("res://main.tscn").instantiate()
	ai.run_seed = 76
	ai.auto_save = false
	root.add_child(ai)
	ai.journey.choose(ai,0)
	ai.set_physics_process(false)
	for e in ai.enemies: e.body.queue_free()
	ai.enemies.clear()
	assert(not ai.clear_line(Vector2(4,9.65),Vector2(4,14)))
	ai.spawn(Vector2(4,9.65))
	ai.player = Vector2(4,14)
	ai.wave = 100
	for guard in ai.guards:
		guard.hp = 0
		guard.down = 90
	# Ambient listeners do not track a target moving behind them or behind a wall.
	var scout = ai.enemies[0]
	var original_spawn = scout.p
	scout.p = Vector2(0,15)
	scout.body.rotation.y = 0
	ai.player = Vector2(0,18)
	assert(ai.senses.perceive(ai,scout,.02)==null)
	ai.senses.noise(ai,ai.player,4.5)
	assert(ai.senses.perceive(ai,scout,.02)[0]==Vector2(0,18))
	ai.player = Vector2(-3,18)
	assert(ai.senses.perceive(ai,scout,.4)[0]==Vector2(0,18))
	assert(ai.senses.perceive(ai,scout,10.)==null)
	scout.body.rotation.y = PI
	assert(ai.senses.perceive(ai,scout,.02)[2])
	scout.p = Vector2(4,9.65)
	ai.player = Vector2(4,14)
	ai.senses.noise(ai,ai.player,4.8)
	assert(not ai.senses.perceive(ai,scout,.02)[2])
	assert(ai.senses.perceive(ai,scout,10.)==null)
	assert(not ai.senses.sees(ai,scout,Vector2(4,8)))
	scout.p = original_spawn
	scout.body.rotation.y = PI
	print("Sight cone, occluded footsteps, fixed sound locations and memory expiry passed")
	for i in 60: ai._physics_process(1.0/60)
	assert(ai.hp==100 and ai.enemies[0].mode=="idle")
	ai.senses.noise(ai,ai.player,15.)
	for i in 360:
		ai._physics_process(1.0/60)
		assert(not ai.inside_car(ai.enemies[0].p))
	assert(ai.hp<100)
	ai.enemies.clear()
	for guard in ai.guards: guard.hp = 100
	for i in 900:
		ai.defend(.033)
	print("Visits ",ai.guards.map(func(guard):return guard.visited.size()))
	assert(ai.guards[0].visited.size()>0)
	# An independent distress encounter can leave a zombie in a house.
	# Isolate the road impact so the assertion only covers this collision.
	for stray in ai.enemies: stray.body.queue_free()
	ai.enemies.clear()
	for guard in ai.guards:
		guard.p = Vector2(0,19+guard.id)
		guard.body.position = ai.pos(guard.p)
	ai.spawn(Vector2(10,11))
	assert(ai.enemies.size()==1 and ai.enemies[0].p==Vector2(10,11))
	ai.driving = true
	ai.player = ai.car_pos
	for i in 55:
		ai.travel(Vector2.RIGHT,.016)
		assert(ai.enemies.is_empty() or not ai.inside_car(ai.enemies[0].p))
	assert(ai.enemies.is_empty())
	ai.driving = false
	ai.player = Vector2(6,5)
	ai.interact()
	assert(ai.searching!=null)
	ai.shooting = true
	ai._physics_process(.02)
	assert(ai.searching==null and ai.opened==null)
	print("Vehicle collision, AI and interrupted search passed")
	assert(ai.shelters.size()==6)
	ai.shooting = false
	ai._physics_process(.55)
	ai.enemies.clear()
	ai.parts = 18
	for p in ai.shelters:
		ai.player = ai.gate(p)+Vector2.DOWN
		assert(ai.nav.get_point_path(Vector2i(ai.HOME),Vector2i(ai.player)).size()>1)
		assert(not ai.clear_at(ai.gate(p)))
		assert(ai.nav.get_point_path(Vector2i(ai.player),Vector2i(p)).is_empty())
		ai.spawn(ai.player+Vector2.DOWN)
		ai.interact()
		assert(not ai.forts[p].fixed)
		ai.enemies.clear()
		ai.interact()
		assert(ai.clear_at(ai.gate(p)))
		assert(ai.nav.get_point_path(Vector2i(ai.player),Vector2i(p)).size()>1)
		ai.player = p
		ai.follow()
		ai.interact()
		assert(ai.camp==p and ai.flag.visible)
	assert(ai.parts==0)
	ai.interact()
	assert(ai.managing)
	ai.improve(4)
	assert(ai.level(4)==0)
	ai.parts = 50
	finger.position = ai.fort_rect(4).get_center()
	ai._input(finger)
	assert(ai.level(4)==1)
	for k in [4,4,4,2,0,1,3]: ai.improve(k)
	assert(ai.level(4)==3 and ai.level(3)==0 and ai.parts==38)
	ai.improve(6)
	assert(ai.level(6)==1)
	ai.production(90)
	assert(ai.parts==36 and ai.stash.Parts==5 and ai.build_parts()==41)
	assert(ai.stash.Food>0 and ai.stash.Medkit>0)
	ai.take(-1)
	assert(ai.parts==41 and ai.stash.is_empty())
	finger.position = ai.fort_rect(9).get_center()
	ai._input(finger)
	assert(not ai.managing and ai.energy==ai.skills.max_energy(ai) and ai.energy>100)
	assert(ai.ui_font.has_char(0x0e01))
	assert(ai.thai("[E]  REPAIR GATE / 3 PARTS")=="[E]  ซ่อมประตู  /  อะไหล่ 3 ชิ้น")
	ai.gear.Helmet = 1
	ai.gear.Vest = 1
	ai.toggle_pack()
	ai.drop_slot(8,32)
	ai.drop_slot(9,33)
	assert(ai.protection()==3)
	finger.position = ai.bag_rect(6).get_center()
	ai._input(finger)
	finger.position = ai.bag_rect(16).get_center()
	finger.pressed = false
	ai._input(finger)
	assert(ai.stash.Parts==41 and ai.parts==0)
	ai.drop_slot(16,10)
	assert(ai.stash.is_empty() and ai.parts==41 and ai.pockets[10]=="Parts")
	ai.deposit("Parts")
	ai.toggle_pack()
	ai.slot = "user://island-test.save"
	ai.checkpoint()
	var reload_game = load("res://main.tscn").instantiate()
	reload_game.slot = ai.slot
	resume_saved(reload_game)
	reload_game.auto_save = false
	assert(reload_game.camp==ai.camp and reload_game.flag.visible)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ai.slot))
	assert(reload_game.protection()==3 and reload_game.stash.Parts==41 and reload_game.pockets[10]=="Parts")
	assert(reload_game.level(4)==3 and reload_game.level(0)==1)
	for p in ai.shelters: assert(reload_game.clear_at(ai.gate(p)))
	print("All compounds, repairs, claims, production, touch UI and restore passed")
	var village = load("res://main.tscn").instantiate()
	village.run_seed = 76
	village.auto_save = false
	root.add_child(village)
	village.journey.choose(village,0)
	village.set_physics_process(false)
	village.enemies.clear()
	var site = village.SITES[2]
	village.player = village.gate(site)+Vector2.DOWN
	village.parts = 50
	village.interact()
	village.player = site
	village.interact()
	for building in [0,1,2,3,4,5,6]: village.improve(building)
	assert(village.guards.size()==7 and village.members().is_empty())
	for i in 3:
		var person = village.guards[4+i]
		person.p = site+Vector2(-i,1)
		person.body.position = village.pos(person.p)
		person.need = ""
		person.hp = 100
		village.give_order(person,"base")
	village.guards[6].hp = 56
	var farmer = village.guards[4]
	var tired = village.guards[5]
	var patient = village.guards[6]
	for i in 210: village.defend(.05)
	assert(farmer.active and farmer.life.job==1 and farmer.p.distance_to(farmer.life.focus)<2.5)
	assert(patient.active and patient.life.job==0 and patient.hp>56)
	assert(tired.active and tired.life.job==6 and tired.life.energy>17)
	var start_food = village.stash.get("Food",0)
	for i in 375: village.defend(.05)
	assert(village.stash.get("Food",0)>start_food and farmer.life.work>0)
	for k in [2,3,4,5,7,8]:
		for member in village.guards:
			village.end_shift(member)
			if member!=farmer:
				member.hp = 0
				member.down = 500
		farmer.life.preference = k
		farmer.life.energy = 90
		farmer.life.food = 80
		for i in 300:
			village.defend(.05)
			if farmer.active: break
		assert(farmer.active and farmer.life.job==k)
	village.spawn(farmer.p+Vector2.UP,true)
	village.defend(.05)
	assert(not farmer.active and farmer.body.get_node("Gun").visible)
	finger.pressed = true
	finger.position = village.team_button().get_center()
	village._input(finger)
	assert(village.team_open)
	finger.position = village.member_row(0).get_center()
	village._input(finger)
	assert(farmer.life.preference==-1)
	village.xp[0] = 24
	village.slot = "user://life-test.save"
	village.checkpoint()
	var saved = load("res://main.tscn").instantiate()
	saved.slot = village.slot
	resume_saved(saved)
	saved.auto_save = false
	assert(saved.rank_of(saved.xp[0])==3 and saved.guards[4].life==farmer.life)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saved.slot))
	print("Residents, tasks, needs, interruptions, skills and saves passed")
	var fighter = load("res://main.tscn").instantiate()
	fighter.run_seed = 76
	fighter.auto_save = false
	root.add_child(fighter)
	fighter.journey.choose(fighter,0)
	fighter.set_physics_process(false)
	fighter.enemies.clear()
	fighter.defend(1.2)
	for member in fighter.guards: assert(not member.body.get_node("Gun").visible)
	var weapons = {}
	for point in fighter.caches:
		for k in fighter.caches[point].items:
			if k in fighter.CLOSE: weapons[k] = point
	assert(weapons.size()==fighter.CLOSE.size()-1)
	for where in weapons:
		if where in fighter.owned: continue
		assert(approach(fighter,weapons[where]))
		fighter.follow()
		fighter.interact()
		fighter.advance_search(4)
		assert(fighter.container_items().has(where))
		fighter.take(-1)
		assert(fighter.carried()[where]==1)
	fighter.player = fighter.HOME
	fighter.hero.position = fighter.pos(fighter.player)
	for item in fighter.CLOSE:
		fighter.choose_weapon(item)
		assert(fighter.selected==item)
		if item!="Fists": assert(not fighter.holsters[item].visible and fighter.hand_models[item].visible)
		fighter.spawn(fighter.player+Vector2.RIGHT)
		var enemy = fighter.enemies.back()
		enemy.hp = 6
		var before_energy = fighter.energy
		fighter.fire(Vector2.RIGHT)
		var period = fighter.CLOSE[item][2]
		fighter.animate_player(period*.2,0)
		if item!="Fists":
			assert(not fighter.holsters[item].visible)
			var tool = fighter.hand_models[item]
			assert(tool.position.is_equal_approx(fighter.hero.get_meta("limbs")[5].position))
			assert(absf(fighter.hero.get_node("Coat").rotation.y)>.1)
		assert(enemy.hp==6 and fighter.energy<before_energy)
		fighter.animate_player(period*.3,0)
		assert(enemy.hp==6-fighter.CLOSE[item][1])
		if fighter.loadout.GRIPS[item][2]>0:
			var support = fighter.hand_models[item].transform*Vector3(0,0,-fighter.loadout.GRIPS[item][2])
			assert(support.is_equal_approx(fighter.hero.get_meta("limbs")[2].position))
		fighter.animate_player(period*.6,0)
		assert(fighter.swing_time==0 and not fighter.hero.get_node("Gun").visible)
		if item!="Fists":
			assert(fighter.hand_models[item].visible)
			fighter.enemies.clear()
			fighter.animate_player(3.,0.)
			assert(fighter.holsters[item].visible and not fighter.hand_models[item].visible)
		fighter.enemies.clear()
		fighter.cooldown = 0
	fighter.choose_weapon("Bat")
	fighter.player = Vector2(4,8.55)
	fighter.spawn(Vector2(4,10.31))
	fighter.fire(Vector2.DOWN)
	fighter.animate_player(.7,0)
	assert(fighter.enemies[0].hp==2)
	fighter.slot = "user://swing-test.save"
	fighter.checkpoint()
	var again = load("res://main.tscn").instantiate()
	again.slot = fighter.slot
	resume_saved(again)
	again.auto_save = false
	assert(again.hand_models.Bat.visible)
	assert(again.selected=="Bat" and again.owned==fighter.owned and again.carried().Pistol==fighter.carried().Pistol)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fighter.slot))
	print("Unarmed start, looting, melee contact, cover, holstering and saves passed")
	var talents = {}
	var abilities = {}
	var regions = {}
	var before_profiles = fighter.people.duplicate(true)
	for draw_id in range(70,105):
		fighter.run_seed = draw_id
		fighter.people.clear()
		fighter.origins.clear()
		fighter.roll_survivors()
		var unique_names = {}
		var unique_perks = {}
		for id in 8:
			var person = fighter.people[id]
			unique_names[person.name] = true
			if id>0:
				unique_perks[person.perk] = true
				abilities[person.perk] = true
			else: talents[person.perk] = true
		assert(unique_names.size()==8 and unique_perks.size()==7)
		regions[fighter.start_region] = true
		for pt in fighter.origins:
			assert(fighter.clear_at(pt) and not fighter.inside_car(pt) and fighter.room_at(pt)==null)
			assert(fighter.grid.get_point_path(Vector2i(pt),Vector2i(fighter.HOME)).size()>0)
		assert(fighter.road_clear(fighter.car_pos))
		if draw_id==76: assert(fighter.people==before_profiles)
	assert(abilities.size()==9 and talents.size()==6 and regions.size()==7)
	assert(saved.people==village.people and saved.guards[6].home==village.guards[6].home)
	assert(fighter.district_sites.size()==6)
	for district in fighter.district_sites:
		for home in district:
			assert(fighter.clear_at(home+Vector2(0,4)))
	print("35 rolls, unique names and traits, safe spawns in seven regions and saved identities passed")
	# Start from the actual entry screen, use touch and keyboard, then resume.
	var trip = load("res://main.tscn").instantiate()
	trip.run_seed = 137
	trip.auto_save = false
	root.add_child(trip)
	trip.set_physics_process(false)
	assert(trip.journey.choosing and trip.guards.is_empty() and trip.hero==null)
	var picks = trip.journey.candidates
	assert(picks.size()==1)
	finger.pressed = true
	finger.position = trip.journey.rect(trip,0).get_center()
	for i in 72:
		var previous = picks[0]
		trip._input(finger)
		assert(previous.name!=picks[0].name and previous.face!=picks[0].face and previous.perk!=picks[0].perk)
		assert(trip.journey.story(picks[0]).size()==3)
		for other in trip.people.slice(1):
			assert(other.name!=picks[0].name and other.face!=picks[0].face and other.coat!=picks[0].coat)
	finger.position = trip.journey.rect(trip,1).get_center()
	trip._input(finger)
	assert(trip.people[0]==picks[0] and trip.members().is_empty() and trip.owned.is_empty())
	var initial_size = trip.camera.size
	for i in 2:
		finger.index = i
		finger.position = Vector2(400+i*480,310)
		trip._input(finger)
	drag.index = 1
	drag.position = Vector2(680,310)
	trip._input(drag)
	assert(trip.camera.size>initial_size*1.5 and trip.fingers.is_empty())
	finger.pressed = false
	for i in 2:
		finger.index = i
		trip._input(finger)
	assert(trip.pinch.is_empty())
	finger.pressed = true
	finger.index = 0
	trip.set_zoom(1.)
	trip.enemies.clear()
	for person in trip.guards:
		assert(not person.joined and person.p.distance_to(trip.player)>=13)
	for person in trip.guards:
		trip.player = person.p
		trip.hero.position = trip.pos(trip.player)
		key.keycode = KEY_T
		trip._input(key)
		assert(trip.journey.talking==person)
		var dialog_time = trip.clock
		trip._physics_process(.3)
		assert(trip.clock==dialog_time)
		if person.need!="":
			trip.journey.answer(trip,0)
			assert(not person.joined)
			trip.kits = 1
			trip.meals = 1
			trip.journey.answer(trip,2)
			assert(person.need=="" and trip.kits+trip.meals==1)
		finger.position = trip.journey.button(trip,0).get_center()
		trip._input(finger)
		assert(person.joined and person.order=="follow")
		key.keycode = KEY_2
		trip._input(key)
		assert(person.order=="wait" and trip.journey.talking==null)
	assert(trip.members().size()==7)
	var ally = trip.guards[0]
	trip.player = Vector2(6,5)
	ally.p = Vector2(6,11)
	trip.give_order(ally,"follow")
	for i in 120:
		trip.orders(ally,.04)
		assert(trip.clear_at(ally.p) and not trip.inside_car(ally.p))
	assert(ally.p.distance_to(trip.player)<1.5)
	trip.give_order(ally,"scout")
	# Progress survives a real input choice and reload.
	var rate = 1.35 if picks[0].keen==4 else .75 if picks[0].weak==4 else 1.
	assert(trip.xp.size()==5 and is_equal_approx(trip.xp[4],trip.skills.initial(picks[0])[4]+28.*rate))
	for tile in 12:
		var mesh = trip.tailor.cast.sculpt(tile,true)
		var bounds = Rect2(Vector2(tile%4,int(tile/4))*362,Vector2(362,362)).grow(-16)
		for uv in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
			assert(bounds.has_point(uv*trip.tailor.cast.ATLAS.get_size()))
	var ids = {}
	for entry in trip.people:
		assert(not ids.has(entry.face))
		ids[entry.face] = true
	for person in trip.guards:
		var face = person.body.get_node("Head").mesh
		assert(face!=trip.hero.get_node("Head").mesh)
		assert(face.surface_get_array_len(0)>1000)
	trip.skills.award(trip,3,80)
	assert(trip.rank_of(trip.xp[3])==7)
	key.keycode = KEY_C
	trip._input(key)
	finger.position = trip.skills.toggle_rect(trip).get_center()
	trip._input(finger)
	assert(trip.skills.shown)
	finger.position = trip.skills.story_rect(trip).get_center()
	trip._input(finger)
	assert(trip.skills.history)
	trip._input(finger)
	assert(not trip.skills.history)
	finger.position = trip.skills.row(trip,3).get_center()
	trip._input(finger)
	finger.position = trip.skills.select_rect(trip,0).get_center()
	trip._input(finger)
	var expected_path = 1+trip.skills.path(trip.people[0],3,0)
	assert(trip.skills.branches[3]==expected_path)
	key.keycode = KEY_E
	trip._input(key)
	assert(trip.skills.branches[3]==expected_path)
	trip.skills.award(trip,3,12)
	assert(trip.xp[3]==56 and trip.skills.mastery[3]>=8)
	key.keycode = KEY_RIGHT
	trip._input(key)
	assert(trip.skills.page==1)
	trip.skills.award(trip,0,80,ally)
	finger.position = trip.skills.row(trip,0).get_center()
	trip._input(finger)
	finger.position = trip.skills.select_rect(trip,1).get_center()
	trip._input(finger)
	assert(ally.life.branches[0]==1+trip.skills.path(ally.bio,0,1))
	trip.skills.award(trip,0,12,ally)
	assert(ally.life.mastery[0]>=8 and trip.skills.branches[0]==0)
	for member in trip.guards:
		assert(member.body.get_meta("face")==member.bio.face)
		assert(member.body.get_meta("shape")!=trip.hero.get_meta("shape"))
		for field in 5:
			assert(trip.skills.path(member.bio,field,0)!=trip.skills.path(member.bio,field,1))
	key.keycode = KEY_C
	trip._input(key)
	trip.set_zoom(1.72)
	trip.slot = "user://solo17-test.save"
	trip.checkpoint()
	var replay = load("res://main.tscn").instantiate()
	replay.slot = trip.slot
	resume_saved(replay)
	replay.auto_save = false
	assert(not replay.journey.choosing and replay.people==trip.people)
	assert(is_equal_approx(replay.zoom,1.72))
	assert(replay.journey.story(replay.people[0])==trip.journey.story(trip.people[0]))
	print("One-at-a-time reroll, pinch, saved story and continue menu passed")
	assert(replay.members().size()==7 and replay.guards[0].order=="scout" and replay.guards[1].order=="wait")
	assert(replay.SITES==trip.SITES)
	assert(replay.skills.mastery==trip.skills.mastery)
	assert(replay.guards[0].life.mastery==ally.life.mastery and replay.guards[0].life.branches==ally.life.branches)
	assert(replay.xp==trip.xp and replay.skills.branches==trip.skills.branches)
	var new_game = load("res://main.tscn").instantiate()
	new_game.slot = trip.slot
	root.add_child(new_game)
	finger.position = new_game.journey.rect(new_game,1).get_center()
	new_game._input(finger)
	assert(new_game.journey.replace_save and new_game.hero==null)
	finger.position = new_game.journey.rect(new_game,1).get_center()
	new_game._input(finger)
	assert(new_game.journey.confirm and new_game.read_run()[25]==trip.run_seed)
	finger.position = new_game.journey.rect(new_game,0).get_center()
	new_game._input(finger)
	assert(not new_game.journey.confirm and new_game.read_run()[25]==trip.run_seed)
	for i in 2:
		finger.position = new_game.journey.rect(new_game,1).get_center()
		new_game._input(finger)
	assert(new_game.hero!=null and new_game.read_run()[25]==new_game.run_seed)
	new_game.pause_game()
	assert(new_game.waiting and new_game.save_status=="SAVED")
	finger.position = new_game.pause_rect(0).get_center()
	new_game._input(finger)
	assert(not new_game.waiting)
	new_game.auto_save = false
	new_game.queue_free()
	print("New game cancel, overwrite confirmation, pause and resume passed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(trip.slot))
	print("Character selection, seven dialogues, needs, recruitment, commands and resume passed")
	for base in trip.SITES:
		trip.player = base
		trip.repair(base,true)
		trip.camp = base
		trip.parts = 100
		var fort = trip.forts[base]
		for j in fort.slots: trip.improve(j)
		assert(fort.levels.size()==fort.slots)
		var origin = Vector2i(base)
		assert(not trip.nav.get_point_path(origin,Vector2i(trip.gate(base)+Vector2.DOWN)).is_empty())
		for door in fort.doors: assert(not trip.nav.get_point_path(origin,Vector2i(door)).is_empty())
		for wall in fort.dividers: assert(not trip.clear_at(wall))
		for j in fort.slots:
			var focus = trip.pad_at(base,j)
			var target = trip.open_spot(focus+Vector2(0,2),focus)
			assert(not trip.nav.get_point_path(origin,Vector2i(target)).is_empty())
	print("All six compounds with full facilities have reachable entrances, interior doors and work positions")
	# Large deltas, moving targets, door jambs and turning the vehicle.
	var w = replay
	w.set_physics_process(false)
	w.enemies.clear()
	for walker in w.guards:
		walker.p = Vector2(-7+walker.id,17)
		walker.in_car = false
	w.player = Vector2(0,14)
	w.car_pos = Vector2(4,11)
	w.truck.rotation.y = -PI/2
	w.refresh_vehicle()
	w.spawn(Vector2(2,14))
	var zombie = w.enemies[0]
	var stop = w.move_actor(w.player,Vector2(12,0))
	assert(stop.x<1.4 and stop.x>1.2 and stop.distance_to(zombie.p)>=.62)
	for i in 30:
		zombie.p = w.move_actor(zombie.p,zombie.p.direction_to(w.player)*.1,zombie.body)
		assert(zombie.p.distance_to(w.player)>=.619)
	var buddy = w.guards[0]
	buddy.p = Vector2(0,16)
	assert(w.move_actor(w.player,Vector2(0,6)).y<15.4)
	w.move_member(buddy,Vector2(0,-.75))
	assert(buddy.p.y>=w.player.y+.62)
	assert(w.move_actor(Vector2(0,11),Vector2(12,0)).x<2.13)
	assert(w.move_actor(Vector2(4,14),Vector2(0,-8)).y>12.2)
	assert(w.move_actor(Vector2(-5,11),Vector2(0,-6)).y>9.8)
	assert(w.rocks.size()>100)
	var measurements = 0
	for rock in w.rocks:
		var shape = w.terrain.cells[Vector2i(rock[0])].filter(func(r):return r[0]==rock[0])[0]
		for j in 2:
			var unit = Vector2.from_angle(shape[1]+j*PI/2)
			var edge_point = rock[0]+unit*(shape[2][j]+w.RADIUS)
			if not w.floor_clear(edge_point+unit*.03): continue
			assert(not w.floor_clear(edge_point-unit*.015))
			measurements += 1
	assert(measurements>100)
	print("Boulder long/short axis checks passed: ",measurements)
	for rock in w.rocks:
		assert(not w.clear_at(rock[0]))
		assert(not w.truck_clear(rock[0],.65,false))
		assert(w.move_actor(rock[0]-Vector2(3,0),Vector2(6,0)).x<rock[0].x)
	w.driving = true
	w.car_pos = Vector2(0,19)
	w.player = w.car_pos
	zombie.p = Vector2(5,19)
	w.travel(Vector2.RIGHT,1.)
	assert(w.car_pos.x>4. and zombie not in w.enemies)
	assert(w.enemies.is_empty())
	buddy.p = w.car_pos+Vector2(0,1.4)
	w.drive_step(Vector2.UP,.05)
	assert(w.truck_clear(w.player,w.truck.rotation.y))
	assert(buddy.p.distance_to(w.car_pos)>1.3)
	print("Distinct meshes, skill choices, crowd, wall, rock and vehicle sweeps passed")
	# Exercise all four combat paths and the twelve facility-bound professions.
	var training = w.skills
	w.driving = false
	w.player = Vector2(0,15)
	w.enemies.clear()
	w.spawn(Vector2(1,15))
	w.spawn(Vector2(2,15))
	var first_foe = w.enemies[0]
	var second_foe = w.enemies[1]
	training.branches[0] = 2
	training.mastery[0] = 56
	training.follow_through(w,null,first_foe,w.player,true)
	assert(second_foe.hp==1)
	training.branches[3] = 1
	training.mastery[3] = 56
	training.follow_through(w,null,first_foe,w.player,false)
	assert(second_foe.stagger>=.75)
	var group = trip.skills
	for occupation in 6:
		trip.people[0].job = occupation
		for spec in [1,2]:
			group.branches[4] = spec
			group.mastery[4] = 56
			var option = group.TRADES[occupation][spec-1]
			var facility = option[1]
			var record = trip.forts[trip.camp].levels
			var previous = record.get(facility,0)
			trip.energy = 0
			trip.xp[4] = 0
			record[facility] = 0
			var inventory = [trip.stash.get("Food",0),trip.stash.get("Medkit",0),trip.stash.get("Parts",0),trip.stash.get("Rifle rounds",0),trip.energy]
			group.output_bonus(trip)
			assert(inventory==[trip.stash.get("Food",0),trip.stash.get("Medkit",0),trip.stash.get("Parts",0),trip.stash.get("Rifle rounds",0),trip.energy])
			record[facility] = 1
			group.output_bonus(trip)
			var item = ["Food","Medkit","Parts","Rifle rounds","Recovery"].find(option[2])
			assert([trip.stash.get("Food",0),trip.stash.get("Medkit",0),trip.stash.get("Parts",0),trip.stash.get("Rifle rounds",0),trip.energy][item]>inventory[item])
			record[facility] = previous
	print("Mastery attacks and facility requirements of all twelve trade paths passed")
	city_test(g)
	road_test(w)
	test_inheritance(w)
	stability_21()
	var world23 = load("res://main.tscn").instantiate()
	world23.run_seed = 76
	world23.auto_save = false
	root.add_child(world23)
	world23.journey.choose(world23,0)
	world23.set_physics_process(false)
	roads_23(world23)
	print("All checks passed")
	quit()

func test_inheritance(w):
	w.enemies.clear()
	w.wave = 99.
	w.clock = 120
	w.hp = 1
	w.grace = 0.
	w.kits = 3
	w.player = w.HOME+Vector2(0,5)
	w.hero.position = w.pos(w.player)
	w.camp = w.SITES[0]
	w.repair(w.camp,true)
	for g in w.guards:
		g.joined = false
		g.p = w.HOME+Vector2(g.id,15)
		g.body.position = w.pos(g.p)
		g.in_car = false
		g.hp = 100
		g.order = "free"
	var next = w.guards[2]
	next.p = w.free_place(w.camp,next.body)
	next.body.position = w.pos(next.p)
	next.life.branches[0] = 2
	next.life.shots = 56
	next.life.mastery[0] = 35.
	next.hp = 73
	next.need = ""
	w.give_order(next,"wait")
	w.give_order(w.guards[1],"wait")
	assert(w.succession.choose(w)==next)
	w.spawn(w.player+Vector2.RIGHT*.72)
	var name_before = w.people[0].name
	w.slot = "user://inherit19-test.save"
	w.auto_save = true
	w._physics_process(.01)
	assert(w.result=="" and w.people[0].name==next.title)
	assert(w.hero.get_meta("face")==next.bio.face and w.hp==73)
	assert(w.succession.memorial==[name_before] and next.order=="retired")
	assert(w.skills.branches[0]==2 and w.skills.mastery[0]==35. and w.xp[0]==56)
	assert(w.succession.choose(w)==null and w.kits==3)
	assert(w.lamp.get_parent()==w.hero and w.torch.get_parent()==w.hero)
	var copy = load("res://main.tscn").instantiate()
	copy.slot = w.slot
	resume_saved(copy)
	copy.set_physics_process(false)
	assert(copy.people[0]==w.people[0] and copy.hero.get_meta("face")==next.bio.face)
	copy.defend(22.)
	assert(copy.guards[next.id].order=="retired" and not copy.guards[next.id].body.visible)
	assert(copy.skills.mastery==w.skills.mastery and copy.kits==w.kits)
	assert(copy.transfer.valid(copy.read_run()))
	copy.auto_save = false
	w.auto_save = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.slot))
	copy.queue_free()
	print("Succession, outside member exclusion, identity, specialist XP and reload passed")

func road_test(w):
	w.driving = true
	w.truck.rotation.y = -PI/2
	for speed in [1.,3.,10.]:
		w.enemies.clear()
		w.player = Vector2(0,19)
		w.car_pos = w.player
		w.velocity = Vector2.RIGHT*speed
		w.spawn(w.player+Vector2.RIGHT*1.93)
		var foe = w.enemies[0]
		w.drive_step(Vector2.RIGHT*speed/12.,.09)
		if speed<2: assert(foe.hp==2 and not w.inside_car(foe.p))
		elif speed<5: assert(foe.hp==1 and not w.inside_car(foe.p))
		else: assert(foe.hp<=0 and w.enemies.is_empty())
	w.velocity = Vector2.ZERO
	w.driving = false
	w.car_pos = Vector2(4,11)
	w.refresh_vehicle()
	print("Stationary contact, low and high speed vehicle hits passed")

func city_test(w):
	w.pack = false
	w.searching = null
	w.auto_save = false
	w.driving = false
	w.opened = null
	w.enemies.clear()
	var city = w.city
	print("blocks ", city.buildings.size()," storeys ",city.levels.size()," stairs ",city.stairways.size()," caches ",w.caches.size())
	var errors = 0
	for pt in city.levels:
		var data = city.levels[pt]
		var start = pt+Vector2(0,data.z-2)
		if data.storey==0 and w.nav.get_point_path(Vector2i(w.HOME),Vector2i(start)).is_empty():
			print("NO entrance ",pt)
			errors += 1
		for key in w.caches:
			if w.caches[key].room!=pt: continue
			var reachable = false
			for j in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				var q = key+j
				if not w.floor_clear(q) or w.nav.get_point_path(Vector2i(start),Vector2i(q)).is_empty(): continue
				w.player = q
				if w.nearest_loot()==key and city.stairs(q)==null:
					reachable = true
					break
			if not reachable:
				if errors<100: print("cache unreachable ",key-pt," ",w.caches[key].kind," ",pt," ",data.kind)
				errors += 1
		for dir in [1,-1]:
			var at = pt+Vector2(dir*(data.x-1),data.z-2)
			if not city.stairways.has(at): continue
			var q = at-Vector2(dir,0)
			if w.nav.get_point_path(Vector2i(start),Vector2i(q)).is_empty():
				print("stairs unreachable ",at," ",data.kind)
				errors += 1
			w.player = q
			w.follow()
			w.interact()
			if w.current_room!=city.stairways[at].to:
				print("STAIR DEST ",w.current_room, " vs ",city.stairways[at].to)
				errors += 1
	print("errors ",errors)
	assert(errors==0 and city.upper_serial==36)
func stability_21():
	var w = load("res://main.tscn").instantiate()
	w.run_seed = 76
	w.auto_save = false
	w.slot = "user://stability21.save"
	root.add_child(w)
	w.journey.choose(w,0)
	w.set_physics_process(false)
	w.enemies.clear()
	w.wave = 900.
	assert(w.fleet.parked.size()>=3)
	var types = [0]
	for c in w.fleet.parked:
		if c.kind not in types: types.append(c.kind)
		assert(w.inside_car(c.p) and not w.truck_clear(c.p,c.yaw,false))
	assert(types.size()==4)
	var original_pos = w.car_pos
	w.player = original_pos+Vector2.DOWN*1.4
	w.interact()
	assert(w.driving)
	var health = w.hp
	w.spawn(original_pos+Vector2.DOWN*1.34)
	w.enemies.back().body.rotation.y = 0
	w._physics_process(.03)
	assert(w.fleet.hp==141 and w.hp==health)
	w.enemies.clear()
	w.parts = 200
	w.fleet.damage(w,200)
	w.drive_step(Vector2.RIGHT,.1)
	assert(w.car_pos==original_pos and w.fleet.hp==0)
	w.fleet.repair(w)
	assert(w.fleet.hp==30 and w.parts==199)
	w.interact()
	assert(not w.driving)
	var c = w.fleet.parked[0]
	w.player = w.free_place(c.p,w.hero)
	w.interact()
	assert(w.driving and w.fleet.kind==c.kind and w.fleet.parked[0].hp==30)
	w.interact()
	w.player = Vector2(0,14)
	var buddy = w.guards[5]
	buddy.p = Vector2(0,14.7)
	buddy.need = "med"
	for j in 15:
		w.travel(Vector2.DOWN,.032)
		w.defend(.032)
		assert(buddy.p.distance_to(w.player)>=.619)
	assert(w.player.y>15.7 and absf(buddy.p.x)>.6)
	w.walking = Vector2.ZERO
	w.owned = ["Hammer","Pistol"]
	w.choose_weapon("Hammer")
	w.choose_weapon("Pistol")
	w.rounds[0] = 1
	w.reserve[0] = 0
	w.fire(Vector2.RIGHT)
	assert(w.selected=="Hammer" and w.notice.begins_with("กระสุนหมด") and not w.hero.get_node("Gun").visible)
	w.cooldown = 0
	w.fire(Vector2.RIGHT)
	assert(w.swing_key=="Hammer" and w.swing_time>0)
	w.animate_player(.7,0.)
	var key = find_cache(w,Vector2(6,6),"VANITY")
	assert(approach(w,key))
	w.caches[key].items = {"Bandage":1}
	assert(w.marker_visible(key))
	w.interact()
	w.advance_search(4.)
	assert(w.opened==key and not w.marker_visible(key))
	w.opened = null
	assert(w.nearest_loot()==key)
	w.interact()
	w.take(-1)
	assert(w.nearest_loot()!=key)
	w.auto_save = true
	var touch = InputEventScreenTouch.new()
	touch.pressed = true
	var operator = w.guards[6]
	w.parts = 500
	for index in [0,1,4,5,3,2]:
		var site = w.SITES[index]
		w.repair(site,true)
		w.player = site
		w.claim(site)
		w.managing = true
		w.give_order(operator,"base")
		var f = w.forts[site]
		for i in f.slots:
			touch.position = w.fort_rect(i).get_center()
			w._input(touch)
			assert(w.level(i)==1)
			var previous = f.models[i]
			w.end_shift(operator)
			w.begin_shift(operator,i)
			operator.p = operator.life.target
			operator.body.position = w.pos(operator.p)
			w.defend(.04)
			assert(operator.active)
			for j in 2:
				w._input(touch)
				assert(operator.active and f.models[i]==previous and not previous.is_queued_for_deletion())
				w.defend(.04)
			assert(w.level(i)==3 and w.save_status=="SAVED")
		w.managing = false
	w.managing = true
	touch.position = w.fort_rect(11).get_center()
	w._input(touch)
	assert(not w.managing and w.radio_contact()!=null and w.radio_delay>0)
	var copy = load("res://main.tscn").instantiate()
	copy.slot = w.slot
	resume_saved(copy)
	copy.auto_save = false
	assert(copy.fleet.save()==w.fleet.save() and copy.radio_id==w.radio_id)
	assert(copy.camp==w.camp and copy.fort_save()==w.fort_save())
	assert(copy.caches[key].seen and not copy.marker_visible(key))
	copy.defend(.03)
	test_22(copy)
	w.auto_save = false
	w.queue_free()
	copy.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.slot))
	print("0.21 stability: 78 construction steps, active workers, radio, reload, cars, yielding, loot and ammo passed")

func test_22(w):
	var t = w.transfer
	var data = w.read_run()
	var code = t.encode(data)
	assert(t.valid(data))
	assert(t.decode(code)==data)
	assert(t.decode(code.left(code.length()-8)).is_empty())
	assert(t.decode("LF22.400.bogus.missing").is_empty())
	var bad = data.duplicate(true)
	bad[17][9][0] = 404
	assert(t.decode(t.encode(bad)).is_empty())
	assert(w.read_run()==data)
	assert(w.fleet.shop.bodies.size()==4)
	for k in 4:
		var panel = w.fleet.shop.bodies[k]
		assert(panel.get_surface_count()==1)
		var dim = panel.get_aabb()
		assert(dim.end.x<.95 and dim.end.z<1.6 and dim.position.z> -1.6)
		assert(panel.surface_get_array_len(0)>1000)
	var axle = w.truck.get_child(0)
	assert(w.truck.get_child_count()==2 and axle.mesh==w.truck.get_child(1).mesh)
	var before = axle.rotation.x
	w.fleet.turn_wheels(w,.116)
	assert(not is_equal_approx(before,axle.rotation.x))
	w.driving = true
	w.fleet.hp = 90
	w.clock = 15.
	w.apply_light()
	assert(w.fleet.headlight.visible)
	w.driving = false
	w.apply_light()
	assert(not w.fleet.headlight.visible)
	w.hp = 96
	w.senses.quiet = true
	w.stride(w.hero,.09,.37)
	assert(w.hero.position.y<-.14)
	w.senses.quiet = false
	w.energy = 1
	w.stride(w.hero,.09,0.)
	assert(w.hero.get_node("Coat").rotation.x<-.11)
	w.motion.soil(w.hero,13,100)
	assert(w.hero.get_node("Coat").material_override!=w.guards[0].body.get_node("Coat").material_override)
	assert(w.hero.get_node("Head").material_override.get_shader_parameter("injury")>.85)
	w.energy = 110
	w.owned = ["Hammer","Axe","Bat","Knife","Machete","Pipe","Spade","Crowbar"]
	w.enemies.clear()
	for kind in w.CLOSE:
		w.choose_weapon(kind)
		w.energy = 110
		for i in 3:
			w.begin_swing(Vector2.LEFT,kind)
			assert(w.motion.chain==i)
			var duration = w.CLOSE[kind][2]
			w.animate_player(duration*.44,0.)
			assert(w.hero.get_node("Coat").transform.is_finite())
			if kind!="Fists":
				var tool = w.hand_models[kind]
				assert(tool.position.is_equal_approx(w.hero.get_meta("limbs")[5].position))
				if w.loadout.GRIPS[kind][2]>0:
					var other = tool.transform*Vector3(0,0,-w.loadout.GRIPS[kind][2])
					assert(other.is_equal_approx(w.hero.get_meta("limbs")[2].position))
			w.animate_player(duration*.56+.001,0.)
			assert(w.swing_time<=0.)
		assert(w.motion.bonus_push()>1.)
		w.animate_player(.7,0.)
		assert(w.motion.window<=0.)
	print("0.22: checkpoint transfer (",code.length()," chars), body panels, wheels, lights, injury, stealth and 27 combo poses passed")

func roads_23(w):
	var a = w.city.avenues
	var towns = w.townsfolk
	assert(towns.people.size()==8 and a.additions.size()==12 and towns.groups.size()==4)
	var open = w.openings
	var door = open.entries[Vector2(6,9)]
	w.player = Vector2(6,10.34)
	assert(open.nearby(w)==door and open.flip(w,door))
	assert(w.nav.is_point_solid(Vector2i(6,9)) and not w.clear_line(w.player,Vector2(6,8)))
	assert(w.move_actor(w.player,Vector2(0,-1.8)).y>9.74)
	assert(open.flip(w,door) and w.clear_line(w.player,Vector2(6,8)))
	w.player = Vector2(6,9)
	assert(not open.flip(w,door))
	var check = open.entries.values().filter(func(e):return e.window)
	assert(check.size()>=12)
	var window = check[0]
	w.player = window.at+Vector2(0,1.1)
	assert(open.nearby(w)==window)
	var press = InputEventKey.new()
	press.pressed = true
	press.keycode = KEY_V
	w._input(press)
	assert(window.open)
	open.tick(w,.42)
	press.keycode = KEY_U
	w._input(press)
	open.tick(w,.57)
	assert(w.player.y<window.at.y and w.floor_clear(w.player))
	print("Openings passed: ",open.entries.size()," doors and sashes")
	w.enemies.clear()
	for f in towns.groups:
		assert(f.car>=0)
		f.state = "truce"
		w.player = f.base+Vector2(1,12)
		var driver = f.members[1]
		var route = []
		var start = f.goods
		var item = w.cache_rooms[f.shop][0]
		w.caches[item].items = {"Parts":2}
		for i in 1050:
			if driver.stage not in route: route.append(driver.stage)
			towns.tick(w,.06)
			if f.goods>start: break
		print("Trip ",f.id," stages ",route," delivery ",f.goods-start," last ",driver.p," car ",w.fleet.parked[f.car].p," target ",driver.loot," next ",driver.next)
		assert(f.goods>start and w.caches[item].items.Parts==1 and w.caches[item].seen)

	var camp = towns.groups[0]
	var leader = camp.members[0]
	w.player = leader.p+Vector2.DOWN
	w.hero.position = w.pos(w.player)
	camp.state = "quiet"
	towns.tick(w,.04)
	assert(camp.state=="sos" and leader in w.near_people())
	w.kits = 1
	var parts = w.parts
	w.journey.open(w,leader)
	w.journey.answer(w,0)
	assert(w.parts==parts+2 and w.kits==0 and camp.state=="ally")
	var food = w.meals
	w.journey.answer(w,2)
	w.journey.answer(w,3)
	w.journey.answer(w,5)
	assert(w.city.target==camp.shop and w.meals==food+1)
	w.enemies.clear()
	var rival = towns.groups[1]
	var boss = rival.members[0]
	w.player = boss.p+Vector2.DOWN
	w.hero.position = w.pos(w.player)
	rival.state = "demand"
	rival.rest = 11.
	w.journey.open(w,boss)
	w.journey.answer(w,4)
	assert(rival.state=="fight" and boss in towns.hostile)
	w.grace = 0.
	rival.rest = 0.
	var hp = w.hp
	towns.tick(w,.02)
	assert(w.hp<hp)
	w.owned = ["Rifle"]
	w.choose_weapon("Rifle")
	w.rounds[1] = 12
	for i in 3:
		if boss.hp<=0: break
		w.cooldown = 0.
		w.fire(Vector2.UP)
	assert(boss.hp<=0 and not boss.body.visible and boss not in towns.hostile)
	w.slot = "user://roads23.save"
	w.checkpoint()
	var data = w.read_run()
	assert(w.transfer.decode(w.transfer.encode(data))==data)
	var sample = data.duplicate(true)
	sample[24][23].groups[0][2] = 99999
	assert(not w.transfer.valid(sample))
	var other = load("res://main.tscn").instantiate()
	other.slot = w.slot
	resume_saved(other)
	other.auto_save = false
	assert(other.townsfolk.groups[0].state=="ally" and other.townsfolk.groups[1].state=="fight")
	assert(other.openings.entries[window.at].open and other.fleet.save()==w.fleet.save())
	assert(other.townsfolk.groups[1].members[0].hp<=0)
	other.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.slot))
	print("0.23 gates, four completed deliveries, aid, trade, ambush, combat and persistence passed")
