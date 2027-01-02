extends RefCounted

# Portable checkpoints for separate Android test builds. Read the clipboard
# only on a deliberate tap. Never instantiate objects from an imported save.
const LIMIT = 524288
var pending = []
var note = ""

func encode(state):
	var raw = var_to_bytes(state)
	if raw.size()>LIMIT: return ""
	var body = str(raw.size())+"."+Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return "LF22."+body+"."+body.sha256_text()

func decode(code):
	if code.length()>LIMIT*2 or not code.begins_with("LF22."): return []
	var bits = code.split(".")
	if bits.size()!=4 or not bits[1].is_valid_int(): return []
	var size = bits[1].to_int()
	if size<128 or size>LIMIT or (bits[1]+"."+bits[2]).sha256_text()!=bits[3]: return []
	var raw = Marshalls.base64_to_raw(bits[2]).decompress(size,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=size: return []
	var state = bytes_to_var(raw)
	return state if valid(state) else []

func list(a,n):
	return a is Array and a.size()==n

func point(p):
	return p is Vector2 and p.is_finite() and p.abs().x<370 and p.abs().y<370

func valid(s):
	if not list(s,26) or s[0]!=13 or not s[25] is int or s[25]<=0: return false
	if not point(s[1]) or not s[7] is Vector3 or not point(s[20]): return false
	if not (s[2] is int or s[2] is float) or s[2]<=0 or s[2]>200: return false
	if not (s[9] is float or s[9] is int) or not is_finite(s[9]): return false
	if not s[12] is Array or not s[13] is Array or not s[19] is Dictionary: return false
	if not s[14] is Array or s[14].size()>128: return false
	for e in s[14]:
		if not list(e,2) or not point(e[0]): return false
	var t = s[17]
	if not list(t,10) or not list(t[0],2) or not list(t[1],2) or not point(t[2]): return false
	if not list(t[9],3) or not t[9][0] in range(8) or not t[9][2] is Array or t[9][2].size()>80: return false
	for car in t[9][2]:
		if not list(car,4) or car[0] not in range(8) or not point(car[1]): return false
	if not s[18] is Array or s[18].size() not in range(7,13): return false
	var trips=0
	var teams={}
	var index=-1
	for g in s[18]:
		index+=1
		if not list(g,17) or not point(g[0]) or not point(g[7]) or not g[6] is Dictionary: return false
		if not g[4] is int or g[4]<0 or g[4]>12: return false
		if not g[6].has_all(["energy","food","mood","job","branches","mastery","run","sense","fight","work","shots"]): return false
		if not g[6].get("watch55",0) is int or g[6].get("watch55",0) not in range(5): return false
		if g[6].has("trip")!=(g[9]=="trip"): return false
		for flag in ["ration","bandage"]:
			if not g[6].get(flag,false) is bool: return false
		if g[6].has("trip"):
			var trip=g[6].trip
			if not trip is Dictionary or not trip.has_all(["time","kind","car"]) or not trip.car is bool or not trip.kind is int or trip.kind not in range(3): return false
			if not trip.time is float or not (0.<=trip.time and trip.time<=360.) or not g[8] or not g[15] or g[1]<=0: return false
			if not trip.get("load") is int or trip.load<0 or trip.load>(10 if trip.car else 5): return false
			if not trip.get("progress") is float or not (0.<=trip.progress and trip.progress<=360.): return false
			if trip.has("fuel_cost") and (not trip.car or trip.get("lead",-1)!=index or not trip.fuel_cost is int or trip.fuel_cost not in range(1,101)): return false
			if trip.has("return_pct") and (not trip.return_pct is int or trip.return_pct not in [25,50,75,100] or trip.get("lead",-1)!=index): return false
			if trip.has("pickups"):
				if not trip.pickups is Array or trip.pickups.size()!=trip.load: return false
				for kind in trip.pickups:
					if not kind is int or kind not in range(3): return false
			if trip.has("site") and not trip.get("leg") is float: return false
			if not preload("res://site_search72.gd").new().valid(trip): return false
			if trip.has("lead"):
				if not trip.lead is int or trip.lead not in range(s[18].size()): return false
				if not trip.get("zone") is int or trip.zone not in range(-1,4) or not point(trip.get("start")) or not trip.get("risk") is bool: return false
				for field in ["leg","back","out","sos"]:
					if not trip.get(field) is float or not is_finite(trip[field]) or trip[field] < (-1. if field=="back" else 0.) or trip[field]>180.: return false
				if trip.out>trip.leg or trip.back>trip.leg or trip.sos>45.: return false
				if not teams.has(trip.lead): teams[trip.lead]=[]
				teams[trip.lead].append(index)
			if trip.car and trip.get("lead",index)==index: trips+=1
			if trips>1: return false
		if not list(g[6].branches,5) or not list(g[6].mastery,5): return false
	for leader in teams:
		if leader not in teams[leader] or teams[leader].size()>4: return false
		var first=s[18][leader][6].trip
		for idx in teams[leader]:
			var member=s[18][idx][6].trip
			if member.get("site")!=first.get("site"): return false
			if member.car!=first.car or member.kind!=first.kind or member.zone!=first.zone: return false
	if not s[22] is Dictionary or s[22].size() not in [6,8,12]: return false
	if s[20]!=Vector2(0,10) and not s[22].has(s[20]): return false
	var i = 0
	for p in s[22]:
		var f = s[22][p]
		if not point(p) or not list(f,2) or not f[1] is Dictionary or f[1].size()>6: return false
		for k in f[1]:
			if k not in range(6) or f[1][k] not in [1,2,3,4]: return false
		i += 1
	var tagged={}
	var bag = s[24]
	if not (list(bag,23) or list(bag,24)) or not bag[0] is Dictionary or not bag[1] is Array or not (list(bag[2],28) or list(bag[2],40) or list(bag[2],64)) or not bag[3] is Dictionary: return false
	if not list(bag[4],5) or not bag[5] is Array or bag[9] not in range(3) or not list(bag[10],5) or not list(bag[11],5): return false
	if not bag[12] is Dictionary or not list(bag[13],2 if bag[2].size()==28 else 4) or not bag[14] is Array or not bag[15] is Array or not bag[16] is Array: return false
	if not preload("res://outfitter86.gd").new().valid_worn(bag[1]): return false
	for id in bag[15]:
		if id not in range(s[18].size()): return false
	if bag.size()==24 and not city_data(bag[23],t[9][2]): return false
	if trips==1 and t[3] and (bag.size()!=24 or not bag[23].has("ops")): return false
	if bag.size()==24 and bag[23].has("ops"):
		var loads=bag[23].ops
		var slot=loads[0].get("reserved77",-1)
		if not slot is int or slot not in range(-1,t[9][2].size()): return false
		if (trips==1 and t[3] and slot<0) or (trips==0 and slot>=0): return false
		var kinds=[t[9][0]]+t[9][2].map(func(v):return v[0])
		var tanks=[loads[1]]+loads[2]
		for j in kinds.size():
			var info=tanks[j]
			if info[3]+info[4]+info[5]>preload("res://fleet.gd").CARGO[kinds[j]]: return false
	if bag.size()==24:
		if not preload("res://personal.gd").new().valid(bag[23],s[18].size()): return false
		var more=bag[23]
		var packs=more.get("groups66",[])
		if not packs is Array or packs.size()>3: return false
		for pack in packs:
			if not list(pack,7) or not point(pack[0]) or not point(pack[3]): return false
			if not pack[1] is int or pack[1] not in range(4) or not pack[2] is int or pack[2] not in range(1,19): return false
			if not pack[4] is float or not is_finite(pack[4]) or pack[4]<0 or pack[4]>55: return false
			if not pack[5] is Array or not pack[6] is Array or pack[5].size()+pack[6].size()!=pack[2]: return false
			for stats in pack[6]:
				if not stats is Array: return false
				if stats.is_empty(): continue
				if stats.size()!=3 or stats[0] not in range(3) or stats[1] not in range(8): return false
				if not (stats[2] is int or stats[2] is float) or not (stats[2]>0 and stats[2]<=30): return false
			for id in pack[5]:
				if not id is int or id not in range(s[14].size()) or tagged.has(id): return false
				tagged[id]=true
		if more.get("orders53",1) not in [0,1,2]: return false
		if not more.get("climbs53",{}) is Dictionary or not more.get("yards53",{}) is Dictionary: return false
		for idx in more.get("climbs53",{}):
			var lane=more.climbs53[idx]
			if not idx is int or idx not in range(s[14].size()) or not list(lane,2) or not point(lane[0]) or not point(lane[1]) or lane[0].distance_to(lane[1])>4.1: return false
		for site in more.get("yards53",{}):
			var ids=more.yards53[site]
			if not s[22].has(site) or not ids is Array or ids.size()>8: return false
			for k in ids:
				if not k is int or k not in range(8) or (k!=6 and ids.count(k)>1): return false
				if k==6 and not s[22][site][1].has(2): return false
				if k==7 and not s[22][site][1].has(0): return false
		var plans=bag[23].get("layouts",{})
		if not plans is Dictionary or plans.size()>12: return false
		for site in plans:
			if site not in s[22] or not preload("res://rooms.gd").new().valid(plans[site]): return false
		var profiles=bag[23].get("avatars",{})
		if not profiles is Dictionary or profiles.size()>s[18].size(): return false
		for id in profiles:
			if not id is int or id not in range(s[18].size()) or not profile_ok(profiles[id]): return false
		if not profile_ok(bag[19]): return false
	if bag.size()==24 and bag[23].has("tenure"):
		var tenure=bag[23].tenure
		if not list(tenure,4) or not tenure[0] is int or tenure[0]<0 or tenure[0]>100000000: return false
		if not tenure[1] is Dictionary or not tenure[2] is Array or tenure[2].size()>12: return false
		if tenure[3]!=null and not s[22].has(tenure[3]): return false
		for site in tenure[1]:
			if not s[22].has(site) or not tenure[1][site] is int or tenure[1][site] not in range(32): return false
		for site in tenure[2]:
			if not s[22].has(site) or tenure[2].count(site)!=1: return false
	if bag.size()==24 and bag[23].has("variants"):
		if not list(bag[23].variants,s[14].size()): return false
		for k in bag[23].variants:
			if not k is int or k not in range(8): return false
	if bag.size()==24 and bag[23].has("strains"):
		if not list(bag[23].strains,s[14].size()): return false
		for k in bag[23].strains:
			if not k is int or k not in [0,1,2]: return false
	if bag.size()==24 and bag[23].has("works"):
		var works = bag[23].works
		if not (list(works,2) or list(works,4)) or not works[0] is Dictionary or not works[1] is Dictionary: return false
		for site in works[0]:
			if not s[22].has(site) or not s[22][site][0]: return false
			if not works[0][site] is bool and works[0][site] not in [1,2,3,4]: return false
		var job = works[1]
		if not job.get("maintenance84",false) is bool: return false
		if job.get("maintenance84",false) and job.get("kind")!=10: return false
		var credit = job.get("paid_from_store",{})
		if not credit is Dictionary or credit.size()>2: return false
		for kind in credit:
			if works.size()!=4 or not works[2] is Array or kind not in works[2] or not credit[kind] is int or credit[kind] not in range(1,5): return false
		if not job.is_empty():
			if not job.has_all(["kind","site","at","total","done"]) or job.kind not in range(12) or not point(job.at): return false
			if not job.total is float or not job.done is float or not (job.done>=0 and job.done<=job.total and (job.total in [6.,8.,10.,12.,120.,180.,240.,300.] or job.kind==9 and job.total in [360.,420.,480.])): return false
			if job.kind==8:
				if job.site!=Vector2(0,10) or s[5]: return false
			elif not s[22].has(job.site): return false
			elif job.kind!=7 and job.site!=s[20]: return false
			elif job.kind<6 and s[22][job.site][1].get(job.kind,0)>=3: return false
		if works.size()==4:
			if not works[2] is Array or works[2].size()>2 or works[3] not in range(-1,s[18].size()): return false
			if not works[2].is_empty():
				if job.is_empty() or job.kind>6 or not s[22].has(job.site): return false
				var booked = []
				var levels = s[22][job.site][1]
				var slots = levels.size()
				for k in [job.kind]+works[2]:
					if not k is int or k not in range(7) or k in booked: return false
					booked.append(k)
					if k==6:
						if int(works[0].get(job.site,0))>=(4 if s[22].keys().find(job.site)==3 else 3): return false
					elif levels.get(k,0)>=3: return false
					elif not levels.has(k): slots += 1
				if slots>6: return false
	if bag.size()==24 and not preload("res://relief.gd").new().valid(bag[23].get("relief",[]),bag[23].groups,s[22]): return false
	if bag.size()==24 and not bag[23].get("store_output",false) is bool: return false
	if bag.size()==24:
		var reserve=bag[23].get("reserve84",-1)
		if not reserve is int or reserve not in preload("res://maintenance84.gd").LIMITS: return false
	if bag.size()==24 and not bag[23].get("auto_ammo",false) is bool: return false
	for name in ["Parts","Food","Medkit","Pistol rounds","Rifle rounds","Cure","Bandage"]:
		if not bag[3].get(name,0) is int or bag[3].get(name,0)<0: return false
	if bag.size()==24 and bag[23].has("defenses"):
		var d = bag[23].defenses
		if not (list(d,6) or list(d,9)) or not d[0] is int or not d[1] is int or not d[2] is float or not d[5] is float: return false
		if not d[3] is Array or not d[4] is Array or d[3].size()>12 or d[4].size()>16: return false
		if d.size()==9:
			if not d[6] is Dictionary or d[7] not in [-1,0,1] or not d[8] is int or d[8]<0: return false
			for site in d[6]:
				var gate_state = d[6][site]
				if not s[22].has(site) or not s[22][site][0] or not list(gate_state,2): return false
				if not gate_state[0] is int or gate_state[0]<0 or gate_state[0]>10000000: return false
				if not gate_state[1] is float or not (0.<=gate_state[1] and gate_state[1]<=100.+70.*gate_state[0]): return false
		var wire=bag[23].get("wire85",{})
		if not wire is Dictionary or wire.size()>d[3].size(): return false
		for site in wire:
			var row=wire[site]
			if site not in d[3] or not list(row,2) or not row[0] is int or row[0] not in range(1,5): return false
			if not row[1] is Dictionary or row[1].size()>96: return false
			for wire_id in row[1]:
				if not wire_id is int or wire_id not in range(96) or not row[1][wire_id] is int or row[1][wire_id] not in range(1,28): return false
		for gate in d[3]:
			if not s[22].has(gate): return false
		for idx in d[4]:
			if tagged.has(idx) or not idx is int or idx<0 or idx>=s[14].size(): return false
	if bag.size()==24 and not preload("res://distress.gd").new().valid(bag[23].get("distress",[]),s[14],bag[23].get("defenses",[])): return false
	var rows = bag[23].get("rescues",[]) if bag.size()==24 else []
	var region=bag[23].get("district63",{}) if bag.size()==24 else {}
	if bag.size()==24 and bag[23].has("district63") and not preload("res://outskirts.gd").new().valid(region): return false
	var first_rescue=10 if region.get("expanded",false) else 7
	if not list(rows,s[18].size()-first_rescue): return false
	if bag.size()==24 and bag[23].has("social"):
		for id in bag[23].social.pair:
			if id>=s[18].size(): return false
	var seen = []
	for i2 in rows.size():
		var r = rows[i2]
		if not list(r,3) or r[0] not in [0,2] or r[0] in seen or r[2] not in range(24): return false
		seen.append(r[0])
		var member = s[18][first_rescue+i2]
		if r[1] not in ["search","escort","joined","post","lost"]: return false
		if r[1] in ["search","escort"] and i2!=rows.size()-1: return false
		if r[1]=="joined":
			if not member[8] and first_rescue+i2 not in bag[15]: return false
		elif member[8] or member[9]!={"search":"shelter","escort":"follow","post":"post","lost":"retired"}[r[1]]: return false
	var bio = bag[19]
	if bio is Dictionary and bio.has("mission") and (bio.mission not in [0,1] or bio.mission*2 not in seen): return false
	if not bio is Dictionary or not bio.has_all(["face","name","look","job","roll","perk","coat","keen","weak"]): return false
	if not valid_practice(bio): return false
	for key in ["stealth","driver"]:
		if bio.get(key,0) not in range(4): return false
	return bio.name is String and bio.face in range(24) and bio.look in range(4) and bio.job in range(10) and bio.perk in range(9 if bio.has("origin_id") else 6) and bag[21] in range(-1,s[18].size())

func rect(w):
	return Rect2(w.hud.size*.5+Vector2(-333,122),Vector2(666,59)) if w.waiting else Rect2(w.hud.size*.5+Vector2(-130,-319),Vector2(260,59))

func confirm_rect(w,i):
	return Rect2(w.hud.size*.5+Vector2(-326+336*i,44),Vector2(316,68))

func draw(w):
	var center = w.hud.size*.5
	if not pending.is_empty():
		w.hud.draw_rect(Rect2(Vector2.ZERO,w.hud.size),Color("071416f6"))
		w.label_at(center+Vector2(-326,-96),"นำเข้าเซฟของ "+pending[24][19].name+"  •  ชีวิต "+str(pending[2]),27,Color("ffcf82"))
		w.label_at(center+Vector2(-326,-32),"นำเข้าเซฟลงช่อง %02d เท่านั้น"%(w.slot_id+1),22,Color.WHITE)
		w.chip(confirm_rect(w,0),"ยกเลิก")
		w.chip(confirm_rect(w,1),"ยืนยันนำเข้า")
		return
	if w.waiting:
		if w.save_status=="SAVED": w.chip(rect(w),"คัดลอกเซฟเพื่อย้ายเกม  [B]")
	else:
		w.chip(rect(w),"นำเข้าเซฟ  [V]")
	if note!="":
		var y = 305 if w.waiting else 244 if not w.journey.saved.is_empty() else 330
		w.hud.draw_rect(Rect2(center+Vector2(-484,y-33),Vector2(968,49)),Color("14272a"))
		w.hud.draw_string(w.ui_font,center+Vector2(-476,y),w.thai(note),HORIZONTAL_ALIGNMENT_CENTER,952,21,Color("ffcf82"))

func handle(w,e):
	var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if not pending.is_empty():
		if key==KEY_ESCAPE or tap and confirm_rect(w,0).has_point(e.position):
			pending = []
		elif key==KEY_ENTER or tap and confirm_rect(w,1).has_point(e.position):
			if w.store_run(pending):
				pending = []
				w.get_tree().reload_current_scene()
				return true
			pending = []
			note = "บันทึกไม่สำเร็จ เซฟเดิมยังอยู่"
		w.hud.queue_redraw()
		return true
	if not (tap and rect(w).has_point(e.position) or key==(KEY_B if w.waiting else KEY_V)): return false
	if w.waiting:
		if w.save_status!="SAVED": return true
		var state = w.read_run()
		var code = encode(state) if valid(state) else ""
		note = "คัดลอกไม่ได้ กรุณาตรวจเซฟและสิทธิ์คลิปบอร์ด"
		if code!="":
			DisplayServer.clipboard_set(code)
			if DisplayServer.clipboard_get()==code: note = "คัดลอกแล้ว • เปิดเกมรุ่นใหม่แล้วแตะ นำเข้าเซฟ หรือวางเก็บไว้ในโน้ตส่วนตัว"
	else:
		pending = decode(DisplayServer.clipboard_get().strip_edges())
		note = "ไม่พบรหัสเซฟที่สมบูรณ์ในคลิปบอร์ด" if pending.is_empty() else ""
	w.hud.queue_redraw()
	return true

func city_data(d,cars):
	if not d is Dictionary or not d.has_all(["groups","portals"]) or not list(d.groups,4): return false
	if d.has("coast64"):
		var data=d.coast64
		if not data is Dictionary or not data.get("enabled") is bool or not data.get("found") is Array: return false
		if data.found.size()>3 or (not data.enabled and not data.found.is_empty()): return false
		for p in data.found:
			if not p is Vector2 or p not in preload("res://coastlands.gd").SITES or data.found.count(p)>1: return false
	if d.has("paths") and (not d.paths is PackedByteArray or d.paths.size()!=62001): return false
	if d.has("crossings") and not preload("res://crossings.gd").new().valid(d.crossings): return false
	if d.has("ops") and not preload("res://operations.gd").new().valid(d.ops,cars.size()): return false
	if d.has("social") and not preload("res://bonds.gd").new().valid(d.social): return false
	for field in ["elapsed48","wave48"]:
		if d.has(field) and (not d[field] is float or not is_finite(d[field]) or d[field]<0.): return false
	if not d.get("human_hp",false) is bool or not preload("res://aftermath.gd").new().valid(d.get("remains",[])): return false
	if not d.get("masts",[]) is Array or not d.get("walls",{}) is Dictionary: return false
	for id in d.get("masts",[]):
		if id not in range(4): return false
	for pt in d.get("walls",{}):
		if not point(pt) or not (d.walls[pt] is float or d.walls[pt] is int) or not (d.walls[pt]>=0 and d.walls[pt]<=130): return false
	if not d.get("regional",false) is bool: return false
	if not d.get("legacy_cast",true) is bool: return false
	if not d.get("legacy_cast",true):
		if not list(d.get("portraits",[]),16): return false
		var used = {}
		for id in d.portraits:
			if not id is int or id not in range(24) or used.has(id): return false
			used[id] = true
	if not d.portals is Array or d.portals.size()>256: return false
	for pt in d.portals:
		if not point(pt): return false
	var batches=d.get("batches",{})
	if not batches is Dictionary or batches.size()>5: return false
	for k in batches:
		if not k is int or k<0 or k>=5: return false
		var v=batches[k]
		if not (v is float or v is int) or not is_finite(v) or v<=0 or v>preload("res://baseboard.gd").RECIPES[k][4]: return false
	var surveyed=d.get("surveyed",[])
	if not surveyed is Array or surveyed.size()>12: return false
	for pt in surveyed:
		if not point(pt) or surveyed.count(pt)>1: return false
	var partial=d.get("search_progress",{})
	if not partial is Dictionary or partial.size()>1024: return false
	for pt in partial:
		var fraction=partial[pt]
		if not point(pt) or not fraction is float or not is_finite(fraction) or fraction<=0. or fraction>=1.: return false
	var damage=d.get("latches",{})
	if not damage is Dictionary or damage.size()>256: return false
	for pt in damage:
		var record=damage[pt]
		if not point(pt) or not list(record,2): return false
		for amount in record:
			if not amount is int or amount<0 or amount>4: return false
		if record[1]>0 and (pt not in d.portals or record[0]==0): return false
		if record[0]==0 and pt in d.portals: return false
	var assigned = []
	for row in d.groups:
		if not list(row,6) or row[0] not in ["sos","demand","fight","quiet","truce","ally","fallen"]: return false
		if not row[1] is int or row[1]<0 or not row[2] is int or row[2]< -1 or row[2]>=cars.size(): return false
		if not row[3] is int or not (row[4] is float or row[4] is int) or not (list(row[5],2) or list(row[5],4)): return false
		if row[2]>=0:
			if row[2] in assigned: return false
			assigned.append(row[2])
		for g in row[5]:
			if not list(g,7) or not point(g[0]) or not g[1] is int or g[1]>(100 if d.get("human_hp",false) else 4) or g[2] not in range(7): return false
			if not (g[3] is float or g[3] is int) or g[4] not in [0,1] or not g[5] is bool: return false
			if g[5] and (row[2]<0 or g[2] not in [2,5]): return false
			if g[6]!=null and not point(g[6]): return false
	return true

func practice_value(v,limit):
	return (v is int or v is float) and is_finite(v) and v>=0 and v<=limit

func valid_practice(b):
	if not b.get("roll") is int or b.get("keen") not in range(5) or b.get("weak") not in range(5): return false
	var scores=b.get("practice57",{})
	var jobs=b.get("jobs57",{})
	if not scores is Dictionary or scores.size()>5 or not jobs is Dictionary or jobs.size()>10: return false
	for key in scores:
		if not key is int or key not in range(5) or not list(scores[key],4): return false
		for v in scores[key]:
			if not practice_value(v,56.01): return false
	for key in jobs:
		if not key is int or key not in range(10) or not practice_value(jobs[key],56.): return false
	for key in ["driver_m","stealth_m"]:
		var limit=1500. if key=="driver_m" else 360.
		if not practice_value(b.get(key,0),limit) or b.get(key,0)>=limit: return false
	return true

func profile_ok(b):
	if not b is Dictionary or not valid_practice(b): return false
	for key in ["stealth","driver"]:
		if b.get(key,0) not in range(4): return false
	if not b is Dictionary or not b.has_all(["face","name","look","job","roll","perk","coat","keen","weak"]): return false
	if not b.name is String or not b.coat is String or not b.roll is int: return false
	if b.face not in range(24) or b.look not in range(4) or b.job not in range(10) or b.perk not in range(9) or b.keen not in range(5) or b.weak not in range(5): return false
	if b.get("origin_id",0) not in range(12) or b.get("mission",0) not in range(2) or b.get("duty",-1) not in range(-1,9): return false
	if b.get("founder",false) and b.perk>5: return false
	for key in ["loss","fever","injury","exposure","mood"]:
		var v=b.get(key,0)
		if not (v is int or v is float) or not is_finite(v) or v<0 or v>{"loss":35,"fever":360,"injury":240,"exposure":100,"mood":100}[key]: return false
	return true
