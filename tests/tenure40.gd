extends SceneTree
const SLOT="user://claim-simulation.save"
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
func sweep(w,p):
	var t=w.tenure
	for pt in t.sectors(w,p):
		assert(w.floor_clear(pt))
		assert(not w.nav.get_point_path(Vector2i(p),Vector2i(pt)).is_empty())
		move(w,pt)
	assert(t.left(w,p)==0)
	move(w,p)
func finish_job(w):
	var origin=w.player
	w.player=w.construction.job.at+Vector2.DOWN
	w.hero.position=w.pos(w.player)
	w.activities.start(w,-1)
	w.construction.tick(w,360.)
	w.player=origin
	w.hero.position=w.pos(origin)

func test():
	root.size=Vector2i(1280,720)
	var w=start(false)
	var a=w.SITES[0]
	var b=w.SITES[1]
	var t=w.tenure
	assert(t.population(w)==1 and t.required(w,a)==[1,0] and t.required(w,b)==[5,1000])
	assert(t.required(w,w.SITES[2])==[6,1500] and t.nests.size()==4)
	press(w,KEY_M)
	assert(not t.map_button(w).intersects(w.relief.button(w)) and not t.map_button(w).intersects(w.distress.card(w)) and not t.map_button(w).intersects(w.rescue.card(w)))
	tap(w,t.map_button(w))
	assert(w.map_open and t.remote)
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	tap(w,t.row(w,0))
	tap(w,t.button(w,1))
	assert(t.focus==a and not w.map_open and w.camp==w.HOME)
	for site in w.SITES:
		assert(w.forts[site].fixed and w.clear_at(w.gate(site)))
		clear(w)
		move(w,w.gate(site)+Vector2.DOWN)
		w.homestead.tick(w,.25)
		assert(t.blockers(w,site)>=2)
		print(site," planned inspection ",t.sectors(w,site))
		for pad in t.parking(w,site):
			assert(w.truck_clear(pad,0.,false))
		for pt in t.sectors(w,site):
			assert(w.floor_clear(pt) and not w.nav.get_point_path(Vector2i(site),Vector2i(pt)).is_empty())
	clear(w)
	move(w,a)
	press(w,KEY_E)
	assert(t.panel==a and not t.remote and t.left(w,a)>0)
	tap(w,t.button(w,1))
	assert(not t.confirm and w.camp==w.HOME)
	press(w,KEY_ESCAPE)
	sweep(w,a)
	w.spawn(a+Vector2.RIGHT)
	w.interact()
	press(w,KEY_ENTER)
	assert(t.blockers(w,a)>0 and not t.confirm)
	clear(w)
	press(w,KEY_ENTER)
	assert(t.confirm and w.camp==w.HOME)
	w.hud.queue_redraw()
	await process_frame
	await process_frame
	press(w,KEY_ESCAPE)
	assert(not t.confirm)
	tap(w,t.button(w,1))
	tap(w,t.button(w,1))
	assert(w.camp==a and t.focus==null and t.influence==75)
	print("Search, threat, preview, cancel, starter and zero payment passed")
	w.parts=30
	for k in [1,1,4]:
		w.improve(k)
		finish_job(w)
	var credit=30-w.parts
	assert(credit>0 and credit==t.refund(w,a))
	var footprint=w.forts[a].built_cells.duplicate()
	assert(not footprint.is_empty())
	w.stash={"Food":4,"Parts":3}
	var park=t.parking(w,a)[0]
	w.car_pos=park
	w.truck.position=w.pos(park)
	w.refresh_vehicle()
	sweep(w,b)
	assert(t.reason(w,b).contains("รัง"))
	var pt=t.nests[b].at
	move(w,pt+Vector2.DOWN)
	press(w,KEY_E)
	assert(t.burning==b)
	t.tick(w,1.,false)
	t.tick(w,.1,true)
	assert(t.burning==null and b in t.nests)
	tap(w,w.action_button())
	t.tick(w,2.5,false)
	assert(b not in t.nests and t.influence==300)
	move(w,b)
	assert(t.reason(w,b).contains("คน"))
	for g in w.guards.slice(0,4): w.give_order(g,"follow")
	assert(t.influence==700 and t.reason(w,b).contains("อิทธิพล"))
	t.earn(300)
	assert(t.reason(w,b)=="")
	w.defense.countdown=1.
	assert(t.reason(w,b).contains("ป้องกัน"))
	w.defense.countdown=-1.
	w.claim(b)
	press(w,KEY_ENTER)
	w.spawn(b+Vector2.RIGHT)
	press(w,KEY_ENTER)
	assert(w.camp==a and t.influence==1000 and not t.confirm)
	clear(w)
	press(w,KEY_ENTER)
	press(w,KEY_ENTER)
	print("Relocated ",w.camp," car ",w.car_pos," stores ",w.stash)
	assert(w.camp==b and t.influence==0 and w.stash.Parts==3+credit and w.stash.Food==4)
	assert(w.forts[a].levels.is_empty() and w.forts[a].models.is_empty())
	for cell in footprint: assert(not w.grid.is_point_solid(cell))
	assert(w.members().all(func(g):return g.order=="base" and g.p.distance_to(b)<7.))
	assert(w.car_pos in t.parking(w,b))
	assert(t.required(w,a)==[4,500])
	t.focus=w.SITES[3]
	w.checkpoint()
	var saved=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(saved))==saved)
	for bad in [[-1,{},[],null],[0,{},[],Vector2(1,2)],[0,{a:42},[],null],[0,{},[b,b],null]]:
		saved[24][23].tenure=bad
		assert(not w.transfer.valid(saved))
	w.free()
	w=start(true)
	t=w.tenure
	assert(t.influence==0 and t.focus==w.SITES[3] and w.camp==b)
	assert(t.nests.size()==3 and t.left(w,a)==0 and t.left(w,b)==0)
	assert(w.stash.Parts==3+credit and w.members().size()==4 and w.car_pos in t.parking(w,b))
	print("0.40 nest, population, influence, raid lock, recheck, refund, parked car, members and transfer passed")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	quit()
