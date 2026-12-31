extends SceneTree
func _initialize():
	call_deferred("test")
func press(w,k):
	var e = InputEventKey.new()
	e.keycode = k
	e.pressed = true
	w._input(e)
func tap(w,r):
	var e = InputEventScreenTouch.new()
	e.pressed = true
	e.index = 1
	e.position = r.get_center()
	w._input(e)
	e.pressed = false
	w._input(e)
func approach(w,point):
	var center = w.caches[point].room
	for i in range(4,17):
		for j in 32:
			var pt = point+Vector2.from_angle(j*TAU/32)*i*.1
			if not w.floor_clear(pt) or w.room_at(pt)!=center: continue
			w.player = pt
			if w.nearest_loot()==point: return true
	print("No approach to ",point," ",w.caches[point].kind," plan ",w.homes.layouts[center])
	return false

func test():
	var w = load("res://main.tscn").instantiate()
	w.run_seed = 76
	w.auto_save = false
	var script = GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://fitting.gd").replace('if DisplayServer.get_name()=="headless": return','pass')
	assert(script.reload()==OK)
	w.fitting = script.new()
	root.add_child(w)
	var b = w.journey.candidates[0].duplicate(true)
	tap(w,w.journey.styling_rect(w,4))
	assert(w.fitting.stage)
	for i in 3:
		tap(w,w.fitting.control(w,i))
		assert(w.fitting.mode==i)
		for j in 60: w._process(.016)
		assert(w.fitting.views[b.face].model.transform.is_finite())
	var e = InputEventScreenTouch.new()
	e.pressed=true
	e.index=1
	e.position=w.hud.size*.5
	w._input(e)
	var drag=InputEventScreenDrag.new()
	drag.index=1
	drag.position=e.position+Vector2(110,0)
	var a = w.fitting.angle
	w._input(drag)
	e.pressed=false
	w._input(e)
	assert(a!=w.fitting.angle)
	press(w,KEY_A)
	press(w,KEY_1)
	assert(w.fitting.mode==0)
	press(w,KEY_X)
	assert(not w.fitting.stage and b==w.journey.candidates[0])
	press(w,KEY_X)
	assert(w.fitting.stage)
	tap(w,w.fitting.control(w,5))
	assert(not w.fitting.stage)
	print("Preview actor, 3 modes, touch drag, keyboard and return passed")
	press(w,KEY_1)
	assert(w.hero!=null)
	var j = w.journal
	assert(j.total(w)==0 and j.points.size()==4)
	for i in [2,0,3,1]:
		press(w,KEY_M)
		assert(w.map_open)
		tap(w,j.tab(w))
		tap(w,j.row(w,i))
		assert(j.shown and j.page==i)
		tap(w,j.go(w))
		assert(not w.map_open and not j.shown and w.city.target==j.sites[i])
		var p=j.points[i]
		assert(approach(w,p))
		w.begin_search(p)
		w.advance_search(w.duration*.7)
		assert(not j.shown and w.searching==p)
		w.advance_search(w.duration)
		assert(j.shown and j.page==i and j.reward==(i==1))
		press(w,KEY_ESCAPE)
		var things=w.caches[p].items.duplicate(true)
		if i==1: assert(things.Food>=3 and things.Medkit>=2 and things.Parts>=6)
		w.opened=null
		w.begin_search(p)
		assert(not j.shown and things==w.caches[p].items)
		w.opened=null
	assert(j.total(w)==4)
	print("0.34 journey checks passed")
	w.free()
	quit()
