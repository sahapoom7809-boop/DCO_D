extends SceneTree
const SLOT="user://rooms43.save"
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
	var g=w.guards[4]
	w.parts=3000
	for i in 6:
		var site=w.SITES[i]
		var f=w.forts[site]
		w.repair(site,true)
		move(w,site)
		w.establish(site)
		clear(w)
		w.give_order(g,"base")
		var seen=[]
		for k in 6:
			var at=w.pad_at(site,k)
			var target=at+Vector2.DOWN
			for pt in w.rooms.footprint(w,site,k):
				assert(w.homestead.inside(w,site,pt))
				assert(not pt in seen and w.floor_clear(pt))
				if not pt in seen: seen.append(pt)
			for l in k:
				assert(not w.command.tile(w,k).intersects(w.command.tile(w,l)))
			assert(w.floor_clear(target))
		for batch in [[5,3,0],[2,4,1]]:
			for k in batch:
				for rank in range(1,4):
					w.improve(k)
					assert(w.construction.job.kind==k and w.construction.job.at==w.pad_at(site,k))
					finish_job(w)
					assert(w.level(k)==rank and f.models[k].get_meta("tier")==rank)
				assert(w.floor_clear(w.pad_at(site,k)+Vector2.DOWN))
				assert(not w.floor_clear(w.pad_at(site,k)))
				g.p=w.gate(site)+Vector2.UP
				w.begin_shift(g,k)
				print("base ",i," job ",k," target ",g.life.target-site)
				assert(g.life.target==w.pad_at(site,k)+Vector2.DOWN)
				assert(not w.nav.get_point_path(Vector2i(site),Vector2i(g.life.target)).is_empty())
				if k in w.rooms.INDOOR: assert(w.rooms.inside(w,g.life.target)==k)
				g.p=g.life.target
				g.body.position=w.pos(g.p)
				w.routine(g,.05)
				assert(g.active)
				w.end_shift(g)
			var side=maxi(w.rooms.extents(i),6)+1
			for x in range(-side,side+1):
				for y in [-7,3]:
					var point=site+Vector2(x,y)
					if not w.floor_clear(point): print("blocked perimeter ",i," ",point-site)
					assert(w.floor_clear(point))
			for x in [-side,side]:
				for y in range(-7,4): assert(w.floor_clear(site+Vector2(x,y)))
			for p in f.doors+[w.gate(site)+Vector2.DOWN]:
				assert(not w.nav.get_point_path(Vector2i(site),Vector2i(p)).is_empty())
			w.managing=true
			w.command.open(w)
			await redraw(w)
			for k in batch:
				tap(w,w.command.tile(w,k))
				assert(w.command.selected==k)
			w.managing=false
			move(w,w.gate(site)+Vector2.DOWN)
			assert(f.roof.visible)
			move(w,site+Vector2(-f.width-1,0))
			assert(not f.roof.visible)
			move(w,site)
			w.tenure.dismantle(w,site)
			for p in seen: assert(w.floor_clear(p))
		print("Both construction orders passed at ",site)
	print("All six footprints, rooms, tier details, workers, gates, cutaways and navigation passed")
	w.free()
	quit()
