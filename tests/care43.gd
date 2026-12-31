extends SceneTree
const SLOT="user://care43.save"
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
	var site=w.SITES[2]
	var b=w.command
	var r=w.recovery_team
	clear(w)
	w.repair(site,true)
	move(w,site)
	w.establish(site)
	w.homestead.surveyed.append(site)
	w.parts=100
	w.interact()
	assert(b.overview and w.managing)
	tap(w,b.tile(w,3))
	assert(b.editing==3)
	await redraw(w)
	tap(w,b.button(w,0))
	tap(w,b.button(w,"up"))
	assert(b.selected==0 and w.forts[site].layout[3]==0 and w.pad_at(site,0).x>site.x)
	tap(w,b.button(w,"up"))
	move(w,w.construction.job.at+Vector2.DOWN)
	tap(w,w.activities.rect(w,0))
	w.construction.tick(w,360.)
	move(w,site)
	assert(w.level(0)==1)
	w.improve(2)
	move(w,w.construction.job.at+Vector2.DOWN)
	tap(w,w.activities.rect(w,0))
	w.construction.tick(w,360.)
	move(w,site)
	var original=w.pad_at(site,0)
	w.interact()
	tap(w,b.tile(w,0))
	tap(w,b.button(w,"place"))
	tap(w,b.button(w,1))
	await redraw(w)
	tap(w,b.button(w,"up"))
	assert(w.pad_at(site,2)==original and w.pad_at(site,0)==site+Vector2(0,-4))
	assert(w.forts[site].models[0].get_meta("tier")==1)
	assert(w.rooms.place(w,4,0)!="")
	assert(w.rooms.place(w,4,1)=="")
	press(w,KEY_E)
	var g=w.guards[1]
	g.p=site+Vector2(1,1)
	g.body.position=w.pos(g.p)
	w.give_order(g,"base")
	var founder=w.people[0].name
	var mate=g.title
	var skill=w.xp.duplicate()
	var clock=w.clock
	w._physics_process(1.)
	assert(is_equal_approx((w.clock-clock)*w.MINUTES_PER_TICK,1.))
	clear(w)
	w.homestead.alarm=false
	w.end_shift(g)
	g.p=site+Vector2(1,1)
	w.hp=60
	w.food=66
	w.energy=40
	w.kits=2
	for hit in 9: r.wound(w,null,15,1)
	assert(r.infected(w.people[0]) and r.remaining(w.people[0])==360.)
	w.use_kit()
	assert(w.hp<w.skills.max_hp(w) and r.infected(w.people[0]))
	r.hero_tick(w,10.,true)
	assert(r.remaining(w.people[0])==360.)
	press(w,KEY_C)
	tap(w,r.button(w,-1))
	assert(w.team_open and r.shown)
	await redraw(w)
	tap(w,r.button(w,0))
	tap(w,r.button(w,-2))
	assert(not w.team_open and w.people[0].name==mate and g.title==founder)
	assert(g.life.food==66 and g.life.energy==40 and r.infected(g.bio))
	assert(not r.switch_to(w,g))
	for i in 200:
		w.defend(.05)
		if g.active: break
	print("patient ",g.task," at ",g.p-site," job ",g.life.job," active ",g.active)
	assert(g.active and g.life.job==0)
	for i in 60: w.defend(.05)
	var left=r.remaining(g.bio)
	assert(left<360 and left>300)
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(state))==state)
	var wrong=state.duplicate(true)
	wrong[24][23].layouts[site]=[1,0,2,3,4,5]
	assert(w.transfer.decode(w.transfer.encode(wrong)).is_empty())
	print("assigned rooms, swap, clock, infection cap, care, invalid cross-zone import rejected")
	w.free()
	w=start(true)
	clear(w)
	g=w.guards[1]
	r=w.recovery_team
	assert(g.title==founder and w.people[0].name==mate and r.remaining(g.bio)==left)
	assert(w.pad_at(site,2)==original and w.pad_at(site,0)==site+Vector2(0,-4))
	for i in 2500:
		w.defend(.1)
		if not r.resting(g): break
	assert(r.remaining(g.bio)==0 and g.hp==w.skills.max_hp(w,g))
	assert(r.switch_to(w,g))
	assert(w.xp[2]>=skill[2]) # Walking to the treatment room awards stamina XP.
	skill[2]=w.xp[2]
	assert(w.people[0].name==founder and w.xp==skill and g.title==mate and not w.people[0].has("origin_id"))
	assert(w.succession.memorial.is_empty() and w.succession.retired.is_empty())
	assert(r.switch_to(w,g))
	assert(w.succession.pass_on(w))
	assert(w.people[0].name==founder and w.succession.memorial==[mate])
	print("saved room mapping, patient recovery, switched back and succession passed")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	quit()
