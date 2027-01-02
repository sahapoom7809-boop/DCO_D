extends "res://catalog.gd"

const names = {
	"DriverBook":"คู่มือขับรถ","StealthBook":"คู่มือลอบเร้น",
	"SMG":"ปืนกลมือ","DMR":"ไรเฟิลแม่นปืน","Cure":"ยาแก้เชื้อ",
	"AimBook":"คู่มือยิงปืน","SearchBook":"คู่มือค้นของ","RunBook":"คู่มือความอึด","FightBook":"คู่มือต่อสู้","WorkBook":"คู่มืออาชีพ",
	"PANTRY":"ตู้ใต้เตา","NIGHTSTAND":"โต๊ะข้างเตียง","VANITY":"ตู้ใต้อ่างล้างหน้า","ENDTABLE":"โต๊ะข้างโซฟา",
	"Revolver":"ปืนลูกโม่","Shotgun":"ปืนลูกซอง","Shells":"กระสุนลูกซอง","Bandage":"ผ้าพันแผล","Water":"น้ำดื่ม",
	"Coffee":"กาแฟกระป๋อง","Snack":"ธัญพืชอัดแท่ง","Alarm":"นาฬิกาปลุก"}
const NOTES = {
	"DriverBook":"พกไว้ฝึกขับรถเร็วขึ้น 25%","StealthBook":"พกไว้ฝึกลอบเร้นเร็วขึ้น 25%",
	"SMG":"ยิงเร็ว • ใช้กระสุนปืนพก","DMR":"ระยะ 21 ม. • กระสุนไรเฟิล","Cure":"ใช้ล้างเชื้อและหยุดไข้ ไม่รักษาบาดแผล",
	"Machete":"ฟันกวาดได้สองตัว","Hammer":"ระยะสั้น • ทำให้ชะงัก","Pipe":"ผลักศัตรูถอย • ตีได้สองตัว","Spade":"กวาดได้สามตัว • ใช้แรงมาก",
	"Revolver":"โม่ 6 นัด • ใช้กระสุนปืนพก","Shotgun":"กระสุนกระจาย • ระยะ 7 ม.","Shells":"ใช้กับปืนลูกซอง",
	"Bandage":"ฟื้นชีวิต 18 หน่วย","Water":"ฟื้นกำลัง 25 หน่วย","Coffee":"ฟื้นกำลัง 60 หน่วย","Snack":"อาหาร +25  กำลัง +10","Alarm":"ตั้งล่อซอมบี้ที่นี่ใน 4 วินาที"}
var counts = {"Shells":0,"Bandage":0,"Water":0,"Coffee":0,"Snack":0,"Alarm":0}
var cylinders = [0,0,0,0]

func _init():
	for k in STACK: counts[k]=0

func page_of(bag,k):
	return maxi(0,int((bag.find(k)-4)/12))
var timers = []
var page = 0

func expand(bag):
	if bag.size()==16: bag.append_array(EXTRA)
	elif bag.size()==28: bag.append_array(ADDITIONAL_SLOTS)
	if bag.size()==40: bag.append_array(EXTRA.slice(24))
	for k in STACK:
		if not counts.has(k): counts[k]=0
	while cylinders.size()<4: cylinders.append(0)

func slot(i):
	return i+12*page if i>=4 and i<16 else i

func fill(w,site,p,kind):
	var items = w.caches[p].items
	var pick = posmod(int(site.x*31+site.y*17)+w.run_seed,5)
	match kind:
		"NIGHTSTAND":
			items["Alarm" if pick<3 else "Bandage"] = 1
		"FRIDGE":
			items["Water" if pick%2 else "Coffee"] = 1
		"VANITY":
			items.clear()
			items.Medkit = 1
			items.Bandage = 2
		"ENDTABLE":
			items.clear()
			items[["Snack","Coffee","Alarm","Water","Bandage"][pick]] = 1
		"PANTRY":
			items.clear()
			items.Snack = 1
			items["Food" if pick%2 else "Knife"] = 1
		"MEDICINE": items.Bandage = 2
		"TOOLBOX": items[["Pipe","Hammer","Spade","Machete","Pipe"][pick]] = 1
		"AMMO":
			if p.x<site.x:
				items.Shells = 6
				items["Shotgun" if site.y>0 else "Revolver"] = 1
			else: items["Shells"] = 4
		"DRAWERS":
			if not w.residential(site): items["Alarm" if pick%2 else "Bandage"] = 1

func use(w,k):
	if counts.get(k,0)<=0: return
	if k in ALL_MANUALS:
		w.notice="พกคู่มือไว้ • ฝึกเร็วขึ้น 25% เมื่อทำกิจกรรมที่ตรงกัน"
		w.notice_time=3.
		return
	if k=="Cure":
		var bio=w.people[0]
		if bio.get("exposure",0)<=0 and not w.recovery_team.infected(bio): return
		if bio.job==2: w.skills.work(w,0,1)
		bio.fever=0.
		bio.exposure=0
		counts[k]-=1
		w.notice="กำจัดเชื้อแล้ว"
		w.notice_time=3.
		return
	var max_life = w.recovery_team.cap(w)
	var max_power = w.skills.max_energy(w)
	match k:
		"Bandage":
			if w.hp>=max_life: return
			w.hp = mini(w.hp+18,max_life)
			if w.people[0].job==2: w.skills.work(w,0,1)
		"Water","Coffee":
			if w.energy>=max_power: return
			w.energy = minf(w.energy+(25 if k=="Water" else 60),max_power)
		"Snack":
			if w.food>=100 and w.energy>=max_power: return
			w.food = minf(w.food+25,100.)
			w.energy = minf(w.energy+10,max_power)
		"Alarm":
			if w.driving: return
			timers.append([w.player,4.,0.])
			w.pack = false
			w.opened = null
			w.notice = "ตั้งปลุกแล้ว • ถอยออกจากจุดนี้"
			w.notice_time = 3.
		_: return
	counts[k] -= 1

func tick(w,dt):
	for alarm in timers.duplicate():
		alarm[1] -= dt
		if alarm[1]<-5.: timers.erase(alarm)
		elif alarm[1]<=alarm[2]:
			w.senses.noise(w,alarm[0],17.)
			w.mixer.play(w,"alarm",alarm[0],-8.,19.)
			alarm[2] -= .8

func indicators(w):
	for alarm in timers:
		if w.camera.is_position_behind(w.pos(alarm[0],.4)): continue
		var point = w.camera.unproject_position(w.pos(alarm[0],.4))
		w.hud.draw_arc(point,14+fposmod(alarm[1],.8)*18,0,TAU,32,Color("ffbd72"),2,true)
		w.label_at(point+Vector2(-25,-32),"ปลุก %d"%ceili(alarm[1]) if alarm[1]>0 else "กำลังดัง",17,Color("ffda91"))

func icon(h,k,edge,gold):
	if k in ALL_MANUALS:
		h.draw_rect(Rect2(-18,-20,36,40),Color(["57788d","568c78","927b48","9a5654","645b90","4289a4","57616a"][(ALL_MANUALS).find(k)]))
		h.draw_rect(Rect2(-18,-20,5,40),gold)
		for j in 3: h.draw_rect(Rect2(-8,j*7-11,20,3),edge)
		return
	if k=="Cure":
		h.draw_rect(Rect2(-9,-23,18,8),edge)
		h.draw_rect(Rect2(-13,-15,26,35),Color("39af99"))
		for axis in [Vector2.UP,Vector2.LEFT]: h.draw_line(axis*9,-axis*9,Color.WHITE,5)
		return
	match k:
		"Bandage":
			h.draw_line(Vector2(-15,14),Vector2(15,-14),Color("e4ca9e"),19,true)
			h.draw_circle(Vector2.ZERO,8,Color("ac4e37"))
			for v in [Vector2.UP,Vector2.LEFT]: h.draw_line(v*5,-v*5,Color.WHITE,3)
		"Coffee","Water","Snack":
			var c = {"Coffee":"995334","Water":"529abc","Snack":"d99c41"}[k]
			h.draw_rect(Rect2(-12,-19,24,38),Color(c))
			for y in [-20,17]: h.draw_rect(Rect2(-13,y,26,4),edge)
			h.draw_rect(Rect2(-12,-8,24,16),Color("f4e6be"))
			h.draw_circle(Vector2.ZERO,6,Color(c))
			if k=="Water": h.draw_rect(Rect2(-7,-26,14,7),Color("549acf"))
			if k=="Snack": h.draw_line(Vector2(-8,11),Vector2(8,-11),Color("81572e"),4)
		"Alarm":
			for x in [-14,14]: h.draw_circle(Vector2(x,-16),8,Color("cb563b"))
			h.draw_circle(Vector2.ZERO,19,edge)
			h.draw_circle(Vector2.ZERO,15,Color("253938"))
			h.draw_line(Vector2(0,-10),Vector2.ZERO,gold,3)
			h.draw_line(Vector2.ZERO,Vector2(8,5),gold,3)
		"Shells":
			for x in [-12,0,12]:
				h.draw_rect(Rect2(x-5,-17,10,29),Color("a9362c"))
				h.draw_rect(Rect2(x-5,12,10,6),gold)
		"Revolver":
			h.draw_line(Vector2(-8,0),Vector2(-18,20),Color("9b683d"),12)
			h.draw_rect(Rect2(-16,-11,43,8),edge)
			h.draw_circle(Vector2(-5,-5),10,Color("808b8c"))
			h.draw_circle(Vector2(-5,-5),4,gold)
		"SMG","DMR":
			h.draw_line(Vector2(-24,12),Vector2(25,-12),edge,6,true)
			h.draw_line(Vector2(-16,10),Vector2(8,-3),Color("718492"),12,true)
			if k=="SMG": h.draw_line(Vector2(0,3),Vector2(8,21),gold,7)
			else: h.draw_line(Vector2(-13,-5),Vector2(7,-15),gold,6)
		"Shotgun":
			h.draw_line(Vector2(-27,14),Vector2(26,-16),edge,6,true)
			h.draw_line(Vector2(-25,14),Vector2(-11,6),Color("975637"),12,true)
			h.draw_line(Vector2(0,4),Vector2(15,-5),gold,7,true)
		_:
			h.draw_line(Vector2(-19,21),Vector2(14,-15),Color("bb854c") if k!="Pipe" else edge,6,true)
			match k:
				"Hammer": h.draw_line(Vector2(2,-23),Vector2(23,-5),edge,12,true)
				"Spade": h.draw_colored_polygon(PackedVector2Array([Vector2(0,-15),Vector2(13,-25),Vector2(24,-23),Vector2(25,-11),Vector2(15,-1)]),edge)
				"Machete": h.draw_line(Vector2(-7,7),Vector2(20,-22),edge,11,true)
				"Pipe": h.draw_arc(Vector2(14,-15),6,0,TAU,14,gold,3)

# Independent streams make a searched house stay searched across a reload.
# Roll each cabinet once, then keep a few scarce tools somewhere on the island.
func ration(w):
	var sources = {}
	var found = {}
	var rng = RandomNumberGenerator.new()
	for pt in w.caches:
		var c = w.caches[pt]
		if c.kind=="POWER BANK": continue
		rng.seed = w.run_seed*8191+int(pt.x*13)*1709+int(pt.y*13)
		var original = c.items
		for item in original:
			if not sources.has(item): sources[item] = []
			sources[item].append(pt)
		c.items = {}
		var home = w.homes.layouts.has(c.room) or (c.room not in w.city.landmarks and c.room in w.city.levels and w.city.levels[c.room].kind in [0,1,2,7])
		if rng.randf()<(.32 if home else .17): continue
		var keys = original.keys()
		while not keys.is_empty():
			var item = keys.pop_at(rng.randi_range(0,keys.size()-1))
			if item in GUNS and rng.randf()>(.63 if c.kind=="GUN LOCKER" else .15): continue
			if item in w.CLOSE and rng.randf()>(.64 if c.kind=="TOOLBOX" else .34): continue
			if item in ["Vest","Helmet","Medkit"] and rng.randf()>.65: continue
			var amount = original[item]
			if item in ["Shells","Rifle rounds","Pistol rounds"]: amount = rng.randi_range(2,maxi(2,amount/2))
			elif amount>1: amount = rng.randi_range(1,amount)
			c.items[item] = amount
			found[item] = true
			if c.items.size()>=2 or rng.randf()<.51: break
		if c.kind in ["FRIDGE","PANTRY"] and original.has("Food"): c.items.Food = maxi(1,c.items.get("Food",0))
		if original.has("Parts") and rng.randf()<.6: c.items.Parts = maxi(2,c.items.get("Parts",0))
	# Reserve at least one possible source for each weapon and consumable,
	# without concentrating a full loadout in one shop.
	for item in sources:
		if found.has(item): continue
		var options = sources[item].filter(func(pt):return w.caches[pt].items.is_empty())
		if options.is_empty(): options = sources[item]
		w.caches[options[rng.randi_range(0,options.size()-1)]].items[item] = 1

func distribute(w):
	var rng=RandomNumberGenerator.new()
	rng.seed=w.run_seed+4601
	var houses={}
	var index=0
	for pt in w.caches:
		var c=w.caches[pt]
		if c.kind=="POWER BANK": continue
		var building_type=w.city.levels[c.room].kind if c.room in w.city.levels else -1
		if building_type==3 and c.kind=="GUN LOCKER":
			var upper=w.city.levels[c.room].storey>0
			var gun=("DMR" if upper else "Pistol") if pt.y<c.room.y-2 else ("Rifle" if upper else "Shotgun")
			var ammo="Pistol rounds" if gun=="Pistol" else "Shells" if gun=="Shotgun" else "Rifle rounds"
			c.items[gun]=1
			c.items[ammo]=maxi(c.items.get(ammo,0),10 if gun=="Shotgun" else 18)
		var home=w.homes.layouts.has(c.room) or (c.room not in w.city.landmarks and building_type in [0,1,2,7])
		if home and not houses.has(c.room) and c.kind=="NIGHTSTAND":
			houses[c.room]=true
			if rng.randf()<.12:
				var weapon=["Pistol","Revolver"][rng.randi_range(0,1)]
				c.items[weapon]=1
				c.items["Shells" if weapon=="Shotgun" else "Rifle rounds" if weapon=="DMR" else "Pistol rounds"]=6
		if (building_type==5 and c.kind in ["ตู้เวชภัณฑ์","MEDICINE"]) or (c.kind in ["VANITY","MEDICINE","ตู้เวชภัณฑ์"] and rng.randf()<.28):
			c.items.Cure=1
		if c.kind in ["DRAWERS","ENDTABLE","NIGHTSTAND","ชั้นหนังสือ"] and rng.randf()<(.65 if building_type==9 else .18):
			c.items[(ALL_MANUALS)[index%7]]=1
			index+=1
	# Reserve a source for both new gun types, even on unlucky rolls.
	for key in ["DMR","SMG"]:
		if w.caches.values().any(func(c):return c.items.has(key)): continue
		for c in w.caches.values():
			if c.kind=="GUN LOCKER" and not c.items.has("DMR") and not c.items.has("SMG"):
				c.items[key]=1
				break

# Floor objects share inventory, daily refill and save semantics with furniture.
func loose_supplies(w):
	var serial=0
	for site in w.city.buildings.keys()+w.roofs.keys():
		var building=w.city.buildings.get(site,{"kind":0,"x":3,"z":3})
		if building.kind==12 or site in w.city.landmarks: continue
		var police=building.kind==3
		var item="SMG" if police else "Medkit" if building.kind==5 else ["Food","Parts","Pistol rounds","Water"][serial%4]
		serial+=1
		var offsets=[Vector2(3,2),Vector2(4,2),Vector2(2,3)] if police else []
		for j in range(1,building.z):
			for x in [-1,1,-2,2]: offsets.append(Vector2(x,building.z-j))
		for delta in offsets:
			var at=site+delta
			if at in w.caches or not w.clear_at(at) or w.room_at(at)!=site or w.city.stairs(at)!=null: continue
			if not w.clear_line(at,site+Vector2(0,building.z-1)): continue
			var obj=Node3D.new()
			w.add_child(obj)
			obj.position=w.pos(at,.17)
			var items={}
			items[item]=8 if item=="Pistol rounds" else 1
			if police:
				var weapon=Node3D.new()
				obj.add_child(weapon)
				w.armory.gun(w,weapon,item)
				weapon.rotation.z=PI*.5
				items["Pistol rounds"]=16
			else:
				var color={"Food":"c88a35","Parts":"6d797d","Pistol rounds":"527154","Water":"5498b6","Medkit":"b54335"}[item]
				w.block(obj,Vector3.ZERO,Vector3(.35,.158,.235),color)
				w.block(obj,Vector3(0,.082,0),Vector3(.071,.016,.239),"f2dfac")
				if item=="Medkit": w.block(obj,Vector3(0,.083,0),Vector3(.217,.018,.065),"f2dfac")
			if not w.cache_rooms.has(site): w.cache_rooms[site]=[]
			w.cache_rooms[site].append(at)
			w.caches[at]={"kind":item,"room":site,"face":obj,"height":.27,"seen":false,"items":items,"loose":true}
			break
