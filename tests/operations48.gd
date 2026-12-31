extends SceneTree
const SLOT="user://operations48.save"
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
	root.size=Vector2i(1280,720)
	var w=start(false)
	clear(w)
	var u=w.ops
	move(w,w.car_pos)
	w.parts=36
	press(w,KEY_C)
	tap(w,u.rect(w,-1))
	await redraw(w)
	assert(u.shown)
	tap(w,u.rect(w,4))
	tap(w,u.rect(w,2))
	assert(u.car[3]==1 and u.car[2])
	var old=u.car
	w.fleet.swap(w,0)
	assert(u.car[3]==0)
	w.fleet.swap(w,0)
	assert(u.car==old)
	u.car[0]=20.
	u.car[1]=true
	tap(w,u.rect(w,0))
	tap(w,u.rect(w,1))
	assert(not u.car[1] and u.car[0]==65.)
	w.selected="Pistol"
	u.plan.wear[0]=90
	tap(w,u.rect(w,10))
	tap(w,u.rect(w,11))
	assert(u.plan.wear[0]==0 and u.plan.mods[0])
	w.establish(w.SITES[1])
	move(w,w.camp)
	for i in [12,13,14]: tap(w,u.rect(w,i))
	await redraw(w)
	tap(w,u.rect(w,16))
	assert(u.plan.power and u.plan.water and u.plan.lead==0)
	u.production(w)
	assert(w.stash.Water==2)
	w.frontier.surveyed=[0,1,2,3]
	w.relay_online=true
	w.townsfolk.groups[0].state="ally"
	tap(w,u.rect(w,15))
	print(u.reply)
	assert(u.plan.defended and not u.plan.final)
	await redraw(w)
	press(w,KEY_C)
	w.checkpoint()
	var save=w.read_run()
	assert(w.transfer.valid(save))
	var bad=save.duplicate(true)
	bad[24][23].ops[1][3]=-1
	assert(not w.transfer.valid(bad))
	w.free()
	await process_frame
	w=start(true)
	u=w.ops
	assert(u.car[3]==1 and u.car[2] and u.plan.power and u.plan.defended)
	w.defense.countdown=.1
	w.defense.tick(w,.5)
	assert(not w.defense.horde.is_empty())
	clear(w)
	w.defense.tick(w,.5)
	print(u.act(w,15))
	assert(u.plan.final)
	var earned=w.tenure.influence
	u.act(w,15)
	assert(w.tenure.influence==earned)
	print("PASS operations: garage, utilities, radio finale, save, validation, reward")
	w.free()
	quit()
