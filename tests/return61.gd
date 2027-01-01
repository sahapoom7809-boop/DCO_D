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
	w.slot="user://return61.save"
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
	assert(p.return_goal(team,t)==10)
	tap(w,w.team_button())
	tap(w,w.hub.tab(w,0))
	tap(w,p.rect(w,-7))
	tap(w,p.team_row(w,0))
	assert(not p.rect(w,-11).intersects(p.rect(w,-12)))
	for target in [3,5,8,10,3]:
		tap(w,p.rect(w,-11))
		assert(p.return_goal(team,t)==target)
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	w.checkpoint()
	var saved=w.read_run()
	assert(w.transfer.valid(saved))
	saved[18][1][6].trip.return_pct=0
	assert(not w.transfer.valid(saved))
	t.sos=5.
	p.cycle_return(w,t)
	assert(t.return_pct==25)
	t.sos=0.
	p.tick(w,leader,t.leg+70.)
	assert(p.load_total(team)==2 and t.back<0)
	assert(p.redirect(w,t,1) and t.return_pct==25)
	for i in 70:
		p.tick(w,leader,1.)
		if t.back>=0: break
	assert(t.back>0 and p.load_total(team)>=3 and p.load_total(team)<10)
	var items=p.cargo(w,team,1)
	var before=w.stash.duplicate()
	var energy=leader.life.energy
	var minutes=t.back
	p.tick(w,leader,300.)
	assert(not leader.life.has("trip") and is_equal_approx(leader.life.energy,energy-minutes*.08))
	for key in items: assert(w.stash[key]==before.get(key,0)+items[key])
	assert(p.return_goal(team,{"car":true,"return_pct":75})==15)
	print("PASS radio return goals, rounding, SOS, save, mixed delivery and travel time")
	w.free()
	quit()
