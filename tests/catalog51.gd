extends SceneTree

func _initialize():
	var bag=load("res://personal.gd").new()
	var trade=load("res://handover.gd").new()
	var stock=load("res://stock.gd").new()
	assert(stock.EXTRA.size()==48 and stock.EXTRA.slice(12,24)==bag.catalog.ADDITIONAL_SLOTS)
	assert(stock.STACK.size()==34 and trade.catalog.GUNS==stock.GUNS)
	var old=bag.kit({"id":0,"bio":{"job":2}})
	var all_slots=old.pockets.duplicate()
	old.pockets.resize(28)
	old.cylinders=[3,2]
	for key in stock.STACK.slice(6): old.counts.erase(key)
	old.counts.Shells=7
	var legacy={"packs":{0:old}}
	assert(bag.valid(legacy,1))
	bag.restore(legacy)
	var current=bag.packs[0]
	assert(current.pockets==all_slots and current.counts.Shells==7)
	assert(current.cylinders==[3,2,0,0] and current.counts.Cure==0)
	assert(bag.valid({"packs":bag.packs},1))
	for n in [16,28,40]:
		var pockets=all_slots.slice(0,n)
		stock.expand(pockets)
		stock.expand(pockets)
		assert(pockets==all_slots)
	print("PASS stock, transfer, 16/28/40 slots, companion save upgrade")
	quit()
