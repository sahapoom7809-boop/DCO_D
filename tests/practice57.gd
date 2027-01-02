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
	w.slot="user://practice57.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	w.player=w.SITES[2]
	w.establish(w.player)
	var s=w.skills
	var b=w.people[0]
	var g=w.guards[0]
	g.p=w.camp+Vector2(0,1)
	w.give_order(g,"base")
	var start=w.xp.duplicate()
	var old_job=g.life.work
	for i in 8: s.expertise(w,1,g)
	for key in w.stock.ALL_MANUALS:
		w.stock.counts[key]=1
		w.stock.use(w,key)
		assert(w.stock.counts[key]==1)
		w.stock.counts[key]=0
	w.travel(Vector2.ZERO,.1)
	assert(start==w.xp and old_job==g.life.work)
	assert(not b.get("driver",0) and not b.get("stealth",0))
	w.frontier.stance=2
	w.travel(Vector2.RIGHT,.1)
	assert(w.xp[2]>start[2] and w.xp[1]>start[1])
	s.on_foot(w,180.,true,false)
	assert(b.get("stealth",0)==0)
	s.on_foot(w,180.,true,false)
	assert(b.stealth==1)
	s.travel_extra(w,0,755.)
	assert(b.get("driver",0)==0)
	s.travel_extra(w,0,750.)
	assert(b.driver==1 and b.driver_m==5.)
	print("PASS idle, books, actual travel, quiet movement and driver distance")
	var p=w.patrol
	var sense=g.life.sense
	p.launch(w,[g.id],2,false,-1,false)
	assert(g.life.has("trip"))
	p.recall(w,g.life.trip)
	p.tick(w,g,.1)
	assert(not g.life.has("trip") and g.life.sense==sense)
	var run_xp=g.life.run
	p.launch(w,[g.id],2,false,0,false)
	p.tick(w,g,361.)
	assert(not g.life.has("trip") and g.life.sense>sense and g.life.run>run_xp)
	assert(g.bio.practice57[1][2]>0)
	print("PASS no empty recall points and actual expedition work")
	var trade=b.job
	b.job=1
	var work=w.xp[4]
	w.parts=2
	w.driving=true
	w.fleet.hp=w.fleet.HP[w.fleet.kind]
	w.ops.act(w,3)
	assert(w.xp[4]==work)
	w.stock.counts.ToolKit=1
	w.fleet.hp-=12
	w.ops.act(w,3)
	assert(w.xp[4]>work)
	w.driving=false
	b.job=2
	work=w.xp[4]
	w.hp=w.recovery_team.cap(w)
	w.kits=2
	w.use_kit()
	assert(w.xp[4]==work)
	w.hp-=10
	w.use_kit()
	assert(w.xp[4]>work)
	b.job=trade
	start[4]=w.xp[4]
	print("PASS repair and treatment only on successful actions")
	w.stock.counts.WorkBook=2
	assert(not s.has_method("train") and not s.has_method("choose"))
	assert(w.xp[4]==start[4] and b.job==trade)
	assert(s.branches[0]==0)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	w.player=w.camp+Vector2(-1,4)
	w.selected="Pistol"
	w.rounds[0]=6
	w.fire(Vector2.RIGHT)
	assert(w.xp[0]==start[0] and w.rounds[0]==5)
	w.spawn(w.player+Vector2.RIGHT*2,0,0,true)
	assert(w.enemies.size()==1)
	w.cooldown=0.
	w.fire(w.player.direction_to(w.enemies[0].p))
	var delta=w.xp[0]-start[0]
	assert(delta>0.)
	w.stock.counts.AimBook=1
	var before=w.xp[0]
	s.shot(w,9.,"Rifle")
	assert(is_equal_approx(w.xp[0]-before,delta*1.25))
	for i in 100: s.shot(w,10.,"Rifle")
	assert(w.xp[0]<56 and s.branches[0]==0)
	for i in 800:
		s.shot(w,10.,"Rifle")
		if s.branches[0]>0: break
	assert(w.xp[0]==56 and s.mastery[0]==0 and s.branches[0]==1)
	print("PASS slower progression, manual bonus and automatic ranged specialty")
	tap(w,w.team_button())
	tap(w,w.hub.tab(w,4))
	tap(w,s.row(w,0))
	assert(s.shown and s.focus==0)
	await process_frame
	tap(w,s.school(w,-1))
	await process_frame
	assert(s.studying and b.job==trade and w.stock.counts.WorkBook==2)
	tap(w,s.school(w,-1))
	assert(not s.studying and s.branches[0]==1)
	s.shot(w,10.,"Rifle")
	assert(s.mastery[0]>0 and w.xp[0]==56)
	await process_frame
	w.hub.back(w)
	w.hub.back(w)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	var memory=s.mastery[0]
	assert(w.recovery_team.switch_to(w,g))
	assert(g.life.mastery[0]==memory and w.people[0].practice57[1][2]>0)
	assert(w.recovery_team.switch_to(w,g))
	assert(w.people[0].practice57==b.practice57 and s.mastery[0]==memory)
	print("PASS player and companion retain individual experience on switch")
	w.checkpoint()
	var state=w.transfer.decode(w.transfer.encode(w.read_run()))
	assert(not state.is_empty())
	assert(state[24][19].practice57==b.practice57 and state[24][11][0]==s.mastery[0])
	assert(state[24][19].job==trade)
	state[24][19].practice57[0][0]=-1.
	assert(not w.transfer.valid(state))
	print("PASS career report, mastery and portable save")
	w.free()
	quit()
