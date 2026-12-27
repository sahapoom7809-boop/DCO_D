extends SceneTree

func _initialize():
	call_deferred("test")

func test():
	var game = load("res://main.tscn").instantiate()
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
			game.fingers[0] = {"left":true,"start":Vector2.ZERO,"at":game.player.direction_to(goal)*76}
			game._physics_process(1.0/60)
	print(game.result," hp=",game.hp," remaining=",game.boxes.size())
	assert(game.result=="SIGNAL RESTORED")
	quit()
