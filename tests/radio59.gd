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
	w.slot="user://radio59.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	w.player=w.SITES[2]
	w.establish(w.player)
	var p=w.patrol
	w.defense.day=3
	for i in 2:
		var g=w.guards[i]
		g.p=w.camp+Vector2(i,1)
		w.give_order(g,"base")
		g.ammo=0 if i==0 else 5
		p.launch(w,[i],2,false,0,false)
		assert(g.life.has("trip"))
	var a=w.guards[0]
	var b=w.guards[1]
	var t=a.life.trip
	p.tick(w,a,t.leg+1.)
	assert(p.emergency(w) and p.helper(w,t)==null)
	p.tick(w,b,t.leg+1.)
	assert(p.helper(w,t)==b)
	b.ammo=2
	assert(not p.assist(w,t) and b.ammo==2)
	b.ammo=5
	b.life.trip.zone=1
	assert(not p.assist(w,t))
	b.life.trip.zone=0
	tap(w,w.team_button())
	tap(w,w.hub.tab(w,0))
	tap(w,p.rect(w,-7))
	assert(p.overview and p.leaders(w)[0]==a)
	for size in [Vector2(1280,720),Vector2(1600,720),Vector2(1280,960)]:
		w.hud.size=size
		assert(Rect2(Vector2.ZERO,size).encloses(p.team_row(w,8)))
		w.hud.queue_redraw()
		await process_frame
		await process_frame
	tap(w,p.team_row(w,0))
	assert(p.viewing==a.id and not p.overview)
	tap(w,p.rect(w,-6))
	assert(t.sos==0 and b.ammo==2 and not p.emergency(w))
	assert(not p.assist(w,t) and b.ammo==2)
	w.hub.back(w)
	assert(p.overview and p.viewing==-1)
	w.hub.back(w)
	assert(not p.overview and p.panel)
	p.tick(w,a,100.)
	assert(t.load>0)
	w.checkpoint()
	assert(w.transfer.valid(w.read_run()))
	print("PASS multi-team SOS priority, eligibility, ammo, mobile navigation, save and continued search")
	w.free()
	quit()
