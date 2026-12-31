extends SceneTree
const SLOT="user://handover45.save"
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
	var site=w.SITES[2]
	var b=w.command
	var r=w.recovery_team
	clear(w)
	w.repair(site,true)
	move(w,site)
	w.establish(site)
	w.homestead.surveyed.append(site)
	w.finish_build(0)
	var g=w.guards[1]
	g.p=site+Vector2(1,1)
	g.body.position=w.pos(g.p)
	w.give_order(g,"base")
	w.owned=["Axe","Pistol","Shotgun"]
	w.preferred="Axe"
	w.choose_weapon("Pistol")
	w.rounds=[5,0]
	w.stock.cylinders=[0,3,0,0]
	w.reserve=[8,1]
	w.gear.Vest=2
	w.worn=["Vest"]
	w.kits=3
	g.bio.fever=180.
	g.bio.exposure=100
	var t=r.trade
	press(w,KEY_C)
	tap(w,r.button(w,-1))
	tap(w,r.button(w,-4))
	assert(t.shown)
	await redraw(w)
	tap(w,t.rect(w,0))
	tap(w,t.rect(w,-2))
	assert(w.rounds[0]==0 and w.selected=="Axe" and w.personal.kit(g).rounds[0]==5)
	tap(w,t.rect(w,2))
	press(w,KEY_ENTER)
	assert(w.kits==2 and w.personal.kit(g).kits==1)
	press(w,KEY_TAB)
	press(w,KEY_SPACE)
	assert(w.kits==3 and w.personal.kit(g).kits==0)
	tap(w,t.rect(w,4))
	press(w,KEY_SPACE)
	assert(w.reserve[0]==0 and w.personal.kit(g).reserve[0]==8)
	tap(w,t.rect(w,9))
	tap(w,t.rect(w,-3))
	tap(w,t.rect(w,-3))
	assert(w.gear.Vest==1 and w.protection()==2 and w.personal.kit(g).gear.Vest==1)
	tap(w,t.rect(w,21))
	press(w,KEY_ENTER)
	assert(w.stock.cylinders[1]==0 and w.personal.kit(g).cylinders[1]==3)
	tap(w,t.rect(w,40))
	tap(w,t.rect(w,-3))
	assert(w.rounds[0]==5 and w.personal.kit(g).rounds[0]==0 and g.bio.fever==180.)
	w.homestead.alarm=true
	tap(w,t.rect(w,2))
	press(w,KEY_ENTER)
	assert(w.kits==3)
	w.homestead.alarm=false
	press(w,KEY_G)
	assert(not t.shown and r.shown)
	press(w,KEY_ENTER)
	assert(r.shown and r.infected(g.bio))
	press(w,KEY_C)
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(state))==state)
	w.free()
	w=start(true)
	clear(w)
	g=w.guards[1]
	assert(w.personal.kit(g).cylinders[1]==3 and w.rounds[0]==5 and w.personal.kit(g).reserve[0]==8)
	assert(w.recovery_team.infected(g.bio))
	g.p=w.pad_at(w.camp,0)+Vector2.DOWN
	g.body.position=w.pos(g.p)
	w.recovery_team.recover(w,g,180.,1.)
	assert(w.recovery_team.switch_to(w,g))
	assert(w.stock.cylinders[1]==3 and "Shotgun" in w.owned and w.reserve[0]==8)
	print("Direct gear transfer, patient, armor, ammo, reload, save and switch passed")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	quit()
