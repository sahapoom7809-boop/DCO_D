extends SceneTree
const SLOT="user://frontier46.save"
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
	var f=w.frontier
	var amounts={}
	for c in w.caches.values():
		for item in c.items: amounts[item]=amounts.get(item,0)+1
	print("loot ",amounts)
	for item in ["Cure","DMR","SMG"]+w.stock.BOOKS: assert(amounts.has(item))
	clear(w)
	for id in 4:
		assert(w.floor_clear(f.MASTS[id]+Vector2.DOWN))
		move(w,f.MASTS[id]+Vector2.DOWN)
		tap(w,f.climb_button(w))
		assert(f.climb==id)
		for j in 125:
			w._physics_process(.0333)
			if j==60: assert(w.hero.position.y>6.9)
		assert(id in f.surveyed)
		clear(w)
	print("masts ok")
	w.toggle_map()
	await redraw(w)
	w.toggle_map()
	w.pause_game()
	var q=w.quality
	tap(w,w.graphics_button())
	assert(q!=w.quality)
	tap(w,w.pause_rect(0))
	tap(w,f.control(w,2))
	w.travel(Vector2.ZERO,.1)
	assert(w.senses.quiet)
	tap(w,f.control(w,0))
	assert(f.stance==0)
	w.driving=true
	move(w,Vector2(0,-251))
	w.car_pos=w.player
	w.truck.rotation.y=0.
	w.travel(Vector2.RIGHT,.2)
	assert(w.velocity==Vector2.ZERO)
	f.pedal=1
	w.travel(Vector2.ZERO,.3)
	assert(w.velocity.length()>1.)
	f.release()
	w.velocity=Vector2.ZERO
	w.driving=false
	move(w,w.city.HUBS[0])
	for i in 10: w.region_tick(1.5)
	print("metro ",w.enemies.size())
	assert(w.enemies.size()>26)
	clear(w)
	var site=w.SITES[3]
	w.repair(site,true)
	move(w,site)
	w.establish(site)
	w.homestead.surveyed.append(site)
	w.clock=0.
	w.apply_light()
	assert(w.camera.environment.ambient_light_energy>.5)
	assert(w.construction.limit(w,site)==4)
	var gate=w.gate(site)
	var wall=gate+Vector2(3,0)
	var door=w.openings.entries[gate]
	assert(w.openings.flip(w,door,true))
	w.spawn(wall+Vector2.DOWN)
	var foe=w.enemies.back()
	for i in 180: f.siege(w,foe,.1)
	print("wall ",f.damage," foe ",foe.p," gate ",gate)
	assert(not w.grid.is_point_solid(Vector2i(wall)))
	assert(foe.p.y<wall.y)
	w.spawn(gate+Vector2.DOWN)
	for i in 180: f.siege(w,w.enemies.back(),.1)
	assert(door.open and door.broken)
	clear(w)
	w.stock.counts.DriverBook=1
	w.stock.use(w,"DriverBook")
	assert(w.stock.counts.DriverBook==1)
	w.skills.travel_extra(w,0,600.)
	assert(w.people[0].driver==1)
	w.stock.counts.Cure=1
	w.people[0].fever=120.
	w.people[0].exposure=100
	w.stock.use(w,"Cure")
	assert(not w.recovery_team.infected(w.people[0]))
	w.stock.counts.AimBook=10
	for i in 75: w.skills.shot(w,9.,"Rifle")
	assert(w.xp[0]==56)
	w.skills.choose(w,null,0,0)
	w.skills.shot(w,9.,"Rifle")
	assert(w.skills.mastery[0]>0)
	for k in ["SMG","DMR"]:
		w.owned.append(k)
		w.choose_weapon(k)
		w.charge(4)
		assert(w.mag()==4)
		w.cooldown=0.
		w.fire(Vector2.UP)
		assert(w.mag()==3)
	w.stock.page=2
	w.pack=true
	await redraw(w)
	w.pack=false
	w.checkpoint()
	var data=w.read_run()
	print("transfer ",w.transfer.valid(data))
	assert(not w.transfer.decode(w.transfer.encode(data)).is_empty())
	w.free()
	await process_frame
	w=start(true)
	assert(w.people[0].driver==1)
	assert(w.frontier.surveyed.size()==4 and w.mag()==3)
	assert(not w.grid.is_point_solid(Vector2i(wall)))
	w.defense.finish(w,site,false)
	assert(w.grid.is_point_solid(Vector2i(wall)))
	print("PASS 46")
	w.free()
	quit()
