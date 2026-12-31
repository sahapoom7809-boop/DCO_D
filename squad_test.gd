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
	for z in w.enemies.duplicate(): w.survival.remove(w,z)
	for other in w.guards:
		other.hp = 0
		other.down = 1000.
	var g = w.guards[0]
	g.hp = 100
	var team = w.squad
	w.player = w.SITES[2]
	w.repair(w.player,true)
	w.claim(w.player)
	g.p = w.camp+Vector2.DOWN
	g.body.position = w.pos(g.p)
	g.ammo = 0
	w.give_order(g,"follow")
	w.reserve = [22,33]
	w.kits = 3
	w.stash = {"Food":2,"Medkit":1,"Pistol rounds":5,"Rifle rounds":10,"Bandage":1}
	team.supplies(w,g,.1)
	assert(g.ammo==12 and w.stored_ammo()==3 and w.reserve==[22,33])
	assert(g.life.ration and g.life.bandage and w.stash.Food==1 and not w.stash.has("Bandage"))
	w.give_order(g,"base")
	team.supplies(w,g,.1)
	assert(w.stash.Food==2 and w.stash.Bandage==1)
	g.life.food = 10.
	w.begin_shift(g,7)
	g.p = g.life.target
	w.routine(g,.1)
	w.routine(g,.2)
	assert(g.active and w.stash.Food==1 and g.life.food>10.)
	w.end_shift(g)
	w.give_order(g,"follow")
	team.supplies(w,g,.1)
	assert(not w.stash.has("Food") and not g.life.ration)
	w.player = Vector2(0,15)
	w.hero.position = w.pos(w.player)
	g.p = Vector2(1,15)
	g.body.position = w.pos(g.p)
	g.ammo = 0
	w.rearm(g)
	assert(g.ammo==0 and w.stored_ammo()==3)
	g.hp = 45
	team.supplies(w,g,.1)
	assert(g.hp==63 and not g.life.bandage and w.kits==3)
	g.ammo = 6
	g.fire = 0.
	var z = w.spawn(Vector2(-5,15))
	assert(z!=null and w.clear_line(g.p,z.p))
	var event = InputEventScreenTouch.new()
	event.index = 2
	event.pressed = true
	event.position = team.rect(w,team.DEFEND).get_center()
	w._input(event)
	w.defend(.02)
	assert(g.ammo==6 and g.p.distance_to(w.player)<=1.5 and w.fingers.is_empty())
	event.position = team.rect(w,team.ATTACK).get_center()
	w._input(event)
	assert(team.stance==team.ATTACK and not w.shooting)
	w.defend(.02)
	assert(g.ammo==5 and z.hp<2)
	if z in w.enemies: w.survival.remove(w,z)
	z = w.spawn(g.p+Vector2.LEFT)
	g.fire = 0.
	var before = g.p.distance_to(z.p)
	var key = InputEventKey.new()
	key.keycode = KEY_F3
	key.pressed = true
	w._input(key)
	w.defend(.1)
	assert(team.stance==team.ESCAPE and z.hp==2 and g.ammo==5 and g.p.distance_to(z.p)>before)
	g.ammo = 0
	w.defend(.1)
	assert(z.hp==2)
	key.keycode = KEY_F2
	w._input(key)
	g.ammo = 5
	w.defend(.02)
	assert(g.ammo==4 and z.hp<2)
	if z in w.enemies: w.survival.remove(w,z)
	z = w.spawn(Vector2(-9,15))
	var gap = g.p.distance_to(z.p)
	event.position = team.rect(w,team.ATTACK).get_center()
	w._input(event)
	w.defend(.12)
	assert(g.p.distance_to(z.p)<gap)
	w.slot = "user://squad25-test.save"
	w.checkpoint()
	var state = w.transfer.decode(w.transfer.encode(w.read_run()))
	assert(not state.is_empty() and state[24][23].stance==team.ATTACK)
	state[24][23].stance = 6
	assert(not w.transfer.valid(state))
	state[24][23].erase("stance")
	assert(w.transfer.valid(state))
	var copy = load("res://main.tscn").instantiate()
	copy.slot = w.slot
	root.add_child(copy)
	key.keycode = KEY_ENTER
	copy._input(key)
	copy.auto_save = false
	copy.set_physics_process(false)
	assert(copy.squad.stance==team.ATTACK and copy.stash==w.stash and copy.guards[0].ammo==g.ammo)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.slot))
	print("Squad checks passed")
	quit()
