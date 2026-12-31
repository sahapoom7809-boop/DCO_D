extends RefCounted

# The archive is derived from the four real cabinet records. Reopening a
# drawer or importing a game cannot trigger the completion supplies twice.
const KIND = ["PANTRY","TOOLBOX","MEDICINE","DRAWERS"]
const LABEL = ["ตู้ครัวหลังเคาน์เตอร์","ตู้เครื่องมือฝั่งขวาหลังร้าน","ตู้ยาฝั่งซ้ายหลังกระดาน","ลิ้นชักฝั่งซ้ายหลังห้าง"]
const TITLES = ["ใบสั่งอาหารโต๊ะหก","สมุดช่างกะดึก","รายชื่อบนซองยา","ตั๋วเรือสองใบ"]
const TIME = ["วันที่ 1   •   18:20","วันที่ 1   •   23:45","วันที่ 2   •   04:10","วันที่ 2   •   06:30"]
const NOTES = [
	["โนรา ถ้าเธอย้อนกลับมาที่ร้าน ให้มองออกไปทางถนน","รถโรงเรียนคันสีเหลืองจอดรอเราจนมืด","ฉันเอาซุปขึ้นรถไปสิบสองถ้วย มีคนบนรถสิบสามคน","คนขับยกถ้วยของเขาให้ฉัน บอกว่าชื่อเรย์","เขาจะพาเราไปเติมน้ำมันที่อีสต์เกตก่อนลงใต้","— ไอวี่"],
	["เรย์ฝากนาฬิกาไว้แทนค่าน้ำมัน เข็มหยุดตอนห้าทุ่ม","ฉันเปลี่ยนสายพานให้รถโรงเรียนตอนทุกคนหลับ","ผู้หญิงจากร้านอาหารแบ่งซุปให้ฉันครึ่งถ้วย","ก่อนออกเดินทาง เธอฝากข้อความถึงคนชื่อโนรา","ถ้าได้ยินชื่อนี้ทางวิทยุ ให้บอกว่าไปโรงเรียนทางใต้","— เบน ช่างประจำปั๊ม"],
	["นับคนได้สิบสามคน มีคนไข้สองคนเดินต่อไม่ไหว","ตอนตีสี่ได้ยินเสียงเคาะประตูเป็นจังหวะสามครั้ง","โนรามาถึงพร้อมเปลสนามหลังเดินตามรอยยางมาทั้งคืน","ฉันไม่เคยเห็นใครกอดกันนานขนาดนั้น","พวกเขาจะไปรอเรือที่ห้างใกล้ท่าเรือฝั่งตะวันตก","— อีฟ ห้องพยาบาล"],
	["เรือรับได้อีกสิบสองคน เรามีกันสิบสี่","เรย์บอกว่าจะอยู่รอเรือเที่ยวหน้าเอง","เบนเดินมาจากลานจอดรถแล้วยื่นนาฬิกาคืนให้เขา","ฉันกับไอวี่เลยยกตั๋วให้คนขับกับช่าง","ถ้าเห็นไฟกะพริบสามครั้งบนฝั่ง รู้ไว้ว่าเรายังอยู่","— โนรา"]]
const GOLD = Color("f1c67b")
const LIGHT = Color("f1ecdf")
const MINT = Color("8dd3bd")
var sites = []
var points = []
var page = 0
var shown = false
var reward = false

func bind(w):
	sites = w.city.avenues.stops.duplicate()
	points.clear()
	for n in sites.size():
		var at = sites[n]
		var target = null
		for p in w.cache_rooms.get(at,[]):
			if not w.caches.has(p) or w.caches[p].kind!=KIND[n]: continue
			if n==1 and p.x<at.x or n==3 and p.x>at.x: continue
			target = p
			break
		points.append(target)

func found(w,i):
	return points[i]==null or not w.caches.has(points[i]) or w.caches[points[i]].seen

func total(w):
	var result = 0
	for i in points.size():
		if found(w,i): result += 1
	return result

func discover(w,p):
	var i = points.find(p)
	if i<0: return
	page = i
	shown = true
	reward = total(w)==4
	if reward:
		var items = w.caches[p].items
		for key in ["Food","Medkit","Parts"]:
			items[key] = items.get(key,0)+{"Food":3,"Medkit":2,"Parts":6}[key]

func tab(w):
	return Rect2(w.hud.size*.5+Vector2(-611,-322),Vector2(256,61))

func row(w,i):
	return Rect2(w.hud.size*.5+Vector2(-539,-161+i*92),Vector2(300,82))

func close_rect(w):
	return Rect2(w.hud.size*.5+Vector2(349,-258),Vector2(192,57))

func go(w):
	return Rect2(w.hud.size*.5+Vector2(116,184),Vector2(401,63))

func input(w,e):
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if not shown:
		if not w.map_open or points.size()!=4: return false
		if key!=KEY_N and not (tap and tab(w).has_point(e.position)): return false
		reward = false
		shown = true
		w.hud.queue_redraw()
		return true
	if key in [KEY_ESCAPE,KEY_N,KEY_M,KEY_E] or tap and close_rect(w).has_point(e.position):
		shown = false
		reward = false
	elif w.map_open and not found(w,page) and (key in [KEY_ENTER,KEY_KP_ENTER] or tap and go(w).has_point(e.position)):
		w.city.target = sites[page]
		w.notice = w.city.NAMES[page]+"  •  "+LABEL[page]
		w.notice_time = 4.
		shown = false
		w.toggle_map()
	else:
		for i in 4:
			if key==KEY_1+i or tap and row(w,i).has_point(e.position): page = i
	w.hud.queue_redraw()
	return true

func draw(w):
	var mid = w.hud.size*.5
	var ui = w.hud
	var num = total(w)
	ui.draw_rect(Rect2(Vector2.ZERO,w.hud.size),Color("050b0edf"))
	ui.draw_rect(Rect2(mid-Vector2(570,285),Vector2(1140,570)),Color("132225"))
	ui.draw_rect(Rect2(mid-Vector2(570,285),Vector2(1140,4)),GOLD)
	w.label_at(mid+Vector2(-531,-212),"รถเที่ยวสุดท้าย",34,LIGHT)
	w.label_at(mid+Vector2(-218,-215),"บันทึกอพยพ   %d / 4"%num,22,GOLD)
	w.chip(close_rect(w),"กลับ  [Esc]")
	for i in 4:
		var rect = row(w,i)
		ui.draw_rect(rect,Color("354541" if page==i else "1c3234"))
		var done = found(w,i)
		ui.draw_rect(Rect2(rect.position,Vector2(5,82)),GOLD if page==i else MINT if done else Color("425456"))
		w.label_at(rect.position+Vector2(19,33),"%d    "%(i+1)+w.city.NAMES[i],21,LIGHT)
		w.label_at(rect.position+Vector2(19,62),TITLES[i] if done else "ยังไม่พบ",17,MINT if done else Color("9cafaa"))
	var at = mid+Vector2(-189,-124)
	var site = w.city.avenues.SIGNS[w.city.buildings[sites[page]].kind-8]
	if found(w,page):
		w.label_at(at,TITLES[page],29,GOLD)
		w.label_at(at+Vector2(0,40),TIME[page]+"    /    "+site,19,MINT)
		for j in NOTES[page].size():
			w.label_at(at+Vector2(0,94+j*35),NOTES[page][j],22,LIGHT)
	else:
		w.label_at(at,site,29,GOLD)
		w.label_at(at+Vector2(0,53),"เบาะแสจากรถโรงเรียนสีเหลือง",21,MINT)
		w.label_at(at+Vector2(0,126),"เข้าอาคารแล้วค้น"+LABEL[page],23,LIGHT)
		w.label_at(at+Vector2(0,171),"สังเกตสัญลักษณ์แถบเหลืองสามขีดข้างตู้",20,LIGHT)
		if w.map_open: w.chip(go(w),"ปักหมุดจุดค้นหา  [Enter]")
		else: w.label_at(at+Vector2(0,240),"เปิดแผนที่เพื่อปักหมุด",19,MINT)
	if reward: w.label_at(mid+Vector2(-531,245),"ในตู้สุดท้ายมีอาหาร 3 มื้อ ชุดยา 2 ชุด และอะไหล่ 6 ชิ้นเพิ่มให้เก็บ",20,GOLD)
	elif num==4: w.label_at(mid+Vector2(-531,245),"เก็บบันทึกครบแล้ว  •  ไฟสามครั้งจากฝั่ง",20,MINT)
	else: w.label_at(mid+Vector2(-531,245),"ค้นครบ 4 จุดเพื่อรับเสบียงในตู้สุดท้าย",18,GOLD)
