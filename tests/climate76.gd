extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://climate76.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var c=w.climate
	var o=w.outbreak
	var x=w.outskirts
	for day in [1,2]:
		w.defense.day=day
		for i in 50: assert(o.roll(w,w.player)==0)
	assert(x.active.is_empty())
	w.defense.day=4
	x.spread(w)
	assert(x.active.size()==2)
	w.defense.day=5
	var original=x.active.duplicate()
	var pool=x.homes.keys().filter(func(p):return x.eligible(w,p))
	var expected=c.neighbour(pool,original)
	assert(expected!=null)
	x.spread(w)
	assert(x.active[2]==expected)
	x.spread(w)
	assert(x.active.size()==4)
	print("PASS early days, neighbour infection and daily limit")
	w.defense.day=3
	w.clock=fposmod(25.-76.-74.,240.)
	w.apply_light()
	assert(c.storm>.95 and c.flash>.95 and c.title=="พายุ")
	assert(c.sound(12.)<9. and c.sound(25.)>=20. and c.sight()<.75)
	w.velocity=Vector2.ZERO
	var idle=c.engine(w)
	w.velocity=Vector2.RIGHT*12.
	assert(c.engine(w)>idle+12.)
	w.velocity=Vector2.ZERO
	w.clock=61.
	w.apply_light()
	assert(c.fog>.6)
	print("PASS storm, visibility, noise and engine")
	w.defense.day=6
	w.clock=220.
	w.apply_light()
	w.spawn(Vector2(0,-160),0,6)
	var hunter=w.enemies.back()
	assert(hunter.variant==6)
	o.react(w,hunter,[hunter.p+Vector2.LEFT*3,null,true],.1)
	assert(o.speed(w,hunter)>2.)
	o.react(w,hunter,null,1.5)
	assert(o.speed(w,hunter)<2.)
	var r=o.roaming
	var g={"p":hunter.p,"next":1,"count":2,"noise":hunter.p,"time":0.,"members":[hunter],"reserve":[[0,7,5]]}
	r.groups=[g]
	w.player=hunter.p+Vector2(41,0)
	r.step(w,g,.5)
	assert(g.p.distance_to(hunter.p)<.01)
	w.player=w.SITES[2]
	w.establish(w.player)
	r.hear(w,w.camp,32.)
	assert(g.time==0.)
	w.defense.raid(w)
	assert(w.defense.horde.any(func(e):return e.variant==7))
	w.checkpoint()
	var s=w.transfer.decode(w.transfer.encode(w.read_run()))
	assert(not s.is_empty() and 6 in s[24][23].variants and 7 in s[24][23].variants)
	s[24][23].variants[0]=8
	assert(not w.transfer.valid(s))
	print("PASS hunter burst, partial group, safe zone, siege and save validation")
	w.free()
	quit()
