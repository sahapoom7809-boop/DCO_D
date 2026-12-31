extends SceneTree
const SLOT="user://poses52.save"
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
	root.size=Vector2i(1536,716)
	var w=start(false)
	clear(w)
	var site=w.SITES[2]
	w.repair(site,true)
	move(w,site)
	w.establish(site)
	w.homestead.surveyed.append(site)
	var a=w.activities
	var c=w.construction
	var seen=[]
	for k in 12:
		c.job={"kind":k,"site":site,"at":site+Vector2.UP,"done":0.,"total":120.}
		a.start(w,-1)
		for t in [.1,.27,.4,.95]:
			a.tick(w,t,false,false)
			w.animate_player(t,0.)
			assert(a.actor.tool.transform.is_finite())
		assert(a.actor.tool.transform not in seen)
		seen.append(a.actor.tool.transform)
		a.stop(w)
	c.job={}
	print("PASS 12 tool and gesture combinations")
	var g=w.guards[1]
	g.joined=true
	g.hp=12
	g.p=site+Vector2.UP
	w.harm_survivor(g,20)
	assert(g.id in w.aftermath.wounded and g.hp==0)
	w.defend(200.)
	assert(g.hp==0 and g.down>0 and w.recovery_team.reason(w,g).contains("โคม่า"))
	w.kits=1
	move(w,g.p+Vector2.DOWN)
	press(w,KEY_C)
	tap(w,w.recovery_team.button(w,-1))
	var i=w.members().find(g)
	tap(w,w.recovery_team.button(w,i))
	tap(w,w.recovery_team.button(w,-3))
	assert(w.kits==0 and g.hp==24)
	print("PASS no automatic revival without ward, first aid at bed")
	w.free()
	quit()
