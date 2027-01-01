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
	w.slot="user://yard62.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	w.player=w.SITES[2]
	w.establish(w.player)
	var d=w.daily
	var r=w.recovery_team
	var o=w.ops
	w.stash={"Parts":30}
	d.build(w,6)
	d.build(w,7)
	assert(d.addons(w).is_empty() and w.stash.Parts==30)
	w.finish_build(0)
	w.finish_build(2)
	w.player=w.camp
	tap(w,w.team_button())
	tap(w,o.rect(w,-1))
	tap(w,o.rect(w,-3))
	assert(o.yard)
	tap(w,o.rect(w,22))
	tap(w,o.rect(w,23))
	assert(d.beds(w)==4 and r.capacity(w)==2 and w.stash.Parts==20)
	assert(d.yard_nodes.size()==2 and d.counts(w)==[2,2])
	for size in [Vector2(1280,720),Vector2(1600,720),Vector2(1280,960)]:
		w.hud.size=size
		assert(Rect2(Vector2.ZERO,size).encloses(o.remove_button(w,7)))
		w.hud.queue_redraw()
		await process_frame
		await process_frame
	w.checkpoint()
	var saved=w.read_run()
	assert(w.transfer.valid(saved))
	var original=saved.duplicate(true)
	saved[24][23].yards53[w.camp].append(7)
	assert(not w.transfer.valid(saved))
	var a=w.guards[0]
	var b=w.guards[1]
	for g in [a,b,w.guards[2]]:
		g.p=w.camp+Vector2(g.id,1)
		w.give_order(g,"base")
		assert(g.joined)
		g.life.job=6
	assert(d.can_sleep(w))
	tap(w,o.remove_button(w,6))
	tap(w,o.remove_button(w,6))
	assert(d.beds(w)==4 and w.stash.Parts==20)
	w.guards[2].life.job=-1
	a.life.job=0
	a.bio.injury=100.
	b.life.job=-1
	b.bio.fever=100.
	assert(not r.can_admit(w,b))
	w.stash.Cure=1
	assert(r.can_admit(w,b))
	b.life.job=0
	assert(r.occupied(w)==2 and not r.can_admit(w,null))
	d.salvage(w,7)
	assert(r.capacity(w)==2)
	b.life.job=-1
	tap(w,o.remove_button(w,7))
	assert(o.removing==7 and r.capacity(w)==2)
	tap(w,o.rect(w,23))
	assert(o.removing==-1)
	tap(w,o.remove_button(w,7))
	tap(w,o.remove_button(w,7))
	assert(r.capacity(w)==1 and not r.can_admit(w,b) and w.stash.Parts==23)
	w.homestead.alarm=true
	d.salvage(w,6)
	assert(d.beds(w)==4)
	w.homestead.alarm=false
	d.salvage(w,6)
	d.salvage(w,6)
	assert(w.stash.Parts==25 and d.yard_nodes.is_empty() and d.counts(w)==[2,0])
	w.free()
	w=load("res://main.tscn").instantiate()
	w.slot="user://yard62.save"
	w.auto_save=true
	w.launch_mode=2
	assert(w.store_run(original))
	root.add_child(w)
	w.set_physics_process(false)
	while w.boot_step>0 and not w.launch_error: w.load_next()
	assert(w.game_ready)
	assert(w.daily.yard_nodes.size()==2 and w.daily.beds(w)==4 and w.recovery_team.capacity(w)==2)
	print("PASS yard tents, medical gates, occupancy, save validation and confirmed salvage")
	w.free()
	quit()
