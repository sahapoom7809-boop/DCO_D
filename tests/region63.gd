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
	w.slot="user://region63.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var ext=w.outskirts
	assert(ext.active.is_empty())
	w.defense.day=4
	ext.spread(w)
	var houses=w.tenure.nests.keys().filter(func(site):return not w.forts.has(site))
	print("Extensions ",ext.streets," nests ",houses," guards ",w.guards.size())
	assert(ext.streets.size()>=12 and houses.size()==2 and w.guards.size()==10)
	for site in w.city.buildings:
		if w.city.buildings[site].kind==3:
			for pt in w.cache_rooms.get(site,[]):
				assert(pt.x-site.x>=-2 or pt.y>=site.y)
	for pt in w.caches:
		var c=w.caches[pt]
		if c.kind=="FRIDGE":
			for key in c.items: assert(key in ["Water","Food","Coffee","Snack"])
	var f=w.SITES[1]
	w.map_open=true
	tap(w,w.tenure.map_button(w))
	assert(w.tenure.panel==null)
	w.map_open=false
	w.player=f
	ext.tick(w)
	assert(f in ext.discovered)
	w.player=w.city.avenues.camps[0]
	ext.tick(w)
	assert(w.player in ext.discovered)
	w.city.target=null
	w.city.mark(w,w.hud.size*.5+w.player*w.frontier.SCALE)
	assert(w.city.target==null)
	var house=houses[0]
	var before_nest=w.enemies.size()
	w.player=w.tenure.nests[house].at
	ext.tick(w)
	assert(house in ext.alerted)
	assert(w.enemies.size()>=before_nest+7 and w.enemies[before_nest].variant==3)
	w.selected="Pistol"
	w.rounds[0]=5
	w.fire(Vector2.RIGHT)
	assert(w.tenure.nests[house].hp==10 and w.rounds[0]==4)
	w.cooldown=0.
	w.selected="Hammer"
	w.tenure.smash(w)
	w.resolve_swing()
	assert(w.tenure.nests[house].hp==6)
	w.swing_time=0.
	w.tenure.hit(w,house,6)
	w.tenure.tick(w,3.,false)
	assert(house in ext.cleared)
	w.player=f
	w.establish(f)
	w.finish_build(2)
	w.stash.Parts=30
	for i in 2: w.daily.build(w,6)
	assert(w.daily.beds(w)==6)
	for g in w.guards:
		assert(w.journey.story(g.bio,g.id).size()==3)
		g.p=f+Vector2(0,1)
		w.give_order(g,"base")
	assert(w.members().size()==10 and w.daily.shortage(w)==5)
	w.rescue.add(w,[0,"joined",1],f)
	w.give_order(w.guards.back(),"base")
	w.rescue.add(w,[2,"joined",2],f)
	w.give_order(w.guards.back(),"base")
	assert(w.members().size()==12)
	w.team_open=true
	for section in [0,2,3,5]:
		tap(w,w.hub.tab(w,section))
		w.hud.queue_redraw()
		await process_frame
		await process_frame
		w.hub.back(w)
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.valid(state))
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://region63.save"
	w.auto_save=true
	w.launch_mode=2
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready and w.guards.size()==12 and w.daily.beds(w)==6)
	assert(house not in w.tenure.nests and f in w.outskirts.discovered)
	print("PASS outlying streets, infected homes, cell, discovery, beds and 12 survivors on reload")
	w.free()
	quit()
