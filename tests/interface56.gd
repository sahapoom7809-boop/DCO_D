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
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	w.player=w.SITES[2]
	w.establish(w.player)
	for i in 5:
		var g=w.guards[i]
		g.p=w.camp+Vector2(0,1)
		w.give_order(g,"base")
	var h=w.hub
	tap(w,w.team_button())
	assert(w.team_open)
	for size in [Vector2(1280,720),Vector2(1600,720),Vector2(1280,960)]:
		w.hud.size=size
		for i in 6:
			for j in i: assert(not h.tab(w,i).intersects(h.tab(w,j)))
			tap(w,h.tab(w,i))
			assert([w.patrol.panel,w.ops.shown,w.recovery_team.shown,w.supply.shown,w.skills.shown,w.bonds.shown][i])
			if i==1:
				for j in 4:
					tap(w,w.ops.tab(w,j))
					assert(w.ops.section==j)
					for k in w.ops.GROUPS[j]:
						var r=w.ops.rect(w,k)
						assert(r.size.y>52 and Rect2(Vector2.ZERO,size).encloses(r))
				tap(w,w.crossings.rect(w,-1))
				assert(w.crossings.shown)
				tap(w,w.crossings.rect(w,-2))
				assert(w.ops.shown and not w.crossings.shown)
			w._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			assert(not h.active(w) and w.team_open)
		tap(w,h.arrow(w,1))
		assert(h.page==1)
		tap(w,h.row(w,0))
		assert(h.selected==4)
		for j in 3:
			tap(w,h.quick(w,j))
			assert(w.members()[4].order==h.ORDERS[j])
		tap(w,h.option(w,0))
		assert(h.selected==-1)
		tap(w,h.arrow(w,0))
		assert(h.page==0)
	w._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(not w.team_open)
	print("PASS UI 56 menu navigation, Android back, paging and member orders at three aspect ratios")
	w.free()
	quit()
