extends SceneTree
func _initialize(): call_deferred("test")
func test():
	var w=load("res://main.tscn").instantiate()
	w.slot="user://pack86.save"
	w.auto_save=false
	w.run_seed=76
	root.add_child(w)
	w.set_physics_process(false)
	w.journey.choose(w,0)
	var o=w.outfit
	var found={}
	for c in w.caches.values():
		for k in c.items:
			if k in o.DATA: found[k]=found.get(k,0)+1
	print("Sources ",found)
	assert(found.size()==24)
	assert(w.pockets.size()==64)
	var p=w.caches.keys()[0]
	w.meals=0
	w.kits=0
	w.parts=0
	w.reserve=[0,0]
	w.owned=[]
	w.rounds=[0,0]
	w.stock.counts=w.stock.empty_counts()
	w.opened=p
	w.caches[p].items={"Parts":60}
	w.take(-1)
	print("Mass ",o.usage(w))
	assert(w.parts==28 and w.caches[p].items.Parts==32)
	w.deposit("Parts")
	w.caches[p].items={"Alarm":15}
	w.take(-1)
	assert(w.stock.counts.Alarm==12 and w.caches[p].items.Alarm==3)
	w.deposit("Alarm")
	w.caches[p].items={"Ruck":1,"CombatHelm":1,"Plate":1,"Gloves":1,"Boots":1,"ToolKit":1,"Spare":1}
	w.take(-1)
	for k in ["Ruck","CombatHelm","Plate","Gloves","Boots"]:
		o.wear(w,k)
	assert(w.protection()==6 and o.usage(w)[0]==2)
	assert(o.limit(w.worn)==[20,42])
	w.stock.counts.Alarm=13
	o.wear(w,"Ruck")
	assert("Ruck" in w.worn)
	w.stock.counts.Alarm=0
	for k in o.MELEE:
		w.owned.append(k)
		w.choose_weapon(k)
		w.loadout.ready_pose(w)
		assert(w.selected==k)
	w.driving=true
	w.fleet.hp=10
	w.parts=3
	w.fleet.repair(w)
	assert(w.stock.counts.ToolKit==0 and w.fleet.hp>10 and w.parts==3)
	w.fleet.hp=10
	w.fleet.repair(w)
	assert(w.fleet.hp==10)
	w.ops.car[1]=true
	w.ops.act(w,1)
	assert(not w.ops.car[1] and w.stock.counts.Spare==0)
	w.driving=false
	w.hp=40
	w.stock.counts.Gauze=1
	o.consume(w,"Gauze")
	assert(w.hp==66 and w.stock.counts.Gauze==0)
	w.checkpoint()
	var save=w.read_run()
	assert(w.transfer.valid(save))
	assert(w.personal.valid({"packs":{0:w.personal.capture(w)}},1))
	print("PASS 86 gear, supplies, capacity, vehicle service and save")
	w.free()
	quit()
