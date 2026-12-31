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
	return p is Vector2 and p.is_finite() and p.abs().x<301 and p.abs().y<301

func valid(s):
	if not list(s,26) or s[0]!=13 or not s[25] is int or s[25]<=0: return false
	if not point(s[1]) or not s[7] is Vector3 or not point(s[20]): return false
	if not (s[2] is int or s[2] is float) or s[2]<=0 or s[2]>200: return false
	if not (s[9] is float or s[9] is int) or not is_finite(s[9]): return false
	if not s[12] is Array or not s[13] is Array or not s[19] is Dictionary: return false
	if not s[14] is Array or s[14].size()>128: return false
	for e in s[14]:
		if not (list(e,2) or list(e,4)) or not point(e[0]): return false
		if e.size()==4:
			if not (list(e[2],0) or list(e[2],2)) or not e[3] is float: return false
			for p in e[2]:
				if not point(p): return false
	var t = s[17]
	if not list(t,10) or not list(t[0],2) or not list(t[1],2) or not point(t[2]): return false
	if not list(t[9],3) or not t[9][0] in range(4) or not t[9][2] is Array or t[9][2].size()>80: return false
	for car in t[9][2]:
		if not list(car,4) or car[0] not in range(4) or not point(car[1]): return false
	if not list(s[18],7): return false
	var cars = []
	var parked = t[9][2].map(func(row):return row[1])
	if not t[3]: parked.append(t[2])
	for g in s[18]:
		if not list(g,17) or not point(g[0]) or not point(g[7]) or not g[6] is Dictionary: return false
		if not g[6].has_all(["energy","food","mood","job","branches","mastery","run","sense","fight","work","shots"]): return false
		if not list(g[6].branches,5) or not list(g[6].mastery,5): return false
		for flag in ["ration","bandage","fed"]:
			if not g[6].get(flag,false) is bool: return false
		if g[6].job not in range(-1,9) or g[6].get("bed",0) not in range(3): return false
		if not g[6].get("infected",false) is bool or not g[6].get("dosed",false) is bool: return false
		if g[6].has("trip")!=(g[9]=="expedition"): return false
		if g[6].has("trip"):
			var trip = g[6].trip
			if not trip is Dictionary or not trip.has_all(["kind","time","start","car"]): return false
			if not g[8] or not g[15] or trip.kind not in range(3) or not point(trip.start): return false
			if not trip.time is float or not is_finite(trip.time) or trip.time<0. or trip.time>36.: return false
			if trip.car!=null:
				if not point(trip.car) or trip.car in cars or trip.car not in parked: return false
				cars.append(trip.car)
	if not s[22] is Dictionary or s[22].size()!=6: return false
	if s[20]!=Vector2(0,10) and not s[22].has(s[20]): return false
	var i = 0
	for p in s[22]:
		var f = s[22][p]
		if not point(p) or not list(f,2) or not f[1] is Dictionary: return false
		var rooms = f[1].keys().filter(func(k):return k in range(6)).size()
		if rooms>[3,4,6,6,3,4][i] or f[1].size()-rooms>[1,2,3,3,1,2][i]: return false
		for k in f[1]:
			if k not in range(9) or f[1][k] not in [1,2,3]: return false
		i += 1
	var bag = s[24]
	if not (list(bag,23) or list(bag,24)) or not bag[0] is Dictionary or not bag[1] is Array or not list(bag[2],28) or not bag[3] is Dictionary: return false
	if not list(bag[4],5) or not bag[5] is Array or bag[9] not in range(3) or not list(bag[10],5) or not list(bag[11],5): return false
	if not bag[12] is Dictionary or not list(bag[13],2) or not bag[14] is Array or not bag[15] is Array or not bag[16] is Array: return false
	for id in bag[15]:
		if id not in range(7): return false
	if bag.size()==24 and not city_data(bag[23],t[9][2]): return false
	var bio = bag[19]
	if not bio is Dictionary or not bio.has_all(["face","name","look","job","roll","perk","coat","keen","weak"]): return false
	return bio.name is String and bio.face in range(12) and bio.look in range(4) and bio.job in range(6) and bio.perk in range(9 if bio.has("origin_id") else 6) and bag[21] in range(-1,7)

func rect(w):
	return Rect2(w.hud.size*.5+Vector2(-333,122),Vector2(666,59)) if w.waiting else Rect2(w.hud.size*.5+Vector2(-130,-319),Vector2(260,59))

func confirm_rect(w,i):
	return Rect2(w.hud.size*.5+Vector2(-326+336*i,44),Vector2(316,68))

func draw(w):
	var center = w.hud.size*.5
	if not pending.is_empty():
		w.hud.draw_rect(Rect2(Vector2.ZERO,w.hud.size),Color("071416f6"))
		w.label_at(center+Vector2(-326,-96),"นำเข้าเซฟของ "+pending[24][19].name+"  •  ชีวิต "+str(pending[2]),27,Color("ffcf82"))
		w.label_at(center+Vector2(-326,-32),"ยืนยันเพื่อแทนที่เซฟในเครื่องด้วยเซฟที่คัดลอกมา",22,Color.WHITE)
		w.chip(confirm_rect(w,0),"ยกเลิก")
		w.chip(confirm_rect(w,1),"ยืนยันนำเข้า")
		return
	if w.waiting:
		if w.save_status=="SAVED": w.chip(rect(w),"คัดลอกเซฟเพื่อย้ายเกม  [B]")
	else:
		w.chip(rect(w),"นำเข้าเซฟ  [V]")
	if note!="":
		var y = 211 if w.waiting else 244 if not w.journey.saved.is_empty() else -232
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
	if d.get("stance",1) not in [0,1,2]: return false
	if d.has("survival"):
		var v = d.survival
		if not v is Dictionary or not v.has_all(["day","last","raid","infected"]): return false
		if not v.day is int or v.day<1 or not v.last is int or v.last<0 or v.last>v.day: return false
		if not v.infected is bool or not v.raid is float or not is_finite(v.raid) or v.raid<0. or v.raid>30.: return false
	if not d.portals is Array or d.portals.size()>256: return false
	for pt in d.portals:
		if not point(pt): return false
	var assigned = []
	for row in d.groups:
		if not list(row,6) or row[0] not in ["sos","demand","fight","quiet","truce","ally","fallen"]: return false
		if not row[1] is int or row[1]<0 or not row[2] is int or row[2]< -1 or row[2]>=cars.size(): return false
		if not row[3] is int or not (row[4] is float or row[4] is int) or not list(row[5],2): return false
		if row[2]>=0:
			if row[2] in assigned: return false
			assigned.append(row[2])
		for g in row[5]:
			if not list(g,7) or not point(g[0]) or not g[1] is int or g[1]>4 or g[2] not in range(7): return false
			if not (g[3] is float or g[3] is int) or g[4] not in [0,1] or not g[5] is bool: return false
			if g[5] and (row[2]<0 or g[2] not in [2,5]): return false
			if g[6]!=null and not point(g[6]): return false
	return true
