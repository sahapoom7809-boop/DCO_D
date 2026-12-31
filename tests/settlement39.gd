extends SceneTree
func _initialize():
	call_deferred("test")

func press(w,key):
	var event=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	w._input(event)

func tap(w,r):
	var e=InputEventScreenTouch.new()
	e.position=r.get_center()
	e.pressed=true
	e.index=0
	w._input(e)
	e.pressed=false
	w._input(e)

func clear_foes(w):
	for e in w.enemies:
		e.body.queue_free()
	w.enemies.clear()

func finish_job(w):
	var origin=w.player
	w.player=w.construction.job.at+Vector2.DOWN
	w.hero.position=w.pos(w.player)
	w.activities.start(w,-1)
	w.construction.tick(w,360.)
	w.player=origin
	w.hero.position=w.pos(origin)

func test():
	var w=load("res://main.tscn").instantiate()
	w.run_seed=76
	w.auto_save=false
	w.slot="user://settlement39-test.save"
	root.add_child(w)
	w.journey.choose(w,0)
	w.set_physics_process(false)
	w.set_process(false)
	clear_foes(w)
	var screen=w.get_viewport()
	var before=[screen.msaa_3d,screen.scaling_3d_scale,w.sun.shadow_enabled,w.torch.shadow_enabled]
	w.clock=211.
	press(w,KEY_G)
	assert(w.waiting)
	for i in 80:
		tap(w,w.graphics_button())
		assert(w.quality==(3+i)%4)
		assert(w.sun.shadow_enabled==(w.quality>=2))
		assert(before[0]==screen.msaa_3d and before[3]==w.torch.shadow_enabled)
	tap(w,w.pause_rect(0))
	assert(w.lamp.light_energy>1. and w.torch.visible and w.torch.light_energy>8.)
	assert(w.asphalt.get_shader_parameter("torch_power")>0.)
	press(w,KEY_L)
	assert(not w.torch.visible and w.asphalt.get_shader_parameter("torch_power")==0.)
	press(w,KEY_L)
	w.kits=2
	w.meals=3
	w.hp=42
	w.food=20
	w.toggle_pack()
	tap(w,w.use_button())
	assert(w.hp==42 and w.food==20)
	tap(w,w.bag_rect(w.pockets.find("Medkit")))
	tap(w,w.use_button())
	assert(w.hp>42 and w.kits==1 and w.food==20)
	tap(w,w.bag_rect(w.pockets.find("Food")))
	press(w,KEY_ENTER)
	assert(w.food==65 and w.meals==2 and w.kits==1)
	w.toggle_pack()
	print("80 preset changes, night beam and single contextual use passed")
	var h=w.homestead
	w.parts=250
	for site in w.SITES:
		clear_foes(w)
		w.player=w.gate(site)+Vector2.DOWN
		w.hero.position=w.pos(w.player)
		w.follow()
		h.tick(w,.3)
		var f=w.forts[site]
		print(site," inside ",h.count(w,site)," expected ",f.slots-1)
		assert(h.count(w,site)==f.slots-1 and site in h.surveyed and f.roof.visible)
		assert(w.clear_at(w.gate(site)))
		w.interact()
		if not f.fixed: finish_job(w)
		assert(f.fixed)
		w.player=site
		w.hero.position=w.pos(site)
		w.follow()
		assert(not f.roof.visible and not w.clear_at(site+Vector2.UP))
		w.interact()
		assert(w.camp!=site and w.tenure.panel==site)
		w.tenure.close(w)
		var last=w.enemies.back()
		for e in w.enemies.duplicate():
			if e!=last:
				e.body.queue_free()
				w.enemies.erase(e)
		w.claim(site)
		assert(w.camp!=site and h.count(w,site)==1)
		w.tenure.close(w)
		w.player=w.HOME
		w.region_tick(2.)
		assert(h.count(w,site)==1)
		clear_foes(w)
		w.player=site+Vector2(0,3.7)
		w.claim(site)
		assert(w.camp!=site)
		w.player=site
		w.establish(site)
		assert(w.camp==site and w.near_store())
		w.interact()
		assert(w.managing)
		tap(w,w.fort_rect(14))
		assert(w.pack and not w.managing)
		w.toggle_pack()
		for k in f.slots:
			w.improve(k)
			finish_job(w)
		print("Facilities ",f.levels," job ",w.construction.job," near ",w.near_store())
		assert(f.levels.size()==f.slots)
		for point in f.doors+[w.gate(site)+Vector2.DOWN]:
			if w.nav.get_point_path(Vector2i(site),Vector2i(point)).is_empty(): print("Blocked ",point-site)
			assert(not w.nav.get_point_path(Vector2i(site),Vector2i(point)).is_empty())
		for j in f.slots:
			var focus=w.pad_at(site,j)
			var target=w.open_spot(focus+Vector2(0,2),focus)
			assert(not w.nav.get_point_path(Vector2i(site),Vector2i(target)).is_empty())
	print("Six fenced houses, secure gate, complete clearance, desk, roof, routes and storage passed")
	var base=w.SITES[2]
	w.player=base
	w.hero.position=w.pos(base)
	w.establish(base)
	w.stash.clear()
	var bag=w.carried().duplicate(true)
	w.production(90./w.CLOCK_SPEED)
	assert(w.carried()==bag)
	for k in ["Pistol rounds","Rifle rounds"]: assert(w.stash.get(k,0)==0)
	for k in ["Medkit","Food","Parts"]:
		assert(w.stash.get(k,0)>0)
	var g=w.guards[4]
	g.need=""
	g.hp=100
	g.ammo=10
	g.fire=0.
	g.p=base+Vector2(-3,1)
	g.body.position=w.pos(g.p)
	w.give_order(g,"base")
	w.begin_shift(g,1)
	g.p=g.life.target
	g.body.position=w.pos(g.p)
	w.routine(g,.1)
	assert(g.active)
	w.spawn(w.gate(base)+Vector2.DOWN*3)
	w.defense.horde=[w.enemies.back()]
	w.defend(.25)
	print("Response ",g.task," at ",g.p-base)
	assert(not g.active and g.life.job<0 and h.alarm)
	clear_foes(w)
	w.defense.horde=[]
	w.spawn(base+Vector2(0,4))
	var foe=w.enemies.back()
	foe.hp=10
	for i in 200:
		w.defend(.05)
		if foe.hp<10: break
	print("Intruder ",foe.hp," guard ",g.p-base," ",g.task)
	assert(foe.hp<10 and g.ammo<10)
	clear_foes(w)
	w.defend(.4)
	assert(not h.alarm)
	w.parts=3
	w.stash.Parts=w.build_cost(0)+1
	w.improve(0)
	assert(w.parts==3 and w.stash.Parts==1)
	w.improve(1)
	assert(w.construction.pending==[1] and w.construction.reserved_parts[1]==1 and w.stash.get("Parts",0)==0)
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(state))==state and state[24][23].surveyed.size()==6)
	print("Warehouse, raid response, counterattack, save transfer passed")
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://settlement39-test.save"
	root.add_child(w)
	w.auto_save=false
	press(w,KEY_ENTER)
	assert(w.camp==base and w.construction.reserved_parts[1]==1)
	w.construction.undo(w)
	assert(w.stash.Parts==1 and w.parts==3)
	for site in w.SITES:
		w.player=site
		w.homestead.tick(w,.2)
		assert(w.homestead.count(w,site)==0)
	print("Paid from warehouse, queued, reloaded, refunded to source and no respawn passed")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settlement39-test.save"))
	quit()
