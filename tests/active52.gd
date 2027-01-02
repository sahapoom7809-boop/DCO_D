extends SceneTree
const SLOT="user://active52.save"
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

func action(w,id):
	var a=w.activities
	var ids=a.options(w)
	print("controls ",ids," at ",w.player)
	assert(id in ids)
	tap(w,a.rect(w,ids.find(id)))
	assert(a.active==id)
	a.tick(w,.11,false,false)
	w.animate_player(.11,0.)
	assert(a.actor.tool.get_child_count()>0)

func test():
	root.size=Vector2i(1536,716)
	var w=start(false)
	var site=w.SITES[2]
	var b=w.command
	var r=w.recovery_team
	var a=w.activities
	var c=w.construction
	clear(w)
	w.wave=300.
	w.repair(site,true)
	move(w,site)
	w.establish(site)
	w.homestead.surveyed.append(site)
	w.parts=100
	w.hp=68
	for i in 6: r.wound(w,null,3,0)
	assert(not r.infected(w.people[0]) and w.people[0].exposure==48)
	var prev=r.remaining(w.people[0])
	r.hero_tick(w,200.,false)
	r.recover(w,null,300.,2.)
	assert(w.hp==68 and r.remaining(w.people[0])==prev)
	print("PASS no ward = no free recovery, 6 ordinary contacts < infection")
	w.improve(0)
	assert(not c.job.is_empty())
	move(w,c.job.at+Vector2.DOWN*1.35)
	c.tick(w,10.)
	assert(c.job.done==0)
	action(w,-1)
	c.tick(w,2.)
	assert(c.job.done>0.)
	a.tick(w,.1,true,false)
	assert(a.active== -2)
	var done=c.job.done
	c.tick(w,3.)
	assert(c.job.done==done)
	action(w,-1)
	c.tick(w,900.)
	assert(w.level(0)==1 and a.active== -2)
	assert(not w.homestead.alarm)
	r.hero_tick(w,500.,false)
	assert(r.remaining(w.people[0])==prev)
	action(w,6)
	r.hero_tick(w,500.,false)
	assert(r.remaining(w.people[0])==0. and a.active== -2)
	print("PASS construction opt in, interruption, ward location and start")
	move(w,site)
	w.improve(3)
	move(w,c.job.at+Vector2.DOWN*1.1)
	action(w,-1)
	c.tick(w,900.)
	assert(w.level(3)==1)
	move(w,site)
	w.stash.Parts=5
	b.order(w,3)
	assert(b.batches.has(3))
	b.tick(w,40.)
	assert(b.batches[3]==180.)
	w.production(100.)
	var ammo=w.stash.get("Pistol rounds",0)
	print("prior ammo ",ammo)
	move(w,w.pad_at(site,3)+Vector2.DOWN*1.31)
	action(w,3)
	b.tick(w,5./w.GAME_MINUTES_PER_SECOND)
	assert(is_equal_approx(b.batches[3],175.-5.*w.skills.expertise(w,3)))
	tap(w,a.rect(w,0))
	assert(a.active== -2)
	b.tick(w,10.)
	assert(is_equal_approx(b.batches[3],175.-5.*w.skills.expertise(w,3)))
	action(w,3)
	b.tick(w,200.)
	assert(not b.batches.has(3) and w.stash["Pistol rounds"]>=ammo+12 and a.active== -2)
	print("PASS manual production pauses, resumes, delivers")
	move(w,site)
	var g=w.guards[1]
	g.p=site+Vector2.DOWN
	g.body.position=w.pos(g.p)
	w.give_order(g,"base")
	g.hp=66
	r.wound(w,g,14)
	g.p=r.ward(w)+Vector2.DOWN
	g.body.position=w.pos(g.p)
	w.begin_shift(g,0)
	g.active=true
	w.prepare_pose(g)
	g.fire=0.
	g.ammo=6
	w.spawn(g.p+Vector2.RIGHT*.95,0,1,true)
	w.defense.horde.append(w.enemies.back())
	var enemy=w.enemies.back()
	enemy.hp=20
	w.homestead.cooldown=0.
	w.defend(.05)
	print("defense ",g.task," job ",g.life.job," ammo ",g.ammo," alarm ",w.homestead.alarm)
	assert(w.homestead.alarm and g.life.job== -1 and g.ammo<6)
	w.harm_survivor(g,101)
	assert(r.coma(g) and not g.body.visible and g.id in w.aftermath.wounded)
	assert(w.aftermath.wounded[g.id].position.y>.5)
	var seconds=g.down
	w.defend(1.)
	assert(g.hp==0 and g.down==seconds and not g.active)
	clear(w)
	w.homestead.cooldown=0
	w.homestead.tick(w,.3)
	print("PASS injured defends, coma stays in bed under attack")
	w.change_view()
	assert(w.forts[site].roof.visible)
	for row in w.interior_walls: assert(row[1].visible)
	w.rig.tilt=.58
	w.follow()
	assert(w.forts[site].roof.position.y>1. and w.camera.position.y<=2.901)
	var store=w.roofs.keys()[0]
	move(w,store)
	assert(w.roofs[store].visible and w.roofs[store].scale.y>1.3 and w.camera.position.y<=2.941)
	w.change_view()
	assert(not w.roofs[store].visible)
	print("PASS solid building, indoor camera, overhead cutaway")
	var tr=w.tracks
	for p in [Vector2.ZERO,Vector2(3,0),Vector2(6,3),Vector2(3,0),Vector2(65,93)]:
		w.player=p
		tr.record(w)
	assert(tr.lines.size()==4)
	move(w,site)
	w.toggle_map()
	await redraw(w)
	w.toggle_map()
	w.checkpoint()
	var save=w.read_run()
	print("save bytes ",var_to_bytes(save).size())
	assert(w.transfer.valid(save))
	assert(w.transfer.decode(w.transfer.encode(save))==save)
	w.free()
	await process_frame
	w=start(true)
	assert(w.tracks.lines.size()==4)
	g=w.guards[1]
	assert(w.recovery_team.coma(g))
	clear(w)
	w.homestead.cooldown=0
	w.defend(.2)
	w.aftermath.tick(w,1.)
	assert(g.id in w.aftermath.wounded)
	g.down=.1
	w.defend(.3)
	assert(g.hp==24 and g.id not in w.aftermath.wounded)
	print("PASS saved trail, carried-over coma, ward wake-up")
	w.free()
	quit()
