extends RefCounted

const UI=preload("res://interface.gd")
const INK = Color("0e191c")
const AMBER = Color("ffca79")
const MINT = Color("84e4c6")
const SLATE = Color("a4babb")
const VOCATIONS = ["นักส่งของ","นักข่าว","ครูฝึกมวย","นักดับเพลิง","เจ้าหน้าที่รักษาความปลอดภัย","นักปีนเขา"]
var candidates = []
var choice = 0
var choosing = false
var talking = null
var chat = preload("res://conversation.gd").new()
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

	w.tailor.cast.assign(w.people+candidates.slice(1),w.run_seed,w.legacy_cast)
	candidates[0] = w.people[0].duplicate()

var saved = []
var replace_save = false
var confirm = false
var rolls = 0
var picker = RandomNumberGenerator.new()

# A memory and an unfinished promise. Keep the selection with the character.
const ORIGINS = [
	[["วันปิดเมือง ฉันส่งของเหลืออีกบ้านเดียว","เด็กที่นั่นชอบวาดแผนที่ให้ฉันทุกครั้งที่ไปส่ง","คราวนี้ในแผนที่มีวงกลมสีแดงอยู่ที่หอส่งสัญญาณ"],
	 ["ตอนสะพานขาด ฉันขนข้าวจากร้านแม่ไปศูนย์พักพิง","พอกลับมาถึงร้าน เตายังอุ่น แต่แม่หายไปแล้ว","ฉันยังแวะดูครัวทุกบ้าน เผื่อจะเจอลายมือแม่บนโหลเกลือ"]],
	[["ฉันเป็นคนอ่านข่าวประกาศว่าอุโมงค์ปลอดภัย","สิบนาทีต่อมา ช่างภาพของฉันโทรมาจากอีกฝั่ง","ฉันต้องเอาเทปเสียงของเขาออกอากาศให้ได้สักครั้ง"],
	 ["ก่อนโรงพิมพ์จะเงียบ เราพิมพ์รายชื่อคนหายไว้ทั้งคืน","พอรุ่งสาง มีคนขีดชื่อหนึ่งออกแล้วเขียนว่า ยังอยู่","ตั้งแต่นั้นฉันก็พกปากกาแดงไปทุกที่"]],
	[["คืนนั้นฉันให้เด็กในค่ายซ้อมวิ่งไปที่สถานีรถไฟ","ตอนนับคนบนชานชาลา ขาดไปหนึ่งคน","ทุกเช้าฉันเลยเคาะระฆังสามครั้ง เผื่อเขายังจำได้"],
	 ["ฉันเคยเปิดโรงมวยให้คนแถวบ้านนอนหลบฝน","คืนที่ฝูงแรกบุก เราตัดเชือกเวทีมัดประตูไว้","ถ้าเจอที่ปลอดภัย ฉันอยากขึงเชือกพวกนั้นอีกครั้ง"]],
	[["ฉันส่งเด็กคนสุดท้ายลงบันไดรถดับเพลิงตอนตีสอง","คู่หูฉันยังอยู่ข้างบน ตอนตึกเริ่มพังลงมา","เมื่อคืนมีคนเคาะรหัสของเราผ่านวิทยุอีกครั้ง"],
	 ["ตอนรถน้ำคันสุดท้ายออกจากสถานี ฉันอยู่เวรรับสาย","สายหนึ่งโทรมาจากห้องเย็น บอกว่ามีคนอยู่ห้าคน","ฉันจดที่อยู่ไว้บนแขน และออกเดินตามหาพวกเขา"]],
	[["ตอนปิดโรงพยาบาล ฉันเป็นคนล็อกประตูฝั่งตะวันตก","ทุกคืนจะมีคนสอดกระดาษใต้ประตูมาให้","แผ่นสุดท้ายเป็นรูปกุญแจกับเลขห้องที่ฉันไม่เคยเห็น"],
	 ["ฉันเคยเข้าเวรดึกที่คลังสินค้าใกล้ทางรถไฟ","คืนหนึ่งมีเสียงร้องเพลงกล่อมเด็กดังมาจากตู้เปล่า","ฉันยังตามหารถไฟขบวนนั้นอยู่"]],
	[["เราผูกเชือกกันสี่คนตอนลงจากสันเขา","พอหมอกจาง ปลายเชือกอีกด้านถูกตัดขาด","เมื่อวานฉันเห็นปมแบบที่พี่สอนผูกอยู่ตรงป้ายทางเข้าเมือง"],
	 ["ก่อนวิทยุจะเงียบ พ่อบอกให้มองลงมาจากยอดผา","แสงไฟจากบ้านเรากะพริบเป็นจังหวะเดิมทุกคืน","ฉันเริ่มนับวันเดินทางในคืนแรกที่ไฟดวงนั้นดับ"]]]
const CREW = [
	["ฉันเดินตรวจทางรถไฟกับน้องชายทุกเช้า","วันที่ขบวนสุดท้ายออก เขาฝากนาฬิกาไว้กับฉัน","มันยังเดินอยู่ ฉันก็เลยเดินต่อ"],
	["เมื่อก่อนฉันเฝ้าประตูโรงเรียน","วันอพยพ ฉันยืนกันคนให้เด็กขึ้นรถจนครบ","ฉันอยากรู้ว่ารถสีเหลืองคันนั้นไปถึงไหนแล้ว"],
	["ฉันทำแผนที่เส้นทางให้รถส่งยา","วันหนึ่งถนนบนแผนที่ทุกสายถูกปิดพร้อมกัน","ฉันเลยเริ่มมองหาทางลัดจากหลังคาทีละตึก"],
	["ในห้องฉุกเฉิน เราเขียนชื่อคนไข้ไว้บนข้อมือ","มีคนหนึ่งจำชื่อตัวเองไม่ได้ แต่จำเพลงได้ทั้งเพลง","ฉันยังฮัมเพลงนั้นเวลาเดินผ่านบ้านที่เปิดไฟอยู่"],
	["สวนของยายโดนน้ำท่วมก่อนเมืองแตกไม่กี่วัน","ฉันเก็บฝักถั่วแห้งทันแค่กำมือเดียว","ถ้าเรามีแปลงปลูก ฉันจะเก็บครึ่งหนึ่งไว้ทำพันธุ์"],
	["ฉันเคยซ่อมรถให้คนทั้งซอยแลกกับข้าวเย็น","คืนที่ไฟดับ ฉันต่อแบตเตอรี่ให้วิทยุชุมชน","ยังมีคนออกอากาศทวงข้าวมื้อนั้นอยู่เลย"],
	["ฉันกับลูกสาวเล่นเกมส่งรหัสผ่านวิทยุทุกคืน","หลังอพยพ ฉันได้ยินรหัสนั้นแค่สองตัวแรก","ทุกครั้งที่เจอเสาสัญญาณ ฉันจะส่งอีกครึ่งกลับไป"]]

func story(bio,id=-1):
	if bio.get("scout77",false): return ["ผมเคยเป็นทหารลาดตระเวน คอยนำทางรถอพยพ","ก่อนวิทยุเงียบ ผมได้ยินเสียงน้องชายเรียกจากด่านเหนือ","ผมยังฟังคลื่นเดิมทุกคืน"]
	if bio.has("mission"): return preload("res://rescue.gd").STORIES[bio.mission]
	id = -1 if bio.get("founder",false) else bio.get("origin_id",id)
	if id>=7:
		return [
			["ฉันเคยขับรถส่งของตามถนนสายเหนือ","ทางหลักถูกปิดตั้งแต่วันแรก","ถ้าจะไปต่อ เราใช้ทางหลังตลาดได้"],
			["ผมอยู่เฝ้าอู่จนไฟดับ","เสียงเครื่องปั่นไฟล่อพวกมันมา","ผมเลยหนีมาตามถนนด้านตะวันออก"],
			["ฉันเคยตั้งจุดปฐมพยาบาลที่ทางแยก","คนบาดเจ็บมากันจนเตียงเต็ม","เราเย็บเต็นท์เพิ่มจากผ้าใบรถบรรทุก"]][(id-7)%3]
	if id>=0: return CREW[id]
	return ORIGINS[bio.perk][bio.get("memory",bio.roll%2)]

func menu(w,data):
	saved = data
	choosing = true
	w.hud.queue_redraw()

func start(w):
	choosing = true
	picker.seed = w.run_seed+17389
	candidates = [candidates[0]]
	show_person(w,candidates[0])

func scout_rect(w):
	return Rect2(w.hud.size*.5+Vector2(-174,-270),Vector2(344,67))

func scout(w):
	var b=candidates[0].duplicate()
	b.merge({"name":"กฤต","face":6,"height":w.tailor.cast.SHAPE[6][0],"job":4,"perk":4,"keen":0,"weak":3,"coat":"464631","look":1,"scout77":true},true)
	show_person(w,b,false)
	if w.fitting.views.is_empty(): w.fitting.prepare(w,b,0,true)

func styling_rect(w,j):
	return Rect2(w.hud.size*.5+Vector2(-539+109*j,118),Vector2(103,61))

func styling(w,j):
	if j>=2 and w.fitting.views.is_empty(): w.fitting.prepare(w,candidates[0],0,true)
	if j==4:
		w.fitting.open_stage(w)
		w.hud.queue_redraw()
		return
	var b = candidates[0]
	if j<2: b.erase("scout77")
	if j==0:
		var others = w.people.slice(1).map(func(g):return g.face)
		for step in w.tailor.cast.SKIN.size():
			b.face = (b.face+1)%w.tailor.cast.SKIN.size()
			if b.face not in others: break
		b.height = w.tailor.cast.SHAPE[b.face][0]
	elif j==1:
		b.look = (b.look+1)%4
		b.coat = w.COATS[(w.COATS.find(b.coat)+1)%w.COATS.size()]
	else:
		w.fitting.turn_view(1 if j==2 else 0)
		w.hud.queue_redraw()
		return
	show_person(w,b,false)

func show_person(w,bio,new_roll=true):
	if new_roll: rolls += 1
	candidates[0] = bio
	var preview=not w.fitting.views.is_empty()
	w.fitting.clear()
	if preview: w.fitting.prepare(w,bio,0,true)
	w.hud.queue_redraw()

func reroll(w):
	var old = candidates[0]
	var cast = w.tailor.cast
	var pool = range(cast.SKIN.size())
	var coats = w.COATS.duplicate()
	pool.erase(old.face)
	coats.erase(old.coat)
	for other in w.people.slice(1):
		pool.erase(other.face)
		coats.erase(other.coat)
	var n = w.choose_unused(pool,picker)
	var names = cast.NAMES[int(n in cast.WOMEN)].duplicate()
	for other in w.people.slice(1): names.erase(other.name)
	names.erase(old.name)
	var perk = (old.perk+picker.randi_range(1,5))%6
	var roll = picker.randi_range(0,996)
	var bio = old.duplicate()
	bio.erase("scout77")
	bio.merge({"name":w.choose_unused(names,picker),"face":n,"height":cast.SHAPE[n][0],
		"look":picker.randi_range(0,3),"coat":w.choose_unused(coats,picker),"perk":perk,
		"job":[5,4,1,2,3,0][perk],"roll":roll,"keen":roll%5,"weak":(roll%5+picker.randi_range(1,4))%5,
		"memory":picker.randi_range(0,1)},true)
	show_person(w,bio)

func choose(w,i):
	if not choosing or not saved.is_empty() or i!=0: return
	choice = 0
	w.people[0] = candidates[0]
	choosing = false
	confirm = false
	w.fitting.clear()
	w.request_game([])
	w.hud.queue_redraw()

func rect(w,i):
	if not saved.is_empty() or confirm:
		return Rect2(w.hud.size/2+Vector2(-390+402*i,95),Vector2(378,78))
	return Rect2(w.hud.size/2+Vector2(-548+561*i,210),Vector2(535,76))

func back_rect(w):
	return Rect2(w.hud.size/2+Vector2(364,-315),Vector2(184,53))

func action(w,i,label,primary):
	var r = rect(w,i)
	UI.keycap(w.hud,w.ui_font,r,label,primary)

func dossier(w):
	var p = w.hud.size/2
	var ui = w.hud
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),INK)
	for j in 48:
		ui.draw_rect(Rect2(0,ui.size.y*j/48.,ui.size.x,ui.size.y/48.+1),Color("1b3133").lerp(INK,j/47.))
	if not saved.is_empty() or confirm:
		ui.draw_rect(Rect2(p+Vector2(-416,-219),Vector2(832,422)),Color("0f1d20"))
		ui.draw_rect(Rect2(p+Vector2(-416,-219),Vector2(832,4)),AMBER)
		text(w,p+Vector2(-380,-156),"LAST FRONTIER     /     บันทึกการเดินทาง",20,AMBER)
		if confirm:
			text(w,p+Vector2(-380,-71),"เริ่มใหม่กับ "+candidates[0].name+"?",37)
			text(w,p+Vector2(-380,-12),"เมื่อยืนยันแล้ว เกมนี้จะเขียนทับเซฟเดิม",24,Color("ffa89a"))
			text(w,p+Vector2(-380,39),"หากยังไม่พร้อม กดกลับไปสุ่มหรือเลือกเล่นเซฟเดิมได้",20,SLATE)
			action(w,0,"กลับไปเลือก",false)
			action(w,1,"ยืนยันเริ่มใหม่",true)
		else:
			var data = saved[24]
			var name_tag = "ผู้รอดชีวิต"
			var x = -380
			if data.size()>19:
				var bio = data[19]
				name_tag = bio.name
				w.tailor.cast.picture(ui,bio.face,Rect2(p+Vector2(-390,-125),Vector2(188,188)))
				x = -169
			text(w,p+Vector2(x,-62),name_tag,38)
			text(w,p+Vector2(x,-9),"วันที่ %d • %02d:%02d • ชีวิต %d • ทีม %d คน"%[data[23].get("defenses",[1])[0] if data.size()>23 and data[23].get("defenses",[]).size()>0 else 1,int(saved[9]/10),int(saved[9]*6)%60,int(saved[2]),1+saved[18].filter(func(g):return g.size()>8 and g[8]).size()],22,MINT)
			text(w,p+Vector2(x,38),"ยังไม่มีฐานที่มั่น" if saved[20]==w.HOME else "ตั้งฐานที่มั่นแล้ว",20,SLATE)
			action(w,0,"เล่นต่อ  [Enter]",true)
			action(w,1,"เริ่มเกมใหม่  [N]",false)
		return
	var bio = candidates[0]
	text(w,p+Vector2(-548,-277),"เลือกผู้รอดชีวิต",34,UI.CREAM)
	if replace_save: w.chip(back_rect(w),"กลับหน้าแรก")
	text(w,p+Vector2(-548,-210),"ช่อง %02d    /    วันที่ 1"%(w.slot_id+1),21,UI.MINT)
	UI.box(ui,Rect2(p+Vector2(-553,-190),Vector2(1106,384)),UI.PANEL,10.)
	var a=p+Vector2(-536,-174)
	w.chip(scout_rect(w),"กฤต  •  อดีตทหาร  3D")
	if bio.get("scout77",false):
		text(w,a+Vector2(14,70),"กฤต   /   อายุ 38 ปี",26,UI.GOLD)
		for i in 3: chat.fit(w,a+Vector2(14,119+41*i),story(bio)[i],316,18,UI.CREAM)
	else: w.tailor.cast.picture(ui,bio.face,Rect2(a,Vector2(348,282)))
	if w.fitting.views.is_empty():
		var origin=a+Vector2(359,0)
		ui.draw_rect(Rect2(origin,Vector2(175,282)),Color("192f32"))
		text(w,origin+Vector2(0,54),"สีเสื้อ",19,SLATE,175,HORIZONTAL_ALIGNMENT_CENTER)
		var coat=Color(bio.coat)
		ui.draw_colored_polygon(PackedVector2Array([origin+Vector2(15,107),origin+Vector2(58,81),origin+Vector2(87,102),origin+Vector2(117,81),origin+Vector2(160,107),origin+Vector2(143,144),origin+Vector2(129,135),origin+Vector2(129,216),origin+Vector2(46,216),origin+Vector2(46,135),origin+Vector2(32,144)]),coat)
		ui.draw_line(origin+Vector2(87,102),origin+Vector2(87,215),coat.lightened(.32),2.)
		text(w,origin+Vector2(0,268),"ชุดเริ่มต้น",20,MINT,175,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		w.fitting.paint(w,bio,Rect2(a+Vector2(359,0),Vector2(175,282)))
	for j in 5: w.chip(styling_rect(w,j),["ใบหน้า","ชุด","หมุน","ซูม","ดู 3D"][j])
	a.x+=572
	chat.fit(w,a+Vector2(0,46),bio.name,481,38,UI.CREAM)
	chat.fit(w,a+Vector2(0,90),("อดีตทหารลาดตระเวน" if bio.get("scout77",false) else VOCATIONS[bio.perk])+"   •   "+w.skills.profession(bio),481,22,UI.GOLD)
	ui.draw_line(a+Vector2(0,117),a+Vector2(484,117),Color("385057"))
	text(w,a+Vector2(0,161),"ความถนัด",19,UI.PALE)
	chat.fit(w,a+Vector2(0,202),"   •   ".join(w.HERO_TALENTS[bio.perk]),482,23,UI.MINT)
	var lead=[2,1,3,4,0,2][bio.perk]
	chat.fit(w,a+Vector2(0,245),w.skills.TITLES[lead]+"  2 / 7     •     "+w.instincts.name_of(bio)+"     •     "+w.skills.disposition(bio),481,20,UI.CREAM)
	ui.draw_line(a+Vector2(0,276),a+Vector2(484,276),Color("385057"))
	chat.fit(w,a+Vector2(0,327),"เริ่มคนเดียวในจุดสุ่ม • ค้นเสบียงแล้วหาที่ตั้งฐาน",483,19,UI.PALE)
	action(w,0,"สุ่มคนใหม่",false)
	action(w,1,"ออกเดินทาง",true)

func button(w,i):
	return Rect2(Vector2(w.hud.size.x-446,w.hud.size.y*.5-180+i*72),Vector2(400,63))

func text(w,p,s,size,color=Color.WHITE,width=640,align=HORIZONTAL_ALIGNMENT_LEFT):
	w.hud.draw_string(w.ui_font,p,s,align,width,size,color)

func draw(w):
	var canvas = w.hud
	if choosing:
		dossier(w)
		return
	var g = talking
	var column = button(w,0).position
	var left = Vector2(44,canvas.size.y-179)
	# Keep the scene visible. The dark gradient is confined to the choices
	# and the lower subtitle band, leaving the speaker's face unobstructed.
	for i in 40:
		var tone = Color(.02,.048,.057,.91*(1.-float(i)/40))
		canvas.draw_rect(Rect2(column.x-24-i*6,0,6,canvas.size.y),tone)
		canvas.draw_rect(Rect2(0,canvas.size.y-190-i*2,column.x-264,2),tone)
	canvas.draw_rect(Rect2(column.x-24,0,470,canvas.size.y),Color("060e12e9"))
	canvas.draw_rect(Rect2(0,canvas.size.y-190,column.x-24,190),Color("060e12e9"))
	canvas.draw_rect(Rect2(0,0,canvas.size.x,18),Color("080e10"))
	canvas.draw_rect(Rect2(0,canvas.size.y-18,canvas.size.x,18),Color("080e10"))
	var status = "คนในชุมชน" if g.joined else "ผู้รอดชีวิตอิสระ"
	if g.has("faction"): status = w.townsfolk.groups[g.faction].name
	var role = (["หัวหน้าค่าย","คนขับรถ","สายตรวจ","ยาม"][g.id]) if g.has("faction") else w.recovery_team.role(w,g.bio,g.id)
	text(w,column+Vector2(0,-96),status+"   /   "+role,20,MINT)
	text(w,column+Vector2(0,-53),g.title,34,Color.WHITE)
	text(w,column+Vector2(0,-19),"ชีวิต %d   •   "%int(g.hp)+w.skills.profession(g.bio)+"   •   "+w.instincts.name_of(g.bio),17,SLATE,399)
	canvas.draw_rect(Rect2(left+Vector2(0,14),Vector2(4,111)),AMBER)
	text(w,left+Vector2(20,36),g.title,22,AMBER)
	chat.fit(w,left+Vector2(20,81),line,column.x-95,24,Color.WHITE)
	chat.fit(w,left+Vector2(20,122),topic,column.x-95,19,MINT)
	chat.draw(w,g,column)

var saved_camera = []
var speaker_pose
var clock = 0.
var key_light

func frame(w,g):
	saved_camera = [w.camera.transform,w.camera.size,w.hero.rotation,w.camera.projection]
	speaker_pose = g.body.rotation
	var dir = g.p.direction_to(w.player)
	if dir.is_zero_approx(): dir = Vector2.DOWN
	w.hero.rotation.y = atan2(dir.x,dir.y)
	g.body.rotation.y = atan2(-dir.x,-dir.y)
	if not g.active:
		w.stride(g.body,0,0)
		w.combat_pose(g.body,false,0)
	var back = dir.rotated(-.72)
	var distance = clampf(g.p.distance_to(w.player)*.8+.54,1.1,2.75)
	# A tight reverse angle is possible even inside a small room.
	while distance>.44 and not w.clear_line(g.p,g.p+back*distance):
		distance -= .12
	var height = g.body.get_node("Head").global_position.y
	var focus = w.pos(g.p,height-.26)
	var cam = w.camera
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.74
	cam.position = focus+w.pos(back*distance,distance*.135)
	cam.look_at(focus)
	cam.position += cam.basis.x*.37
	key_light = OmniLight3D.new()
	w.add_child(key_light)
	key_light.position = focus+w.pos(back*.89,.46)
	key_light.light_color = Color("ffe1bd")
	key_light.light_energy = .89 if w.night() else .55
	key_light.omni_range = 2.4
	clock = 0.
	animate(0.)

func animate(dt):
	clock += dt
	var head = talking.body.get_node("Head")
	head.rotation = Vector3(.025*sin(clock*3.1)+.092*sin(clock*9.)*maxf(0.,1.-clock),.32+.038*sin(clock*1.7),.019*cos(clock*1.35))

func restore_camera(w):
	if saved_camera.is_empty(): return
	w.camera.projection=saved_camera[3]
	w.camera.transform = saved_camera[0]
	w.camera.size = saved_camera[1]
	w.hero.rotation = saved_camera[2]
	talking.body.rotation = speaker_pose
	talking.body.get_node("Head").rotation = Vector3.ZERO
	key_light.queue_free()
	saved_camera.clear()

func actions(w,g):
	if w.relief.deployed(g):
		return ["คุมฝั่งตะวันตก","คุมหน้าประตู","คุมฝั่งตะวันออก","รักษา • ใช้ชุดยา 1 ชุด","คุยกับคนถัดไป" if w.near_people().size()>1 else "รายงานสถานะ","จบบทสนทนา"]
	if g.has("faction"): return w.townsfolk.options(w,w.townsfolk.groups[g.faction])
	if w.rescue.special(g): return w.rescue.actions(w,g)
	if not g.joined:
		return ["ชวนเข้าทีม","ถามเรื่องที่เกิดขึ้น","ให้ยา 1 ชุด" if g.need=="med" else "แบ่งอาหาร 1 มื้อ" if g.need=="food" else "ถามเรื่องความปลอดภัย","ช่วยปักหมุดที่มั่นใกล้สุด","ทำความรู้จักกัน","แยกย้าย"]
	return ["แยกกันตรงนี้ • กลับฐาน" if g.order=="follow" and w.camp!=w.HOME else "ไปกับฉันต่อ" if g.order=="follow" else "ออกเดินทางไปด้วยกันไหม?","รอฉันอยู่ตรงนี้","ช่วยออกหาเสบียงหน่อย","กลับไปเข้าเวรยามที่ฐาน" if g.order=="follow" and w.camp!=w.HOME else "กลับไปทำงานที่ฐาน","ดูแลเพื่อนและถามประวัติ","ไว้คุยกันใหม่"]

func open(w,g):
	if g==null: return
	restore_camera(w)
	talking = g
	chat.reset()
	frame(w,g)
	w.shooting = false
	w.fingers.clear()
	w.aim_time = 0
	w.combat_pose(w.hero,false,0)
	if g.has("faction"):
		if w.relief.deployed(g): w.relief.greet(w,g)
		else: w.townsfolk.greeting(w,g)
		w.hud.queue_redraw()
		return
	if w.rescue.special(g):
		w.rescue.greet(w,g)
		w.hud.queue_redraw()
		return
	line = "จะให้ฉันไปไหนต่อ?" if g.joined else ["หยุดก่อน คุณมาคนเดียวเหรอ?","เบาเสียงหน่อย แถวนี้มีพวกมันอยู่","ฉันไม่ได้กินอะไรมาตั้งแต่เมื่อวาน","คุณพอจะรู้ทางไปคลินิกไหม?","ฉันเก็บของที่น่าจะมีประโยชน์มาได้","ระหว่างทางฉันโดนเล่นงานเข้า","เดี๋ยวก่อน คุณได้ยินเสียงวิทยุนั่นไหม?"][g.id%7]
	topic = request(g)
	chat.greeting(w,g)
	w.hud.queue_redraw()

func request(g):
	match g.need:
		"med": return "ฉันบาดเจ็บ ขอชุดปฐมพยาบาลสักชุดได้ไหม?"
		"food": return "ขออาหารสักมื้อก่อนเดินทางต่อได้ไหม?"
		_: return "ถ้าคุณกำลังหาคนไปด้วย ฉันพอช่วยได้" if not g.joined else "ตอนนี้ • "+g.task

func close(w):
	restore_camera(w)
	talking = null
	w.fitting.clear()
	w.fingers.clear()
	w.shooting = false
	w.hud.queue_redraw()

func directions(w):
	var site=w.closest_shelter()
	line="ที่มั่นใกล้สุดอยู่ที่ "+w.shelters[site]+"  ราว %d ม."%roundi(site.distance_to(w.player))
	w.tenure.focus=site
	w.city.target=null
	topic="ปักหมุดให้แล้ว • ตามลูกศรไปที่มั่นหรือเปิดแผนที่ [M]"

func answer(w,i):
	clock = 0.
	var g = talking
	if chat.details:
		chat.reply(w,g,i)
		return
	if g.has("faction"):
		if w.relief.deployed(g): w.relief.answer(w,g,i)
		else: w.townsfolk.answer(w,g,i)
		return
	if i==5:
		close(w)
		return
	if i==4:
		if not w.rescue.special(g):
			chat.details=true
			chat.focus=0
			chat.stats(w,g)
		else:
			var others=w.near_people()
			if others.size()>1: open(w,others[(others.find(g)+1)%others.size()])
			else: chat.stats(w,g)
	elif w.rescue.special(g) and i!=1:
		w.rescue.answer(w,g,i)
		return
	elif g.joined:
		if w.recovery_team.infected(g.bio) and i!=3 and (w.camp!=w.HOME or i!=1):
			line="ฉันยังติดเชื้ออยู่ ต้องพักรักษาก่อน"
			topic="สั่งกลับฐาน หรือให้รอในที่ปลอดภัยถ้ายังไม่มีฐาน"
		elif i==3 and w.camp==w.HOME:
			line = "เรายังไม่มีที่มั่น"
			topic = "ตรวจพื้นที่ กำจัดซอมบี้ แล้วยึดฐานที่โต๊ะแผนที่ก่อน"
		else:
			if i==3 and g.order=="follow": g.life.preference=8
			if i==0 and g.order=="follow" and w.camp!=w.HOME: i=3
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
		var tale = story(g.bio,g.id)
		line = tale[0]
		topic = tale[1]+"  •  "+tale[2]
	elif i==2 and g.need=="":
		chat.scan(w,g)
	elif i==2:
		var medical = g.need=="med"
		if (w.kits if medical else w.meals)<1:
			line = "ในกระเป๋าคุณไม่มี"+("ชุดปฐมพยาบาล" if medical else "อาหาร")
			topic = "ลองค้นตู้ยาหรือตู้เย็นในอาคารใกล้ ๆ"
		else:
			if medical:
				w.kits -= 1
				if w.people[0].job==2: w.skills.work(w,0,2)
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
		directions(w)
	w.hud.queue_redraw()

func input(w,e):
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if choosing:
		var first = tap and rect(w,0).has_point(e.position)
		var second = tap and rect(w,1).has_point(e.position)
		var enter = key in [KEY_ENTER,KEY_KP_ENTER,KEY_1]
		if not saved.is_empty():
			if first or second or enter or key==KEY_N:
				replace_save = second or key==KEY_N
				var data = saved
				saved = []
				choosing = false
				w.prepare_world([] if replace_save else data)
		elif confirm:
			if first or key==KEY_ESCAPE: confirm = false
			elif second or key in [KEY_ENTER,KEY_KP_ENTER]: choose(w,0)
		elif replace_save and (key==KEY_ESCAPE or tap and back_rect(w).has_point(e.position)):
			w.get_tree().reload_current_scene()
			return true
		elif key==KEY_K or tap and scout_rect(w).has_point(e.position): scout(w)
		elif key==KEY_X or tap and Rect2(w.hud.size*.5+Vector2(-177,-174),Vector2(175,282)).has_point(e.position): styling(w,4)
		elif key in [KEY_F,KEY_D,KEY_T,KEY_Z]: styling(w,[KEY_F,KEY_D,KEY_T,KEY_Z].find(key))
		elif tap and styling_rect(w,0).merge(styling_rect(w,4)).has_point(e.position):
			for j in 5:
				if styling_rect(w,j).has_point(e.position): styling(w,j)
		elif first or key==KEY_R: reroll(w)
		elif second or enter:
			if replace_save: confirm = true
			else: choose(w,0)
		w.hud.queue_redraw()
		return true
	if talking!=null:
		chat.handle(w,e,key,tap)
		return true
	return false
