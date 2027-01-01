extends Node

# The launcher stays visible until the 3D campaign draws its menu.
var panel
var face
var state="menu"
var report
var world
var shoulder_start=true
var page="main"
var chosen=0
var resume=false
var slots=[]
var detail=1
var volume=90
var captions=true
var torch_on=true
var visual=ConfigFile.new()
var sound=ConfigFile.new()
const VISUAL="user://visual.cfg"
const SOUND="user://sound36.cfg"
const SLOT_COUNT=5
var problem=""
var stage=""
var until=0
var ticks=0
const GOLD=Color("ffbf67")
const MINT=Color("93e7c3")
const PALE=Color("bdd4d0")
const INK=Color("102326")

func _ready():
	if OS.has_feature("android"): Engine.max_fps=30
	visual.load(VISUAL)
	sound.load(SOUND)
	shoulder_start=visual.get_value("display","shoulder",true)==true
	detail=clampi(int(visual.get_value("display","detail",1 if OS.has_feature("android") else 2)),0,3)
	torch_on=visual.get_value("display","lamp",true)==true
	volume=clampi(int(sound.get_value("sound","0",90)),0,100)
	captions=sound.get_value("sound","captions",true)==true
	panel=$Front/Panel
	face=ThemeDB.fallback_font
	logo_font.base_font=face
	logo_font.variation_embolden=.8
	logo_font.spacing_glyph=-2
	var modified=-1
	for i in SLOT_COUNT:
		slots.append(inspect_slot(i))
		if slots[i][1] and FileAccess.get_modified_time(path_for(i))>modified:
			modified=FileAccess.get_modified_time(path_for(i))
			latest=i
	panel.draw.connect(paint)
	panel.resized.connect(panel.queue_redraw)
	$Front/Panel/Loading.hide()
	panel.queue_redraw()
	call_deferred("fonts")

func fonts():
	var font_script=load("res://thai.gd")
	if font_script!=null and font_script.can_instantiate():
		var f=font_script.make()
		if f!=null: face=f
	panel.queue_redraw()

func words(p,s,n,color,width=600,align=HORIZONTAL_ALIGNMENT_LEFT):
	panel.draw_string(face,p,s,align,width,n,color)

func path_for(i):
	return "user://island13.save" if i==0 else "user://island13_%d.save"%(i+1)

func inspect_slot(i):
	var path=path_for(i)
	if not FileAccess.file_exists(path): return [false,false,"ช่องว่าง"]
	var bad=[true,false,"อ่านเซฟไม่ได้"]
	var f=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>2097152: return bad
	var d=f.get_var(false)
	if not d is Array or d.size()!=26 or d[0]!=13 or not d[24] is Array or d[24].size()<23: return bad
	if not d[24][19] is Dictionary or not d[24][19].get("name") is String: return bad
	var day=1
	if d[24].size()==24 and d[24][23] is Dictionary:
		var record=d[24][23].get("defenses",[])
		if record is Array and record.size()>0 and record[0] is int: day=record[0]
	return [true,true,"%s    •    วันที่ %d    •    ชีวิต %s"%[d[24][19].name.left(16),day,str(d[2])]]

func visit(next):
	page=next
	problem=""
	if page in ["fresh","continue"]:
		slots.clear()
		for i in SLOT_COUNT: slots.append(inspect_slot(i))
	panel.queue_redraw()

func back():
	visit("fresh" if page=="replace" else "main")

const UI=preload("res://interface.gd")
var landscape=preload("res://skyline56.gd").new()
var latest=-1
var logo_font=FontVariation.new()

func button(i):
	var p=panel.size*.5
	if page=="main":
		var rank=(1-i if i<2 and latest>=0 else i)
		return Rect2(p+Vector2(-546,-5+84*rank),Vector2(420,68))
	if page=="replace": return Rect2(p+Vector2(-515+276*i,43),Vector2(262,70))
	return Rect2(p+Vector2(-516,-197+80*i),Vector2(550,66))

func row(i,s,focus=false,enabled=true):
	var r=button(i)
	var c=UI.INK if focus else UI.CREAM if enabled else Color("80989e")
	UI.box(panel,r,UI.GOLD if focus else UI.TILE if enabled else Color("162930"))
	var left=20
	if page=="main":
		UI.icon(panel,r.position+Vector2(36,34),7+i,c)
		left=73
	if enabled: UI.icon(panel,r.end-Vector2(30,33),10,c,.8)
	UI.label(panel,face,Rect2(r.position+Vector2(left,0),r.size-Vector2(left+50,0)),s,25 if page=="main" else 21,c,HORIZONTAL_ALIGNMENT_LEFT)

func menu():
	var p=panel.size*.5
	var a=p+Vector2(-546,-260)
	if page=="main":
		UI.icon(panel,a+Vector2(18,0),11,UI.GOLD,1.2)
		words(a+Vector2(55,7),"N O R T H W A V E",18,UI.MINT)
		panel.draw_string(logo_font,a+Vector2(-5,101),"LAST",HORIZONTAL_ALIGNMENT_LEFT,-1,93,UI.CREAM)
		panel.draw_string(logo_font,a+Vector2(-4,181),"FRONTIER",HORIZONTAL_ALIGNMENT_LEFT,-1,80,UI.GOLD)
		words(a+Vector2(1,225),"เกาะคลื่นเหนือ   /   เอาชีวิตรอด",22,UI.PALE)
		for i in 3: row(i,["เริ่มเกมใหม่","เล่นต่อ" if latest>=0 else "ยังไม่มีเซฟ","ตั้งค่า"][i],i==(1 if latest>=0 else 0),i!=1 or latest>=0)
		words(p+Vector2(-544,292),"0.56.0",18,UI.PALE)
		if latest>=0: words(p+Vector2(-445,292),slots[latest][2],17,UI.MINT,414)
	elif page=="replace":
		UI.box(panel,Rect2(p+Vector2(-546,-190),Vector2(614,350)),UI.PANEL)
		words(p+Vector2(-515,-112),"เริ่มใหม่ในช่อง %02d?"%(chosen+1),33,UI.GOLD)
		words(p+Vector2(-515,-53),slots[chosen][2],22,UI.CREAM)
		words(p+Vector2(-515,0),"เมื่อเริ่มเล่น เซฟเดิมในช่องนี้จะถูกแทนที่",21,UI.CORAL)
		row(0,"ยกเลิก")
		row(1,"ใช้ช่องนี้",true)
	else:
		UI.box(panel,Rect2(p+Vector2(-550,-311),Vector2(617,621)),UI.PANEL)
		words(p+Vector2(-515,-243),{"fresh":"เริ่มเกมใหม่","continue":"เล่นต่อ","settings":"ตั้งค่า"}[page],36,UI.CREAM)
		if page=="settings":
			var vals=["ข้ามไหล่" if shoulder_start else "มุมสูง",["ประหยัด  24 FPS","กลาง  30 FPS","สูง  40 FPS","สูงสุด  60 FPS"][detail],"%d%%"%volume,"เปิด" if captions else "ปิด","เปิด" if torch_on else "ปิด"]
			for i in 5:
				row(i,["มุมกล้อง","กราฟิก","ระดับเสียง","คำบรรยายเสียง","ไฟฉายเริ่มต้น"][i])
				UI.label(panel,face,Rect2(button(i).position+Vector2(254,0),Vector2(243,66)),vals[i],21,UI.MINT,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			words(p+Vector2(-250,-245),"เลือกช่องบันทึก",20,UI.PALE,270,HORIZONTAL_ALIGNMENT_RIGHT)
			for i in SLOT_COUNT:
				var slot=slots[i]
				row(i,"%02d    %s"%[i+1,slot[2]],page=="continue" and latest==i,page=="fresh" or slot[1])
		row(5,"กลับหน้าหลัก")
		if page=="fresh": words(p+Vector2(-514,344),"นำเข้าเซฟเดิมได้ในหน้าเลือกผู้รอดชีวิต",18,UI.PALE)
	if problem!="":
		panel.draw_rect(Rect2(p+Vector2(-550,209),Vector2(1100,125)),INK)
		for i in 3: words(p+Vector2(-536,242+33*i),problem.substr(78*i,78),17,GOLD,1070)

func configure(i):
	match i:
		0: shoulder_start=not shoulder_start
		1: detail=(detail+1)%4
		2: volume=(volume+10)%110
		3: captions=not captions
		4: torch_on=not torch_on
	visual.set_value("display","shoulder",shoulder_start)
	visual.set_value("display","detail",detail)
	visual.set_value("display","lamp",torch_on)
	sound.set_value("sound","0",volume)
	sound.set_value("sound","captions",captions)
	if visual.save(VISUAL)!=OK or sound.save(SOUND)!=OK: problem="บันทึกการตั้งค่าไม่ได้"
	panel.queue_redraw()

func paint():
	var mid=panel.size*.5
	landscape.draw(panel)
	if state=="menu": menu()
	else:
		words(mid+Vector2(-538,-65),"LAST FRONTIER",48,PALE)
		words(mid+Vector2(-538,14),"กำลังเปิดเกม   /   "+stage,24,MINT)
		panel.draw_rect(Rect2(mid+Vector2(-538,53),Vector2(480,6)),Color("315056"))
		panel.draw_rect(Rect2(mid+Vector2(-538,53),Vector2(120+85*mini(ticks,4),6)),GOLD)

func _input(e):
	if state!="menu": return
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if key==KEY_ESCAPE and page!="main":
		back()
		return
	var total=3 if page=="main" else 2 if page=="replace" else 6
	for i in total:
		if (tap and button(i).has_point(e.position)) or key==KEY_1+i or (i==0 and key==KEY_ENTER):
			get_viewport().set_input_as_handled()
			if page=="main":
				if i!=1 or latest>=0: visit(["fresh","continue","settings"][i])
			elif i==5 or (page=="replace" and i==0): back()
			elif page=="settings": configure(i)
			elif page=="replace": launch(false)
			else:
				chosen=i
				if page=="continue":
					if slots[i][1]: launch(true)
				elif slots[i][0]: visit("replace")
				else: launch(false)
			return

func launch(continuing):
	if state!="menu": return
	resume=continuing
	problem=""
	stage="A1"
	ticks=0
	state="starting"
	panel.queue_redraw()

func end_log():
	if report!=null:
		OS.remove_logger(report)
		report=null

func fail():
	var detail=report.read_first() if report!=null else ""
	problem="LF56 "+stage+"   "+(detail if detail!="" else "โหลดเกมไม่ได้ โปรดเก็บรหัสนี้ไว้")
	end_log()
	if is_instance_valid(world):
		world.process_mode=Node.PROCESS_MODE_DISABLED
		world.queue_free()
	world=null
	page="main"
	state="menu"
	$Front.show()
	panel.queue_redraw()

func _process(_dt):
	if state=="starting":
		ticks+=1
		if ticks<3: return
		state="checking"
		until=Time.get_ticks_msec()+10000
		var logger_script=load("res://report.gd")
		if logger_script and logger_script.can_instantiate():
			report=logger_script.new()
			OS.add_logger(report)
		var game=load("res://world.gd")
		if game==null or not game.can_instantiate():
			fail()
			return
		stage=stage.left(1)+"2"
		world=game.new()
		if world==null:
			fail()
			return
		world.shoulder=shoulder_start
		world.slot=path_for(chosen)
		world.slot_id=chosen
		world.launch_mode=2 if resume else 1
		add_child(world)
		panel.queue_redraw()
		return
	if state=="checking":
		if not is_instance_valid(world):
			fail()
			return
		if world.component_error!="":
			stage="A2 "+str(world.component_error)
			fail()
			return
		if world.launch_error:
			stage="A"+str(2+world.boot_step)
			fail()
			return
		var ready_now=(world.startup_drawn or world.boot_step>0 or world.game_ready) and world.hud.size.x>0
		if ready_now:
			$Front.hide()
			state="running"
		elif Time.get_ticks_msec()>until: fail()
	elif state=="running" and is_instance_valid(world):
		if world.launch_error:
			stage="A"+str(2+world.boot_step)
			fail()
		elif world.game_ready and report!=null: end_log()

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and state=="menu":
		if page!="main": back()
		else: get_tree().quit()

func _exit_tree():
	end_log()
