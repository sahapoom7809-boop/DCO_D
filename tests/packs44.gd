extends SceneTree
const SLOT="user://packs44.save"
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
	var g=w.guards[1]
	g.p=site+Vector2(1,1)
	g.body.position=w.pos(g.p)
	w.give_order(g,"base")
	var founder=w.people[0].name
	var mate=g.title
	w.owned=["Axe","Pistol","Rifle","Shotgun","Revolver"]
	w.unlocked=true
	w.choose_weapon("Pistol")
	w.rounds=[6,14]
	w.reserve=[11,9]
	w.stock.cylinders=[2,5,0,0]
	w.gear.Vest=1
	w.worn=["Vest"]
	w.show_armor()
	w.parts=22
	w.kits=7
	w.meals=4
	w.stock.counts.Water=3
	w.stock.timers.append([site,3.,0.])
	w.stash={"Food":8}
	w.pockets[2]="Food"
	w.pockets[3]="Medkit"
	press(w,KEY_TAB)
	assert(w.near_store() and w.pack)
	tap(w,w.bag_button(1))
	assert(w.personal.weapons_page)
	tap(w,w.bag_rect(0))
	tap(w,w.bag_button(5))
	assert(w.personal.locker.Pistol==[6] and w.selected=="Axe" and w.rounds==[0,14])
	w.drop_slot(1,16)
	assert(not w.unlocked and w.personal.locker.Rifle==[14])
	press(w,KEY_V)
	w.drop_slot(9,17)
	assert(w.personal.locker.Shotgun==[5] and w.stock.cylinders==[2,0,0,0])
	await redraw(w)
	press(w,KEY_ESCAPE)
	var bag=w.personal.capture(w)
	var guard_ammo=g.ammo
	press(w,KEY_C)
	press(w,KEY_V)
	press(w,KEY_1)
	press(w,KEY_ENTER)
	assert(w.people[0].name==mate and g.title==founder)
	assert(w.kits==0 and w.parts==0 and w.meals==0 and w.reserve==[0,0])
	assert(w.worn.is_empty() and w.stock.counts.Water==0 and w.stock.timers.size()==1)
	assert(w.owned.size()==1 and w.selected in w.CLOSE and g.ammo==guard_ammo)
	move(w,site)
	press(w,KEY_TAB)
	press(w,KEY_U)
	tap(w,w.bag_rect(16))
	await redraw(w)
	tap(w,w.bag_button(0))
	assert(w.rounds==[6,0] and w.owned.has("Pistol") and not w.personal.locker.has("Pistol"))
	press(w,KEY_ESCAPE)
	w.choose_weapon("Pistol")
	w.charge(-1)
	w.meals=2
	var kit=w.personal.capture(w)
	w.checkpoint()
	var state=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(state))==state)
	var wrong=state.duplicate(true)
	wrong[24][23].locker.Shotgun[0]=6
	assert(w.transfer.decode(w.transfer.encode(wrong)).is_empty())
	wrong=state.duplicate(true)
	wrong[24][23].packs[g.id].pockets[0]="Vest"
	assert(w.transfer.decode(w.transfer.encode(wrong)).is_empty())
	print("touch, keyboard, all magazines, sharing and save validation passed")
	w.free()
	w=start(true)
	clear(w)
	g=w.guards[1]
	assert(w.personal.capture(w)==kit and w.personal.packs[g.id]==bag)
	assert(w.personal.locker=={"Rifle":[14],"Shotgun":[5]})
	assert(w.recovery_team.switch_to(w,g))
	assert(w.personal.capture(w)==bag and w.protection()==2 and w.armor_models.Vest.visible)
	assert(w.people[0].name==founder and w.personal.packs[g.id]==kit)
	move(w,site)
	w.personal.toggle(w)
	w.take(-1)
	assert(w.unlocked and w.rounds==[0,14] and w.stock.cylinders==[2,5,0,0])
	w.personal.locker.Rifle=[4]
	w.take(-1)
	assert(w.rounds[1]==14 and w.personal.locker.Rifle==[4])
	assert(w.succession.pass_on(w))
	assert(w.personal.packs.is_empty() and w.personal.capture(w)==kit)
	assert(w.stash.Vest==1 and w.stash.Water==3 and w.stash.Medkit==7 and w.stash.Food==12)
	assert(w.personal.locker.Rifle==[4,14] and w.personal.locker.Revolver==[2])
	print("restored outfits, two backpacks, duplicate rifles and succession passed")
	w.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	quit()
