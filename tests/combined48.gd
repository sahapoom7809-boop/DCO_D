extends SceneTree
const SLOT="user://combined48.save"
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
	var checked=false
	for entry in w.openings.entries.values():
		if not entry.window: continue
		var pt=entry.at
		var start_pt=pt+Vector2.DOWN*1.11
		var dest=pt+Vector2.UP*1.11
		if not w.floor_clear(dest) or not w.floor_clear(start_pt) or w.occupied_by_actor(start_pt,null) or w.occupied_by_actor(dest,null): continue
		w.spawn(start_pt,0,1)
		var runner=w.enemies.back()
		assert(w.openings.flip(w,entry,true))
		for j in 8: assert(w.outbreak.vault(w,runner,[dest,null,false],.1))
		assert(runner.p.is_equal_approx(dest))
		checked=true
		clear(w)
		break
	assert(checked)
	print("PASS open-window chase")
	var site=w.SITES[1]
	w.establish(site)
	move(w,site)
	for i in 2:
		var g=w.guards[i]
		g.p=site+Vector2(i*2,0)
		g.body.position=w.pos(g.p)
		g.hp=99
		w.give_order(g,"base")
	var a=w.guards[0]
	var b=w.guards[1]
	var s=w.bonds
	w.personal.packs[a.id]=w.personal.kit(a)
	w.personal.packs[a.id].gear.Vest=1
	for j in 110: s.tick(w,2.)
	assert("Vest" in w.personal.packs[a.id].worn)
	assert(s.bond(a.bio,b.bio)>=35.)
	press(w,KEY_C)
	tap(w,s.rect(w,-1))
	assert(s.shown)
	await redraw(w)
	tap(w,s.rect(w,9))
	assert(s.mind(a.bio)[2]>0)
	tap(w,s.rect(w,11))
	print(s.reply)
	assert(s.data.pair==[0,1])
	await redraw(w)
	press(w,KEY_C)
	assert(not w.team_open and not s.shown)
	w.orders(b,.05)
	assert(b.task.begins_with("คุ้มกัน"))
	for k in range(1,6):
		w.spawn(w.player+Vector2(k*1.55,4),2,k)
		assert(w.enemies.back().variant==k)
	var o=w.outbreak
	var z=w.enemies[2]
	o.react(w,z,[site,null,true],.1)
	assert(z.alarm>0 and w.enemies[0].has("heard"))
	w.aftermath.leave(w,site,0.,dict_infected(w.people[0]))
	w.checkpoint()
	var state=w.read_run()
	print("valid ",w.transfer.valid(state))
	assert(w.transfer.decode(w.transfer.encode(state))==state)
	w.free()
	await process_frame
	w=start(true)
	o=w.outbreak
	s=w.bonds
	a=w.guards[0]
	b=w.guards[1]
	assert(s.data.pair==[0,1] and s.bond(a.bio,b.bio)>=35)
	assert(w.enemies.size()==5 and w.enemies.back().variant==5)
	o.tick(w,25.,false)
	assert(w.enemies.size()==6 and w.aftermath.rows.is_empty())
	print("PASS social, loadout, escort, scream, resurrection and transfer")
	clear(w)
	a.goal=site
	a.p=site
	a.stock=2
	var meals=w.meals
	w.survive(a,.2)
	assert(w.meals>=meals+2 and s.data.pair.is_empty())
	w.spawn(site+Vector2(1,0),0,4)
	var poison=w.enemies.back()
	move(w,poison.p)
	var life=w.hp
	w.defeated(poison,Vector2.UP)
	assert(w.hp<life)
	var parts=w.parts
	o.tick(w,2.,true)
	assert(w.parts==parts+1)
	o.tick(w,1801.,true)
	assert(w.aftermath.rows.is_empty())
	o.migration(w)
	for i in 60: w._physics_process(.05)
	await redraw(w)
	print("PASS pair payout, poison, salvage, decay, runtime")
	w.free()
	quit()

func dict_infected(b):
	var c=b.duplicate(true)
	c.fever=30.
	return c
