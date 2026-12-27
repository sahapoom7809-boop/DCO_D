extends SceneTree

func _initialize():
	call_deferred("test")

func test():
	var game = load("res://main.tscn").instantiate()
	game.auto_save = false
	root.add_child(game)
	game.set_physics_process(false)
	var finger = InputEventScreenTouch.new()
	finger.position = Vector2(100,400)
	finger.pressed = true
	game._input(finger)
	var drag = InputEventScreenDrag.new()
	drag.position = Vector2(24,400)
	game._input(drag)
	game._physics_process(.05)
	assert(game.player.x<0)
	game.fingers.clear()
	var button = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	game._input(button)
	assert(game.shooting)
	button.pressed = false
	game._input(button)
	var n = game.enemies.size()
	game.fire(game.player.direction_to(Vector2(-4,11)))
	game.fire(game.player.direction_to(Vector2(-4,11)))
	assert(game.enemies.size()==n-1)
	finger.index = 1
	finger.position = Vector2(990,410)
	game._input(finger)
	for goal in [Vector2(-11,10),Vector2(-11,5),Vector2(-11,-11),Vector2(0,-11),Vector2(11,-11),Vector2(11,1),Vector2(11,10),Vector2(0,10)]:
		for i in 500:
			if game.player.distance_to(goal)<.16 or game.result!="":
				break
			game.fingers[0] = {"left":true,"start":Vector2.ZERO,"at":game.player.direction_to(goal).rotated(game.YAW)*76}
			game._physics_process(1.0/60)
	print(game.result," hp=",game.hp," remaining=",game.boxes.size())
	assert(game.result=="SIGNAL RESTORED")
	game.queue_free()
	var g = load("res://main.tscn").instantiate()
	g.auto_save = false
	root.add_child(g)
	g.set_physics_process(false)
	finger.position = g.action_button().get_center()
	g.player = Vector2(-5,11)
	g._input(finger)
	g.interact()
	assert(g.parts==1 and g.kits==1)
	g.player = Vector2(0,4)
	g.interact()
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
	g.player = g.RESCUE
	g.hero.position = g.pos(g.player)
	g.interact()
	g.aid(1)
	assert(g.recruited and g.hp==95)
	print("Loot, touch inventory, clinic and medic passed")
	assert(g.grid.region.size==Vector2i(49,49))
	for x in [-16,16]:
		for z in [-6,6]:
			var route = g.grid.get_point_path(Vector2i(g.HOME),Vector2i(x,z))
			assert(route.size()>1)
			assert(not g.clear_at(Vector2(x,z+3)))
	g.player = Vector2(-11,6)
	for i in range(50):
		g.player = g.move_actor(g.player,Vector2(-.1,0))
	assert(g.player.distance_to(g.ARMORY)<.1)
	g.interact()
	assert(g.unlocked and g.rifle and not g.caches.has(g.ARMORY))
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
	root.add_child(loaded)
	loaded.set_physics_process(false)
	assert(loaded.player==g.player and loaded.clock==g.clock)
	assert(loaded.recruited and loaded.clinic and loaded.rifle)
	assert(loaded.enemies.size()==g.enemies.size() and loaded.caches.keys()==g.caches.keys())
	loaded.clock = 120
	loaded.apply_light()
	assert(not loaded.night() and loaded.lamp.light_energy<.1)
	loaded.hp = 10
	loaded.spawn(loaded.player)
	loaded._physics_process(.05)
	assert(loaded.result=="SIGNAL LOST" and not FileAccess.file_exists(g.slot))
	g.player = g.HOME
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
	root.add_child(fresh)
	fresh.set_physics_process(false)
	assert(fresh.car_pos==g.car_pos and fresh.stationed and fresh.rounds==g.rounds and fresh.food==57)
	fresh.auto_save = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.slot))
	print("Truck, map, medic duty, hunger, reload and save passed")
	print("All checks passed")
	quit()
