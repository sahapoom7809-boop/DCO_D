extends SceneTree
const SLOT="user://crossings49.save"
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
	clear(w)
	var c=w.crossings
	var n=0
	for p in w.caches:
		if w.caches[p].room in c.rooms: n+=1
	print("island caches ",n)
	assert(n>=8 and c.rooms.size()==8)
	for i in 2:
		var pos=c.ISLES[i]
		var blocked=[]
		for y in range(-319,-185):
			var pt=Vector2(pos.x,y)
			if not w.truck_clear(pt,0.,false,false): blocked.append(y)
		print("road ",i," blocked ",blocked)
		assert(blocked.is_empty())
		move(w,pos)
		w.city.mark(w,w.hud.size*.5+pos*w.frontier.SCALE)
		assert(w.city.target==c.rooms[i*4])
		w.spawn(pos+Vector2.UP*5,1)
		c.tick(w)
		assert(i not in c.claimed)
		clear(w)
		c.tick(w)
		assert(i in c.claimed)
		await redraw(w)
	w.toggle_map()
	await redraw(w)
	w.toggle_map()
	var site=w.SITES[3]
	w.establish(site)
	var gate=w.gate(site)
	move(w,gate+Vector2.DOWN*2)
	w.parts=10
	press(w,KEY_C)
	tap(w,w.ops.rect(w,-1))
	tap(w,c.rect(w,-1))
	assert(c.shown)
	await redraw(w)
	var at=gate+Vector2.DOWN*5
	tap(w,Rect2(c.origin(w)+Vector2(8,11)*31,Vector2(29,29)))
	assert(c.cursor==at)
	tap(w,c.rect(w,0))
	print(c.msg)
	assert(w.parts==9 and not w.clear_at(at) and w.nav.is_point_solid(Vector2i(at)))
	tap(w,c.rect(w,2))
	assert(c.pieces[at][1]==100)
	await redraw(w)
	press(w,KEY_C)
	w.checkpoint()
	var data=w.read_run()
	assert(w.transfer.decode(w.transfer.encode(data))==data)
	w.free()
	await process_frame
	w=start(true)
	c=w.crossings
	assert(c.claimed.size()==2 and c.pieces.has(at) and not w.clear_at(at))
	w.spawn(at+Vector2.DOWN,0,5)
	var e=w.enemies.back()
	for j in 5: assert(c.attack(w,e,1.1))
	assert(w.floor_clear(at) and not w.nav.is_point_solid(Vector2i(at)))
	print("PASS 49 supply, placement, upgrade, save, breach")
	w.free()
	quit()
