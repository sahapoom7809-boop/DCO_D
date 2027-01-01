extends SceneTree
const SLOT="user://free53.save"
func _initialize(): call_deferred("test")
func press(w,k):
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	w._input(e)
func tap(w,r):
	var e=InputEventScreenTouch.new()
	e.position=r.get_center()
	e.pressed=true
	e.index=3
	w._input(e)
	e.pressed=false
	w._input(e)
func start(resume):
	var w=load("res://main.tscn").instantiate()
	w.run_seed=76
	w.auto_save=resume
	w.slot=SLOT
	root.add_child(w)
	w.auto_save=false
	if resume: press(w,KEY_ENTER)
	else: w.journey.choose(w,0)
	w.set_process(false)
	w.set_physics_process(false)
	return w
func move(w,p):
	w.player=p
	w.hero.position=w.pos(p)
	w.follow()
	w.tenure.tick(w,.05,false)
func clear(w):
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
func redraw(w):
	w.hud.queue_redraw()
	await process_frame
	await process_frame

func test():
	var w=start(false)
	clear(w)
	var saved_clock=w.clock
	seed(76)
	for day in [1,2,3,4,5,14]:
		w.defense.day=day
		for hour in [120.,210.]:
			w.clock=hour
			var seen={}
			for i in 1500: seen[w.outbreak.roll(w,w.city.HUBS[0])]=true
			var limit=0 if day<3 else 3 if day<=4 else 4 if day==5 else 5
			var allowed=range(limit+1)
			if day>=4 and w.night(): allowed.append(6)
			if day>=5: allowed.append(7)
			print(day," night ",w.night()," variants ",seen.keys())
			assert(seen.size()==allowed.size() and seen.has_all(allowed))
	w.clock=saved_clock
	var site=w.SITES[2]
	move(w,site)
	w.establish(site)
	w.parts=100
	w.defense.damage(w,20.)
	for upgrade in [false,true]:
		move(w,site)
		w.defense.order(w,upgrade)
		print(w.construction.job)
		assert(w.construction.job.kind==(11 if upgrade else 10))
		move(w,w.gate(site)+Vector2.DOWN)
		w.activities.start(w,-1)
		w.construction.tick(w,500.)
		assert(w.construction.job.is_empty())
	assert(w.defense.wall_max(site)==200.)
	move(w,Vector2(0,15))
	print(w.ops.act(w,15))
	assert(w.ops.plan.posts.size()==1)
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	print("PASS 53")
	w.free()
	quit()
