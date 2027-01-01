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

func button(i):
	var mid=panel.size*.5
	if page=="main": return Rect2(mid+Vector2(-538,-42+86*i),Vector2(507,72))
	if page=="replace": return Rect2(mid+Vector2(-485+302*i,45),Vector2(281,72))
	return Rect2(mid+Vector2(-514,-196+78*i),Vector2(665,66))

func row(i,s,focus=false,enabled=true):
	var r=button(i)
	var color=INK if focus else MINT if enabled else Color("809795")
	panel.draw_rect(r,GOLD if focus else Color("1e3b40") if enabled else Color("15282c"))
	panel.draw_rect(r,GOLD if focus else MINT if enabled else Color("304045"),false,1.5)
	words(r.position+Vector2(23,r.size.y*.5+9),s,26 if page=="main" else 22,color,r.size.x-68)
	if enabled: words(r.end-Vector2(42,r.size.y*.5-8),">",23,color,34)

func menu():
	var mid=panel.size*.5
	var left=mid+Vector2(-538,-254)
	if page=="main":
		words(left,"NORTHWAVE    /    0.55.0",19,MINT)
		words(left+Vector2(0,92),"LAST FRONTIER",64,Color("f6e9cf"),680)
		panel.draw_rect(Rect2(left+Vector2(0,118),Vector2(97,5)),GOLD)
		words(left+Vector2(0,169),"เกาะคลื่นเหนือ    /    เอาชีวิตรอดอิสระ",23,PALE)
		for i in 3: row(i,["เริ่มเกมใหม่","เล่นเกมต่อ","ตั้งค่า"][i],i==0)
	elif page=="replace":
		panel.draw_rect(Rect2(mid+Vector2(-514,-173),Vector2(665,331)),INK)
		words(mid+Vector2(-485,-104),"ใช้ช่อง %02d เริ่มเกมใหม่?"%(chosen+1),32,GOLD)
		words(mid+Vector2(-485,-48),slots[chosen][2],22,MINT)
		words(mid+Vector2(-485,1),"เซฟเดิมในช่องนี้จะถูกแทนที่เมื่อเริ่มเล่น",20,PALE)
		row(0,"ยกเลิก")
		row(1,"ใช้ช่องนี้",true)
	else:
		words(mid+Vector2(-514,-241),{"fresh":"เริ่มเกมใหม่  /  เลือกช่องบันทึก","continue":"เล่นเกมต่อ  /  เลือกเซฟ","settings":"ตั้งค่า"}[page],31,GOLD,740)
		if page=="settings":
			var labels=["มุมกล้องเริ่มต้น     "+("ข้ามไหล่" if shoulder_start else "มุมสูง"),"กราฟิก     "+["ประหยัดพลังงาน  24 FPS","กลาง  30 FPS","สูง  40 FPS","สูงสุด  60 FPS"][detail],"เสียงรวม     %d%%"%volume,"คำบรรยายเสียง     "+("เปิด" if captions else "ปิด"),"ไฟฉายเริ่มต้น     "+("เปิด" if torch_on else "ปิด")]
			for i in 5: row(i,labels[i])
		else:
			for i in SLOT_COUNT:
				var slot=slots[i]
				row(i,"%02d     %s"%[i+1,slot[2]],false,page=="fresh" or slot[1])
		row(5,"กลับหน้าหลัก")
		if page=="fresh": words(mid+Vector2(-514,307),"นำเข้าเซฟเดิมได้ในหน้าเลือกตัวละคร",18,PALE)
	if problem!="":
		panel.draw_rect(Rect2(mid+Vector2(-550,209),Vector2(1100,125)),INK)
		for i in 3: words(mid+Vector2(-536,242+33*i),problem.substr(78*i,78),17,GOLD,1070)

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
	var sun=mid+Vector2(335,-79)
	for i in range(6,0,-1):
		panel.draw_circle(sun,125.+i*26.,Color(.93,.52,.22,.024))
	panel.draw_circle(sun,133.,Color("f0ac60"))
	for j in 3:
		for i in 18:
			var x=mid.x-56+46*i
			var y=mid.y+108+j*72.-absf(sin(7.6*i+j*.75))*136.
			var col=[Color("435556"),Color("253e42"),Color("162d34")][j]
			panel.draw_rect(Rect2(x,y,48,panel.size.y-y),col)
			for k in 4:
				if (i+k*3+j)%5==0: panel.draw_rect(Rect2(x+9,y+18+k*14,6,5),Color("edb266"))
	for side in [-1,1]:
		var top=mid+Vector2(315,-199)
		var base=mid+Vector2(315+side*68,252)
		panel.draw_line(top,base,INK,6,true)
		for k in 10:
			var a=top.lerp(base,k*.1)
			var b=top.lerp(mid+Vector2(315-side*68,252),(k+1)*.1)
			panel.draw_line(a,b,INK,3,true)
		panel.draw_line(top,top+Vector2(0,-44),INK,5)
		panel.draw_circle(top+Vector2(0,-44),6,Color("fe7555"))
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
			if page=="main": visit(["fresh","continue","settings"][i])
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
	problem="LF53 "+stage+"   "+(detail if detail!="" else "โหลดเกมไม่ได้ โปรดเก็บรหัสนี้ไว้")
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
