extends SceneTree
func _initialize(): call_deferred("check")

func tap(w,r):
	assert(Rect2(Vector2.ZERO,w.hud.size).encloses(r))
	var e=InputEventScreenTouch.new()
	e.position=r.get_center()
	e.index=0
	for down in [true,false]:
		e.pressed=down
		w._input(e)

func check():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://redirect60.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	w.player=w.SITES[2]
	w.establish(w.player)
	var p=w.patrol
	for i in [1,0]:
		var g=w.guards[i]
		g.p=w.camp+Vector2(i,1)
		w.give_order(g,"base")
	p.launch(w,[1,0],2,false,0,false)
	var leader=w.guards[1]
	var t=leader.life.trip
	var team=p.crew(w,1)
	p.tick(w,leader,t.leg+70.)
	var old=p.cargo(w,team,2)
	assert(old.Food>=2 and not t.has("pickups"))
	tap(w,w.team_button())
	tap(w,w.hub.tab(w,0))
	tap(w,p.rect(w,-7))
	tap(w,p.team_row(w,0))
	var fraction=t.progress/p.pace(w,leader,false,0,2)
	tap(w,p.rect(w,-8))
	assert(t.kind==0 and team[0].life.trip.kind==0)
	assert(is_equal_approx(fraction,t.progress/p.pace(w,leader,false,0,0)))
	assert(p.cargo(w,team,0)==old)
	p.tick(w,leader,57.)
	tap(w,p.rect(w,-9))
	p.tick(w,leader,70.)
	var items=p.cargo(w,team,1)
	assert(items.Food==old.Food and items.Cure>0 and items["Rifle rounds"]>0)
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	w.checkpoint()
	var saved=w.read_run()
	assert(w.transfer.valid(saved))
	saved[18][1][6].trip.pickups[0]=3
	assert(not w.transfer.valid(saved))
	t.sos=12.
	assert(not p.redirect(w,t,0))
	p.recall(w,t)
	assert(not p.redirect(w,t,0))
	var before=w.stash.duplicate()
	p.tick(w,leader,200.)
	for key in items: assert(w.stash[key]==before.get(key,0)+items[key])
	print("PASS mobile retarget, mixed cargo, legacy trips, progress, save checks and delivery")
	w.free()
	quit()
