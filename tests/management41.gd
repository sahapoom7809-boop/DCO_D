extends SceneTree
const SLOT="user://management41.save"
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
	var site=w.SITES[2]
	clear(w)
	move(w,site)
	w.repair(site,true)
	w.establish(site)
	w.homestead.surveyed.append(site)
	w.parts=48
	w.interact()
	var b=w.command
	assert(w.managing and b.overview and b.selected==-1)
	await redraw(w)
	tap(w,b.button(w,1))
	assert(b.selected==1)
	tap(w,b.button(w,"up"))
	assert(not w.managing and w.construction.job.kind==1)
	finish_job(w)
	assert(w.level(1)==1)
	var g=w.guards[1]
	g.p=site+Vector2(1,0)
	g.body.position=w.pos(g.p)
	var j=w.journey
	j.open(w,g)
	var mouse=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.position=j.button(w,3).get_center()
	mouse.pressed=true
	w._input(mouse)
	assert(w.tenure.focus==site)
	press(w,KEY_R)
	assert(j.chat.details)
	press(w,KEY_DOWN)
	press(w,KEY_ENTER)
	assert(j.topic.contains("ประชิด"))
	await redraw(w)
	press(w,KEY_ESCAPE)
	press(w,KEY_1)
	assert(g.joined)
	g.hp=33
	g.life.food=25
	g.ammo=5
	w.meals=1
	w.kits=1
	w.reserve[1]=11
	tap(w,j.chat.tab(w))
	tap(w,j.button(w,0))
	assert(j.line==j.story(g.bio,g.id)[0])
	tap(w,j.button(w,2))
	press(w,KEY_4)
	press(w,KEY_5)
	press(w,KEY_5)
	assert(w.reserve[1]==4 and g.ammo==12 and w.meals==0 and w.kits==0 and g.hp==73 and g.life.food==70)
	press(w,KEY_ESCAPE)
	press(w,KEY_1)
	assert(g.order=="base" and j.talking==null)
	w.give_order(g,"follow")
	j.open(w,g)
	press(w,KEY_4)
	assert(g.life.preference==8 and g.order=="base")
	g.hp=95
	g.life.energy=90.
	var f=w.townsfolk.groups[0]
	f.state="quiet"
	f.goods=2
	j.open(w,f.members[1])
	press(w,KEY_R)
	assert(j.chat.details)
	await redraw(w)
	press(w,KEY_2)
	assert(f.goods==2 and w.kits==0)
	f.state="ally"
	w.tenure.influence=55
	press(w,KEY_2)
	press(w,KEY_2)
	assert(f.goods==1 and w.kits==1 and w.tenure.influence==0)
	press(w,KEY_6)
	press(w,KEY_ESCAPE)
	assert(j.talking==null)
	w.stash={"Parts":3,"Food":2}
	w.managing=true
	b.open(w)
	tap(w,Rect2(b.anchor(w,1)-Vector2.ONE,Vector2.ONE*2))
	assert(b.selected==1)
	await redraw(w)
	tap(w,b.button(w,"staff"))
	assert(g.life.preference==1 and w.choose_job(g)==1)
	tap(w,b.button(w,"start"))
	press(w,KEY_F)
	assert(w.stash.Parts==2 and b.batches[1]==180.)
	tap(w,b.button(w,"build"))
	assert(not b.overview)
	await redraw(w)
	press(w,KEY_B)
	press(w,KEY_E)
	assert(not w.managing)
	w.homestead.alarm=true
	b.tick(w,5.)
	assert(b.batches[1]==180.)
	w.homestead.alarm=false
	w.begin_shift(g,1)
	g.active=true
	assert(b.speed(w,1)>=1.25)
	g.active=false
	w.end_shift(g)
	move(w,w.pad_at(site,1)+Vector2.DOWN)
	w.activities.start(w,1)
	w.production(60./w.GAME_MINUTES_PER_SECOND)
	assert(b.batches[1]==120.)
	w.checkpoint()
	var saved=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(saved))==saved)
	var invalid=saved.duplicate(true)
	invalid[24][23].batches[1]=-1.
	assert(w.transfer.decode(w.transfer.encode(invalid)).is_empty())
	print("conversation, keyboard, touch, tasks, stock, production timer and import checks passed")
	w.free()
	w=start(true)
	b=w.command
	assert(w.guards[1].life.preference==1 and b.batches[1]==120.)
	w.activities.start(w,1)
	w.production(120./w.GAME_MINUTES_PER_SECOND)
	move(w,site)
	assert(b.batches.is_empty() and w.stash.Food==5 and w.stash.Parts==2)
	w.production(1.)
	assert(w.stash.Food==5 and w.meals==0)
	clear(w)
	w.managing=true
	b.open(w)
	for k in [0,2,3,4,5]:
		w.improve(k)
		finish_job(w)
		assert(w.level(k)==1)
		w.managing=true
		press(w,KEY_1+k)
		await redraw(w)
	w.stash={"Food":2,"Parts":2,"Pistol rounds":12}
	for k in [0,2,3,4]: b.order(w,k)
	assert(w.stash.is_empty() and b.batches.size()==4)
	for id in [0,2,3,4]:
		move(w,w.pad_at(site,id)+Vector2.DOWN)
		w.activities.start(w,id)
		b.tick(w,186./w.GAME_MINUTES_PER_SECOND)
	move(w,site)
	assert(w.stash.Medkit==1 and w.stash["Rifle rounds"]==10 and w.stash.Parts==1 and w.stash["Pistol rounds"]==16)
	b.order(w,1)
	assert(not w.stash.has("Parts"))
	b.refund(w)
	assert(w.stash.Parts==1 and b.batches.is_empty())
	tap(w,b.button(w,"stock"))
	assert(w.pack and not w.managing)
	print("resume, all 6 building panels, 5 recipes, single payouts and base warehouse passed")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	quit()
