extends RefCounted

const INK = Color("0e191c")
const AMBER = Color("ffca79")
const MINT = Color("84e4c6")
const SLATE = Color("a4babb")
const VOCATIONS = ["นักส่งของ","นักข่าว","ครูฝึกมวย","นักดับเพลิง","เจ้าหน้าที่รักษาความปลอดภัย","นักปีนเขา"]
const STORIES = [
	"กำลังตามรอยคนที่ทิ้งรถไว้บนถนนสายนี้",
	"ได้ยินเสียงปืนจากบ้านหลังถัดไป ระวังด้วย",
	"ฉันกำลังตามหาเสบียงสำหรับคืนนี้",
	"กระเป๋ายาหายตอนหนีออกจากคลินิก",
	"เจอเมล็ดพันธุ์มา อยากหาที่ปลูกให้ได้",
	"ฉันกำลังหาชิ้นส่วนมาซ่อมเครื่องปั่นไฟ",
	"วิทยุรับเสียงขอความช่วยเหลือได้แค่ครึ่งเดียว"]
const INTRO = ["วิ่งนำหน้าฝูงซอมบี้","ค้นเสบียงตามตู้ได้ไว","ถนัดต่อสู้โดยไม่ใช้ปืน","ทนต่อการโจมตี","เชี่ยวชาญการใช้ปืน","เดินทางไกลได้ต่อเนื่อง"]

var candidates = []
var portraits = []
var choice = 0
var choosing = false
var talking = null
var line = ""
var topic = ""

func prepare(w):
	var rng = RandomNumberGenerator.new()
	rng.seed = w.run_seed+421
	var names = w.NICKNAMES.duplicate()
	var coats = w.COATS.duplicate()
	for bio in w.people:
		names.erase(bio.name)
		coats.erase(bio.coat)
	var traits = range(w.HERO_TALENTS.size())
	var looks = range(4)
	candidates = [w.people[0].duplicate()]
	traits.erase(candidates[0].perk)
	looks.erase(candidates[0].look)
	for i in 2:
		var bio = candidates[0].duplicate()
		bio.name = w.choose_unused(names,rng)
		bio.look = w.choose_unused(looks,rng)
		bio.perk = w.choose_unused(traits,rng)
		bio.coat = w.choose_unused(coats,rng)
		bio.height = rng.randf_range(.94,1.07)
		candidates.append(bio)

	w.tailor.cast.assign(w.people+candidates.slice(1),w.run_seed)
	candidates[0] = w.people[0].duplicate()

func portrait(_w,bio,_id):
	portraits.append(bio.face)

func clear_portraits():
	portraits.clear()

func start(w):
	choosing = true
	for person in candidates:
		portrait(w,person,0)
		w.fitting.prepare(w,person,0,true)
	w.hud.queue_redraw()

func choose(w,i):
	if not choosing: return
	choice = i
	w.people[0] = candidates[i]
	choosing = false
	clear_portraits()
	w.fitting.clear()
	w.begin_world([])
	if w.auto_save: w.checkpoint()
	w.hud.queue_redraw()

func rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-548+372*i,-202),Vector2(352,438))

func button(w,i):
	return Rect2(w.hud.size/2+Vector2(-430+(i%2)*436,34+int(i/2)*70),Vector2(418,58))

func text(w,p,s,size,color=Color.WHITE,width=640,align=HORIZONTAL_ALIGNMENT_LEFT):
	w.hud.draw_string(w.ui_font,p,s,align,width,size,color)

func draw_picture(w,i,r):
	w.tailor.cast.picture(w.hud,portraits[i],r)

func draw(w):
	var p = w.hud.size/2
	var canvas = w.hud
	if choosing:
		canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),INK)
		text(w,p+Vector2(-545,-296),"LAST FRONTIER     /     เริ่มการเดินทาง",19,AMBER)
		text(w,p+Vector2(-548,-236),"เลือกผู้รอดชีวิต",42)
		text(w,p+Vector2(-90,-239),"เริ่มคนเดียว  •  มือเปล่า  •  สุ่มจุดเกิด",23,SLATE,630,HORIZONTAL_ALIGNMENT_RIGHT)
		for i in 3:
			var r = rect(w,i)
			var q = r.position
			var bio = candidates[i]
			var skill = w.HERO_TALENTS[bio.perk]
			canvas.draw_rect(r,Color("192a2e"))
			draw_picture(w,i,Rect2(q,Vector2(206,190)))
			w.fitting.paint(w,bio,Rect2(q+Vector2(206,0),Vector2(146,190)))
			canvas.draw_rect(Rect2(q+Vector2(0,190),Vector2(352,3)),AMBER)
			text(w,q+Vector2(19,233),bio.name,29)
			text(w,q+Vector2(18,233),VOCATIONS[bio.perk],18,SLATE,314,HORIZONTAL_ALIGNMENT_RIGHT)
			text(w,q+Vector2(18,280),skill[0]+"   /   "+skill[1],19,MINT)
			var lead = [2,1,3,4,0,2][bio.perk]
			text(w,q+Vector2(18,310),w.skills.TITLES[lead]+"  2 / 7   •   "+w.skills.profession(bio),17,SLATE)
			text(w,q+Vector2(18,338),w.tailor.cast.FRAME[bio.face]+"   •   "+w.skills.disposition(bio),16,AMBER)
			w.chip(Rect2(q+Vector2(16,355),Vector2(320,61)),"เลือก "+bio.name+"   ["+str(i+1)+"]")
		text(w,p+Vector2(-540,292),"แตะการ์ดหรือกด 1–3  •  ระหว่างทาง เข้าใกล้คนที่พบแล้วแตะคุยเพื่อชวนเข้าทีม",20,SLATE,1080,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var g = talking
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),Color("040b0db5"))
	canvas.draw_rect(Rect2(p-Vector2(464,270),Vector2(928,542)),INK)
	canvas.draw_rect(Rect2(p-Vector2(464,270),Vector2(928,4)),AMBER)
	w.fitting.paint(w,g.bio,Rect2(p+Vector2(-430,-231),Vector2(295,214)))
	var q = p+Vector2(-103,-190)
	text(w,q,g.title+"   /   "+w.ROLES[g.id],28)
	text(w,q+Vector2(0,38),w.TRAITS[g.bio.perk],19,MINT)
	text(w,q+Vector2(0,78),"ชีวิต %d  •  "%int(g.hp)+(w.thai(g.task) if g.joined else "ผู้รอดชีวิตอิสระ"),18,SLATE)
	text(w,q+Vector2(0,125),line,20,AMBER,546)
	text(w,q+Vector2(0,162),topic,18,SLATE,546)
	var labels = actions(w,g)
	for i in 6: w.chip(button(w,i),labels[i]+"   ["+str(i+1)+"]")

func actions(w,g):
	if not g.joined:
		return ["ชวนเข้าทีม","ถามเรื่องที่เกิดขึ้น","ให้ยา 1 ชุด" if g.need=="med" else "แบ่งอาหาร 1 มื้อ","ถามเส้นทาง","คุยกับคนถัดไป" if w.near_people().size()>1 else "ถามเรื่องทักษะ","แยกย้าย"]
	return ["ตามฉันมา","รอที่นี่","ออกหาเสบียง","กลับฐานและทำงาน","คุยกับคนถัดไป" if w.near_people().size()>1 else "ถามเรื่องทักษะ","จบบทสนทนา"]

func open(w,g):
	if g==null: return
	clear_portraits()
	talking = g
	w.fitting.reset(w,g)
	portrait(w,g.bio,g.id+1)
	w.shooting = false
	w.fingers.clear()
	w.aim_time = 0
	w.combat_pose(w.hero,false,0)
	line = "มีอะไรให้ช่วยบ้าง?" if g.joined else STORIES[g.id]
	topic = request(g)
	w.hud.queue_redraw()

func request(g):
	match g.need:
		"med": return "ฉันบาดเจ็บ ขอชุดปฐมพยาบาลสักชุดได้ไหม?"
		"food": return "ขออาหารสักมื้อก่อนเดินทางต่อได้ไหม?"
		_: return "สั่งงานได้เมื่อเข้าทีม" if not g.joined else "เลือกคำสั่งด้านล่าง"

func close(w):
	clear_portraits()
	talking = null
	w.fitting.clear()
	w.fingers.clear()
	w.shooting = false
	w.hud.queue_redraw()

func answer(w,i):
	var g = talking
	if i==5:
		close(w)
		return
	if i==4:
		var others = w.near_people()
		if others.size()>1:
			open(w,others[(others.find(g)+1)%others.size()])
			return
		line = w.skills.profession(g.bio)+"   •   "+w.skills.disposition(g.bio)
		topic = "ยิง %d   •   ไหวพริบ %d   •   อึด %d   •   ประชิด %d   •   งาน %d"%[w.rank_of(g.life.shots),w.rank_of(g.life.sense),w.rank_of(g.life.run),w.rank_of(g.life.fight),w.rank_of(g.life.work)]
	elif g.joined:
		if i==3 and w.camp==w.HOME:
			line = "เรายังไม่มีที่มั่น"
			topic = "ซ่อมประตูแล้วไปยึดฐานที่ธงก่อน"
		else:
			w.give_order(g,["follow","wait","scout","base"][i])
			close(w)
	elif i==0:
		if g.need!="":
			line = "ฉันอยากไปด้วย แต่ยังไม่พร้อม"
			topic = request(g)
		else:
			w.give_order(g,"follow")
			line = "ตกลง ฉันจะไปด้วย"
			topic = "เข้าทีมแล้ว  •  ปิดหน้าต่างเพื่อเดินทางต่อ"
	elif i==1:
		line = STORIES[g.id]
		topic = request(g)
	elif i==2:
		var medical = g.need=="med"
		if (w.kits if medical else w.meals)<1:
			line = "ในกระเป๋าคุณไม่มี"+("ชุดปฐมพยาบาล" if medical else "อาหาร")
			topic = "ลองค้นตู้ยาหรือตู้เย็นในอาคารใกล้ ๆ"
		else:
			if medical:
				w.kits -= 1
				g.hp = minf(w.skills.max_hp(w,g),g.hp+40)
			else:
				w.meals -= 1
				g.life.food = minf(100,g.life.food+45)
			g.need = ""
			g.life.mood = minf(100,g.life.mood+12)
			line = "ขอบใจมาก ตอนนี้ฉันพร้อมเดินทางแล้ว"
			topic = "เลือกชวนเข้าทีมได้แล้ว"
			if w.auto_save: w.checkpoint()
	elif i==3:
		var site = w.closest_shelter()
		var dir = site-w.player
		line = "ที่มั่นใกล้สุดอยู่ที่ "+w.shelters[site]+"  ราว %d ม."%roundi(dir.length())
		topic = "เปิดแผนที่แล้วมองหาเส้นรอบฐานสีเหลือง"
	w.hud.queue_redraw()

func input(w,e):
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if choosing:
		for i in 3:
			if key==KEY_1+i or (tap and rect(w,i).has_point(e.position)):
				choose(w,i)
				break
		return true
	if talking!=null:
		if key==KEY_ESCAPE: close(w)
		else:
			for i in 6:
				if key==KEY_1+i or (tap and button(w,i).has_point(e.position)):
					answer(w,i)
					break
		return true
	return false
