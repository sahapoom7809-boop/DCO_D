extends SceneTree
const SLOT="user://aftermath47.save"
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
	var t=w.townsfolk
	var f=t.groups[1]
	var boss=f.members[0]
	var a=w.aftermath
	var sk=w.skills
	var ai=w.instincts
	var g=w.guards[1]
	move(w,boss.p+Vector2.DOWN)
	t.arm(f)
	t.tick(w,.1)
	w.grace=0.
	var hp=w.hp
	for i in 6: t.tick(w,1.)
	print("Grace ",f.alert," HP ",w.hp)
	assert(f.alert>0 and t.hostile.is_empty() and w.hp==hp and boss in w.near_people())
	await redraw(w)
	move(w,f.base+Vector2.DOWN*30.)
	t.tick(w,.1)
	assert(f.alert<0.)
	move(w,boss.p+Vector2.DOWN)
	t.tick(w,.1)
	assert(f.alert==8.)
	w.meals=2
	w.journey.open(w,boss)
	w.journey.answer(w,0)
	w.journey.close(w)
	assert(w.meals==0 and f.state=="truce" and t.hostile.is_empty())
	print("PASS warning, withdrawal, truce")
	t.arm(f)
	t.tick(w,.1)
	t.tick(w,7.9)
	assert(w.hp==hp)
	t.tick(w,.2)
	assert(w.hp<hp and boss in t.hostile)
	assert(ai.shot(w,1,6.,boss,true)==ai.shot(w,1,6.,null,true))
	assert(ai.shot(w,1,6.,g)==ai.shot(w,1,6.))
	w.owned=["Rifle"]
	w.choose_weapon("Rifle")
	w.rounds=[0,12]
	var pos1=boss.p
	move(w,pos1+Vector2.DOWN)
	for i in 8:
		if boss.hp<=0: break
		w.cooldown=0.
		w.fire(Vector2.UP)
	assert(boss.hp<=0 and not boss.body.visible and a.rows.size()==1 and a.rows[0][2])
	print("PASS human shot and death")
	t.stand_down(f)
	move(w,Vector2(0,15))
	w.spawn(w.player+Vector2.UP*2)
	var z=w.enemies.back()
	w.defeated(z,Vector2.UP)
	assert(a.rows.size()==2 and not a.rows[1][2])
	assert(a.poses[1]!=null and a.poses[1].get_child_count()>12)
	g.joined=true
	g.p=w.player+Vector2(2,0)
	g.body.position=w.pos(g.p)
	g.hp=1
	w.harm_survivor(g,10)
	assert(a.wounded.has(g.id) and a.rows.size()==2)
	g.down=.1
	w.defend(.12)
	a.tick(w,1.)
	assert(g.hp==0 and g.id in a.wounded)
	w.kits=1
	move(w,g.p+Vector2.RIGHT)
	w.recovery_team.stabilize(w,g)
	assert(g.hp>0 and g.id not in a.wounded and w.kits==0)
	move(w,Vector2(0,15))
	g.hp=100
	g.p=w.player+Vector2(2,0)
	g.body.position=w.pos(g.p)
	g.order="follow"
	w.spawn(w.player+Vector2(0,-1))
	var danger=w.enemies.back()
	w.spawn(g.p+Vector2(1.92,0))
	assert(ai.target(w,g,false,8.)==danger)
	w.senses.quiet=true
	assert(ai.target(w,g,false,8.)==danger)
	w.senses.quiet=false
	var gap=g.p.distance_to(danger.p)
	assert(ai.retreat(w,g,danger.p,.1) and g.p.distance_to(danger.p)>gap)
	clear(w)
	print("PASS body, recovery, protecting friend and retreat")
	press(w,KEY_C)
	press(w,KEY_K)
	tap(w,sk.story_rect(w))
	await redraw(w)
	assert(sk.history)
	tap(w,sk.school(w,-1))
	assert(sk.studying)
	w.stock.counts.WorkBook=2
	tap(w,sk.school(w,9))
	tap(w,sk.school(w,-2))
	assert(w.people[0].job==9 and w.stock.counts.WorkBook==1)
	await redraw(w)
	tap(w,sk.change_rect(w,1))
	tap(w,sk.school(w,7))
	tap(w,sk.school(w,-2))
	assert(g.bio.job==7 and w.stock.counts.WorkBook==0)
	tap(w,sk.school(w,-1))
	press(w,KEY_C)
	w.xp[4]=56
	sk.choose(w,null,4,1)
	assert(sk.branches[4]==2)
	for j in 10:
		for k in 2: assert(sk.describe({"job":j},4,k,1)!="")
	w.checkpoint()
	var data=w.read_run()
	print("save ",w.transfer.valid(data)," corpses ",a.rows.size())
	assert(w.transfer.decode(w.transfer.encode(data))==data)
	w.free()
	await process_frame
	w=start(true)
	assert(w.people[0].job==9 and w.guards[1].bio.job==7)
	assert(w.aftermath.rows.size()==2 and w.townsfolk.groups[1].members[0].hp<=0)
	assert(w.townsfolk.hostile.is_empty())
	var site=w.SITES[1]
	w.establish(site)
	g=w.guards[1]
	g.p=site
	g.joined=true
	g.hp=90
	w.hp=0
	assert(w.succession.pass_on(w))
	assert(w.aftermath.rows.size()==3 and w.hero.visible and w.hp>0)
	print("PASS 47 careers, traits, saves, fallen player and successor")
	w.free()
	quit()
