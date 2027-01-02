extends SceneTree
func _initialize(): call_deferred("check")

func check():
	var w=load("res://main.tscn").instantiate()
	w.auto_save=false
	w.slot="user://forecast58.save"
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	w.player=w.SITES[2]
	w.establish(w.player)
	var p=w.patrol
	w.clock=235.
	assert(p.arrival(w,60.)=="วันที่ 2 เวลา 00:30")
	for i in [1,0]:
		var g=w.guards[i]
		g.p=w.camp+Vector2(i,1)
		w.give_order(g,"base")
	for car in [true,false]:
		for z in range(-1,4):
			for k in 3:
				var f=p.forecast(w,[1,0],car,z,k)
				assert(f[0]>=0 and f[0]<=2*p.bag_limit(car) and f[1]<=p.time_limit(car))
	var expected=p.forecast(w,[1,0],false,0,1)
	p.launch(w,[1,0],1,false,0,false)
	var leader=w.guards[1]
	p.viewing=1
	p.tick(w,leader,(360.-p.duration(w,0,false)-.01)/w.GAME_MINUTES_PER_SECOND)
	var members=p.crew(w,1)
	assert(members.size()==2)
	assert(members[0].life.trip.load+members[1].life.trip.load==expected[0])
	var items=p.cargo(w,members,1)
	var before=w.stash.duplicate()
	p.tick(w,leader,200.)
	assert(p.viewing==-1 and p.crew(w,1).is_empty())
	for key in items: assert(w.stash[key]==before.get(key,0)+items[key])
	assert(leader.title in w.bonds.data.log[0])
	print("PASS forecast, overnight arrival, team leader and stock receipt")
	w.free()
	quit()
