extends RefCounted

# Only inactive survivors live here. The active bag stays in the legacy save fields.
var catalog=preload("res://catalog.gd").new()
const TOOLS=["Knife","Bat","Crowbar","Axe","Machete","Hammer","Pipe","Spade"]+preload("res://outfitter86.gd").MELEE
const SLOTS=["Pistol","Rifle","Medkit","Food","Pistol rounds","Rifle rounds","Parts","Power cell","Helmet","Vest","","Knife","Bat","Crowbar","Axe",""]
var packs={}
var locker={}
var weapons_page=false
var feedback=""

func report(w,msg):
	feedback=msg
	w.notice=msg
	w.notice_time=2.
	w.hud.queue_redraw()

func restore(expansion):
	packs=expansion.get("packs",{}).duplicate(true)
	for b in packs.values():
		if b.pockets.size()==28: b.pockets.append_array(catalog.ADDITIONAL_SLOTS)
		if b.pockets.size()==40: b.pockets.append_array(catalog.EXTRA.slice(24))
		for k in catalog.STACK:
			if not b.counts.has(k): b.counts[k]=0
		while b.cylinders.size()<4: b.cylinders.append(0)
	locker=expansion.get("locker",{}).duplicate(true)
	weapons_page=false

func capture(w):
	return {"kits":w.kits,"meals":w.meals,"parts":w.parts,"gear":w.gear,"worn":w.worn,
		"pockets":w.pockets,"owned":w.owned,"selected":w.selected,"preferred":w.preferred,
		"rounds":w.rounds,"reserve":w.reserve,"counts":w.stock.counts,"cylinders":w.stock.cylinders}.duplicate(true)

func kit(g):
	if packs.has(g.id): return packs[g.id]
	var tool=TOOLS[posmod(int(g.bio.job)+g.id,TOOLS.size())]
	return {"kits":0,"meals":0,"parts":0,"gear":{"Helmet":0,"Vest":0},"worn":[],
		"pockets":SLOTS+catalog.EXTRA,"owned":[tool],"selected":tool,"preferred":tool,
		"rounds":[0,0],"reserve":[0,0],"counts":catalog.empty_counts(),"cylinders":[0,0,0,0]}

func summary(w,g):
	var bag=kit(g)
	return "%s   •   อาวุธ %d   ยา %d   อาหาร %d   อะไหล่ %d"%[w.thai(bag.selected),bag.owned.size(),bag.kits,bag.meals,bag.parts]

func exchange(w,g,fallen=false):
	var incoming=kit(g)
	if fallen:
		# The community salvages personal property, including worn gear.
		for key in w.BAG_KEYS+catalog.STACK:
			var amount=w.carried()[key]
			if amount>0: w.stash[key]=w.stash.get(key,0)+amount
		for key in w.owned: store_weapon(w,key)
		packs.erase(g.id)
	else:
		packs[g.id]=capture(w)
	apply_bag(w,incoming)

func apply_bag(w,incoming):
	for key in incoming:
		if key in ["counts","cylinders"]: w.stock.set(key,incoming[key])
		else: w.set(key,incoming[key])
	w.unlocked="Rifle" in w.owned
	w.stock.page=w.stock.page_of(w.pockets,w.selected)
	weapons_page=false
	w.reset_bag()

func toggle(w):
	if w.opened!=null or not w.near_store(): return
	feedback=""
	weapons_page=not weapons_page
	w.reset_bag()
	w.hud.queue_redraw()

func contents():
	var totals={}
	for key in locker: totals[key]=locker[key].size()
	return totals

func store_weapon(w,key):
	var index=catalog.GUNS.find(key)
	var loaded=0
	if index>=0:
		var mags=w.rounds if index<2 else w.stock.cylinders
		loaded=mags[index if index<2 else index-2]
		mags[index if index<2 else index-2]=0
	if not locker.has(key): locker[key]=[]
	locker[key].append(loaded)

func deposit(w,key):
	if key not in w.owned or w.opened!=null or not w.near_store(): return
	if w.loading>0 or w.swing_time>0:
		report(w,"ปิดกระเป๋าแล้วรอให้โจมตีหรือบรรจุกระสุนเสร็จก่อน")
		return
	store_weapon(w,key)
	w.owned.erase(key)
	if key=="Rifle": w.unlocked=false
	if w.preferred==key: w.preferred=w.backup()
	if w.selected==key: w.choose_weapon(w.backup())
	weapons_page=true
	report(w,"ฝากแล้ว • "+w.thai(key))

func withdraw(w,index):
	if w.opened!=null or not w.near_store() or index>=locker.size(): return
	var keys=locker.keys() if index<0 else [locker.keys()[index]]
	var taken=0
	for key in keys:
		if key in w.owned: continue
		if not w.outfit.fits(w,key,1,locker[key][0]):
			w.outfit.message="น้ำหนักหรือช่องไม่พอ"
			continue
		var loaded=locker[key].pop_front()
		if locker[key].is_empty(): locker.erase(key)
		var i=catalog.GUNS.find(key)
		if i>=0:
			var mags=w.rounds if i<2 else w.stock.cylinders
			mags[i if i<2 else i-2]=loaded
		w.owned.append(key)
		if key=="Rifle": w.unlocked=true
		if w.selected=="Fists": w.choose_weapon(key)
		w.stock.page=w.stock.page_of(w.pockets,key)
		taken+=1
	report(w,"รับอาวุธ %d ชิ้น"%taken if taken else ("มีอาวุธชนิดนี้แล้ว" if not keys.is_empty() else "ตู้อาวุธว่าง"))

func quantity(n,limit=1000000):
	return n is int and n>=0 and n<=limit

func valid(expansion,size):
	var stored=expansion.get("locker",{})
	var saved=expansion.get("packs",{})
	if not stored is Dictionary or not saved is Dictionary or saved.size()>size: return false
	for k in stored:
		if k not in TOOLS+catalog.GUNS or not stored[k] is Array or stored[k].is_empty(): return false
		for n in stored[k]:
			if not quantity(n,catalog.CAP[catalog.GUNS.find(k)] if k in catalog.GUNS else 0): return false
	for id in saved:
		if not quantity(id,size-1): return false
		var b=saved[id]
		var fields=["kits","meals","parts","gear","worn","pockets","owned","selected","preferred","rounds","reserve","counts","cylinders"]
		if not b is Dictionary or b.size()!=fields.size() or not b.has_all(fields): return false
		for k in ["kits","meals","parts"]:
			if not quantity(b[k]): return false
		var legacy=b.pockets is Array and b.pockets.size()==28
		for k in ["rounds","reserve","cylinders"]:
			if not b[k] is Array or b[k].size()!=(4 if k=="cylinders" and not legacy else 2): return false
			for i in b[k].size():
				if not quantity(b[k][i],1000000 if k=="reserve" else catalog.CAP[i+(2 if k=="cylinders" else 0)]): return false
		for k in ["gear","counts"]:
			var keys=["Helmet","Vest"] if k=="gear" else catalog.STACK.slice(0,6) if legacy else catalog.STACK.slice(0,14) if b.pockets.size()==40 else catalog.STACK
			if not b[k] is Dictionary or b[k].size()!=keys.size(): return false
			for item in keys:
				if not quantity(b[k].get(item)): return false
		if not b.worn is Array or not b.owned is Array or not b.pockets is Array: return false
		for k in b.worn:
			if b.gear.get(k,b.counts.get(k,0))<1: return false
		if not catalog.Outfit.new().valid_worn(b.worn): return false
		for k in b.owned:
			if k not in TOOLS+catalog.GUNS or b.owned.count(k)!=1: return false
		if b.selected not in ["Fists"]+b.owned or b.preferred not in ["Fists"]+b.owned: return false
		var slots=SLOTS+(catalog.EXTRA.slice(0,12) if legacy else catalog.EXTRA.slice(0,24) if b.pockets.size()==40 else catalog.EXTRA)
		if b.pockets.size()!=slots.size(): return false
		for k in b.pockets:
			if k not in slots: return false
			slots.erase(k)
	return true
