extends SceneTree

func _initialize():
	call_deferred("test")

func check_gate(w):
	var total=0
	var failed=0
	for point in w.openings.entries:
		var gate=w.openings.entries[point]
		if gate.window or not gate.open or w.city.upstairs(point): continue
		var ok=true
		for i in range(-6,7):
			if not w.floor_clear(point+Vector2(0,.25*i)): ok=false
		for dx in [-1.,1.]:
			if not w.floor_clear(point+Vector2(dx,1.18)) or not w.floor_clear(point+Vector2(dx,-1.18)): ok=false
		if not ok: continue
		var door=point
		for dt in [.016,.033,.05]:
			for dir in [Vector2.DOWN,Vector2.UP]:
				for n in [1,2,3]:
					var queue=w.guards.slice(0,n)
					for j in 3:
						var g=w.guards[j]
						g.p=door+dir*(j*.72-.24) if j<n else g.home
						g.body.position=w.pos(g.p)
						g.sidestep=0.
						g.request_way=Vector2.ZERO
					w.player=door-dir*1.34
					for t in 120:
						w.travel(dir,dt)
						for g in queue:
							if not w.make_way(g,dt): w.pause_yield(g,dt)
							assert(w.floor_clear(g.p) and g.p.distance_to(w.player)>=.619)
							for h in queue:
								if h.body!=g.body: assert(h.p.distance_to(g.p)>=.619)
						if (w.player-door).dot(dir)>1.25: break
					total+=1
					if (w.player-door).dot(dir)<=1.25: failed+=1; print("FAILED ",dt," Door ",door," axis ",dir," queue ",n," progress ",(w.player-door).dot(dir))
					
	print("tested ",total," failed ",failed)
	assert(total>0 and failed==0)
	w.walking=Vector2.ZERO

func test():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.run_seed=76
	root.add_child(w)
	w.journey.choose(w,0)
	w.set_physics_process(false)
	for e in w.enemies: e.body.queue_free()
	w.enemies.clear()
	check_gate(w)
	for g in w.guards: g.p=g.home
	var p=w.guards[4]
	for k in 10:
		p.active=true
		p.life.job=k
		p.life.focus=p.p+Vector2.UP
		w.prepare_pose(p)
		for i in 123:
			p.life.time=.035*i
			w.animate_duty(p)
			for j in 2:
				var wrist=p.body.get_meta("limbs")[j*3+2].position
				var reach=w.shoulder_at(p.body,j).distance_to(wrist)
				assert(wrist.is_finite() and reach<.778)
				var foot=p.body.get_child(j).get_child(1).get_child(1)
				assert(foot.global_transform.is_finite())
				assert(foot.global_position.y>.082 and foot.global_position.y<.223)
		w.end_shift(p)
		assert(p.tool.get_child_count()==0 and p.prop_root.get_child_count()==0 and not p.tool.visible)
	print("10 activities, 123 frames each, wrists, boots, cleanup passed")
	for f in w.townsfolk.groups:
		w.player=f.base+Vector2(0,12)
		f.state="truce"
		var driver=f.members[1]
		driver.stage=3
		driver.loot=w.journal.points[f.id]
		w.townsfolk.courier(w,f,driver,.04)
		assert(driver.loot not in w.journal.points)
		driver.stage=0
		driver.timer=60.
		var actions={}
		for i in 640:
			w.townsfolk.tick(w,.057)
			for g in f.members:
				if g.get("in_hand")!=null: actions[g.task]=1
		assert("ตรวจรายการเสบียง" in actions and "ส่องดูแนวรั้ว" in actions and "รายงานเวร" in actions)
		print("Camp ",f.id," ",actions.keys())
		driver.stage=4
		driver.cargo=1
		w.townsfolk.tick(w,.035)
		assert(driver.in_hand!=null and driver.in_hand.visible)
		var held=driver.in_hand
		w.spawn(driver.p+Vector2.DOWN*1.1)
		w.townsfolk.tick(w,.035)
		assert(not held.visible and driver.body.get_node("Gun").visible)
		w.enemies.clear()
	assert(w.journal.total(w)==0)
	print("0.35 shift and passage checks passed")
	w.free()
	quit()
