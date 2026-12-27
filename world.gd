extends Node3D

const YAW = 0.51
const HOME = Vector2(0,10)
const CELL_ROOMS = [Vector2(-6,6),Vector2(6,-6),Vector2(16,6)]
var player = HOME
var hero
var camera = Camera3D.new()
var grid = AStarGrid2D.new()
var hud = Control.new()
var enemies = []
var boxes = {}
var hp = 100
var cooldown = 0.0
var grace = 0.0
var wave = 6.0
var result = ""
var fingers = {}
var shooting = false
var trace = Vector2.ZERO
var beam = 0.0
var materials = {}

func pos(p,h=0.0):
	return Vector3(p.x,h,p.y)

func block(parent,p,s,color):
	var m = MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = s
	if not materials.has(color):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		materials[color] = mat
	m.material_override = materials[color]
	parent.add_child(m)
	m.position = p
	return m

func actor(p,ally):
	var n = Node3D.new()
	add_child(n)
	n.position = pos(p)
	var jacket = "24736d" if ally else ["7e4031","493930","5b6548","815337"].pick_random()
	var skin = "db9e74" if ally else "a2a07e"
	build_body(n,jacket,skin,ally)
	return n

func spawn(p):
	enemies.append({"body":actor(p,false),"p":p,"hp":2,"delay":0.0,"target":p})

func _ready():
	grid.region = Rect2i(-24,-24,49,49)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-31,-53,0)
	sun.shadow_enabled = true
	sun.light_color = Color("ffdfae")
	sun.light_energy = 1.35
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("293f3e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0e4ff")
	env.ambient_light_energy = .62
	camera.environment = env
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	camera.rotation = Vector3(deg_to_rad(-46),YAW,0)
	var road = block(self,Vector3(0,-.11,0),Vector3(68,.22,68),"404442")
	var asphalt = ShaderMaterial.new()
	asphalt.shader = preload("res://street.gdshader")
	road.material_override = asphalt
	seed(741)
	for x in [-16,-6,6,16]:
		for z in [-6,6]:
			storefront(x,z)
	landscape()
	hero = actor(player,true)
	setup_supplies()
	make_truck()
	setup_district()
	for p in [Vector2(-11,2),Vector2(11,5),Vector2(2,-9),Vector2(-5,11),Vector2(0,0),Vector2(7,-11)]:
		spawn(p)
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	if auto_save: restore()
	apply_light()
	equip(rifle)
	follow()

func follow():
	update_roofs()
	camera.position = pos(player,.32)+camera.basis.z*28

func clear_at(p):
	return abs(p.x)<=24 and abs(p.y)<=24 and not grid.is_point_solid(Vector2i(p.round()))

func move_actor(p,d):
	for step in [Vector2(d.x,0),Vector2(0,d.y)]:
		if clear_at(p+step):
			p += step
	return p

func stick(left):
	for f in fingers.values():
		if f.left == left:
			return (f.at-f.start).limit_length(76)/76
	return Vector2.ZERO

func restart_rect():
	return Rect2(hud.size/2+Vector2(-150,30),Vector2(300,88))

func _input(e):
	if result != "":
		if e.is_action_pressed("ui_accept") or ((e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and restart_rect().has_point(e.position)):
			get_tree().reload_current_scene()
		return
	if handle_ui(e): return
	if e is InputEventScreenTouch:
		if e.pressed:
			fingers[e.index] = {"start":e.position,"at":e.position,"left":e.position.x<hud.size.x/2}
		else:
			fingers.erase(e.index)
	if e is InputEventScreenDrag and fingers.has(e.index):
		fingers[e.index].at = e.position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		shooting = e.pressed

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if auto_save and is_node_ready() and result=="": checkpoint()
		fingers.clear()
		shooting = false

func aim_world(v):
	return Vector2(v.x,v.y/0.71934).normalized().rotated(-YAW)

func fire(direction):
	if driving or loading>0: return
	if rounds[int(rifle)]<=0 and reserve[int(rifle)]>0:
		reload_gun()
		return
	var melee = rounds[int(rifle)]==0
	var distance = 1.65 if melee else (14.0 if rifle else 10.0)
	var victim = null
	for enemy in enemies:
		var delta_p = enemy.p-player
		var length_p = delta_p.length()
		if length_p>=distance:
			continue
		if direction!=Vector2.ZERO and (direction.dot(delta_p)<0 or abs(direction.cross(delta_p))>.61):
			continue
		var visible = true
		for i in range(1,ceil(length_p*6)):
			if not clear_at(player.lerp(enemy.p,i/(length_p*6))):
				visible = false
				break
		if visible:
			victim = enemy
			distance = length_p
	if victim:
		direction = player.direction_to(victim.p)
		victim.hp -= 2 if rifle or melee else 1
		if victim.hp<=0:
			victim.body.queue_free()
			enemies.erase(victim)
	elif direction==Vector2.ZERO:
		return
	else:
		for i in range(1,int(distance*6)+1):
			if not clear_at(player+direction*i/6.0):
				distance = i/6.0
				break
	hero.rotation.y = atan2(-direction.x,-direction.y)
	trace = player+direction*distance
	if not melee: rounds[int(rifle)] -= 1
	beam = 0 if melee else .075
	cooldown = .7 if melee else (.36 if rifle else .22)

func _physics_process(dt):
	if pack or map_open: return
	if result!="":
		return
	clock = fmod(clock+dt,240.0)
	apply_light()
	cooldown -= dt
	grace -= dt
	beam -= dt
	wave -= dt
	var walk = stick(true)+Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	walk = walk.rotated(-YAW)
	travel(walk.limit_length(),dt)
	hero.position = pos(player)
	aid(dt)
	follow()
	if walk.length()>.1 and cooldown<0:
		hero.rotation.y = atan2(-walk.x,-walk.y)
	notice_time -= dt
	defend(dt)
	if not driving and boxes.is_empty() and player.distance_to(HOME)<1.5:
		result = "SIGNAL RESTORED"
	if cooldown<=0:
		if shooting:
			fire(aim_world(hud.get_local_mouse_position()-hud.size/2))
		elif Input.is_key_pressed(KEY_SPACE):
			fire(Vector2.ZERO)
		else:
			for f in fingers.values():
				if not f.left:
					var axis = stick(false)
					fire(aim_world(axis) if axis.length()>.2 else Vector2.ZERO)
					break
	if wave<=0 and enemies.size()<26:
		wave = 2.7 if night() else 4.0
		spawn([Vector2(-21,0),Vector2(21,0),Vector2(0,-15),Vector2(0,15)].pick_random())
	for e in enemies:
		var focus = player
		var prey = null
		for g in guards:
			if g.hp>0 and g.body.visible and e.p.distance_to(g.p)<minf(7,e.p.distance_to(focus)):
				focus = g.p
				prey = g
		e.delay -= dt
		if e.delay<=0 or e.p.distance_to(e.target)<.12:
			var path = grid.get_point_path(Vector2i(e.p.round()),Vector2i(focus.round()))
			e.target = path[1] if path.size()>1 else focus
			e.delay = .32
		var axis = e.p.direction_to(e.target)
		if e.p.distance_to(focus)>.82 or not clear_line(e.p,focus):
			e.p = move_actor(e.p,axis*dt*1.85)
			e.body.position = pos(e.p)
			stride(e.body,dt,axis.length())
			e.body.rotation.y = atan2(-axis.x,-axis.y)
		elif prey!=null:
			if prey.hit<=0:
				prey.hp -= 15
				prey.hit = .9
				if prey.hp<=0:
					prey.body.visible = false
					prey.down = 18.0
		elif grace<=0 and result=="":
			hp -= 4 if driving else 10
			grace = .75
			if hp<=0:
				result = "SIGNAL LOST"
	hud.queue_redraw()

	if auto_save:
		save_timer -= dt
		if result!="":
			if FileAccess.file_exists(slot): DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
			auto_save = false
		elif save_timer<=0: checkpoint()

func label_at(p,txt,size,color):
	hud.draw_string_outline(ThemeDB.fallback_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color("101918ab"))
	hud.draw_string(ThemeDB.fallback_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_hud():
	var center = hud.size/2
	var gold = Color("ffd16b")
	var mint = Color("76d4bc")
	var ink = Color("10212aea")
	var target = HOME
	for p in boxes:
		if target==HOME or player.distance_to(p)<player.distance_to(target):
			target = p
		if current_room==null:
			label_at(camera.unproject_position(pos(boxes[p]+Vector2(0,3),2.6))-Vector2(40,0),"POWER",18,gold)
	if current_room==null: label_at(camera.unproject_position(pos(HOME,1.9))-Vector2(34,0),"RELAY",21,mint)
	if boxes.has(target) and current_room!=boxes[target]: target = boxes[target]+Vector2(0,3.3)
	var v = (camera.unproject_position(pos(target))-center).normalized()
	var tip = center+v*102
	var tint = mint if boxes.is_empty() else gold
	hud.draw_colored_polygon(PackedVector2Array([tip,tip-v*23+v.orthogonal()*11,tip-v*23-v.orthogonal()*11]),tint)
	if beam>0:
		hud.draw_line(camera.unproject_position(pos(player,1)),camera.unproject_position(pos(trace,1)),gold,3)
	hud.draw_rect(Rect2(24,22,265,80),ink)
	label_at(Vector2(34,57),"LAST FRONTIER   HP %d"%hp,20,Color.WHITE)
	hud.draw_rect(Rect2(42,73,226,10),Color("354448"))
	hud.draw_rect(Rect2(42,73,2.26*hp,10),mint if grace<.5 else Color.SALMON)
	hud.draw_rect(Rect2(hud.size.x-302,22,278,64),ink)
	label_at(Vector2(hud.size.x-279,63),"RETURN TO RELAY" if boxes.is_empty() else "POWER CELLS   %d / 3"%(3-boxes.size()),24,tint)
	for left in [true,false]:
		var anchor = Vector2(146 if left else hud.size.x-146,hud.size.y-145)
		for f in fingers.values():
			if f.left==left:
				anchor = f.start
				break
		hud.draw_circle(anchor,83,Color("10212a55"))
		hud.draw_arc(anchor,83,0,TAU,64,Color("ffffff99"),3,true)
		hud.draw_circle(anchor+stick(left)*65,33,Color("ffffff45"))
		label_at(anchor+Vector2(-30,7),"MOVE" if left else "FIRE",19,Color.WHITE)
	if result=="":
		draw_supplies()
		draw_extras()
	if result!="":
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),ink)
		hud.draw_string(ThemeDB.fallback_font,center-Vector2(300,24),result,HORIZONTAL_ALIGNMENT_CENTER,600,48,tint)
		hud.draw_rect(restart_rect(),mint)
		label_at(center+Vector2(-74,84),"PLAY AGAIN",26,ink)

const RESCUE = Vector2(-11,-7)
var caches = {}
var kits = 0
var parts = 0
var pack = false
var clinic = false
var medic
var recruited = false
var trail = []
var heal_timer = 0.0

func setup_supplies():
	medic = actor(RESCUE,true)
	for p in [Vector2(-2,11),Vector2(11,-2),Vector2(-11,2)]:
		add_guard(p,["NOK","KAI","MIN"][guards.size()])
	add_guard(RESCUE,"DOC",medic)

func nearby_action():
	if driving: return "EXIT TRUCK"
	var p = nearest_loot()
	if p!=null: return "SEARCH "+caches[p].kind
	if not recruited and medic.visible and player.distance_to(RESCUE)<2:
		return "RESCUE"
	if not clinic and player.distance_to(HOME)<2 and parts>=2:
		return "BUILD CLINIC"
	if player.distance_to(car_pos)<2.2: return "DRIVE"
	return ""

func interact():
	var selected = nearest_loot()
	if not driving and selected!=null:
		search_item(selected)
		return
	match nearby_action():
		"DRIVE","EXIT TRUCK":
			driving = not driving
			if driving: player = car_pos
			sync_car()
		"RESCUE":
			recruited = true
			trail.append(player)
		"BUILD CLINIC":
			parts -= 2
			install_clinic()

func install_clinic():
	clinic = true
	var signpost = block(self,pos(HOME+Vector2(1.4,1),2.45),Vector3(1,.95,.2),"12634c")
	block(signpost,Vector3.ZERO,Vector3(.72,.21,.24),"ffffff")
	block(signpost,Vector3.ZERO,Vector3(.21,.72,.24),"ffffff")

func aid(dt):
	if recruited and not stationed and not driving and medic.visible:
		var here = Vector2(medic.position.x,medic.position.z)
		if trail.is_empty() or trail.back().distance_to(player)>.35:
			trail.append(player)
		if trail.size()>3:
			var aim = here.direction_to(trail.front())
			medic.rotation.y = atan2(-aim.x,-aim.y)
			here = here.move_toward(trail.front(),dt*6)
			medic.position = pos(here)
			if here.distance_to(trail.front())<.05:
				trail.pop_front()
	heal_timer -= dt
	if heal_timer<=0 and hp<100 and (clinic or medic.visible):
		if (clinic or (stationed and medic.visible)) and player.distance_to(HOME)<3:
			hp = min(100,hp+10)
			heal_timer = .6
		elif recruited and medic.visible and not driving and medic.position.distance_to(hero.position)<3:
			hp = min(100,hp+5)
			heal_timer = 3

func use_kit():
	if kits>0 and hp<100:
		hp = min(100,hp+40)
		kits -= 1

func toggle_pack():
	pack = not pack
	save_status = "SAVE"
	shooting = false
	fingers.clear()
	hud.queue_redraw()

func pack_button():
	return Rect2(308,22,175,76)

func use_button():
	return Rect2(hud.size/2+Vector2(-264,83),Vector2(251,77))

func action_button():
	return Rect2(Vector2(hud.size.x/2-200,hud.size.y-112),Vector2(400,82))

func handle_ui(e):
	if extra_input(e): return true
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: equip(false)
			KEY_2: equip(true)
			KEY_TAB, KEY_ESCAPE: toggle_pack()
			KEY_H: use_kit()
			KEY_E:
				if not pack: interact()
		hud.queue_redraw()
	if (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT)) and e.pressed:
		if weapon_button().has_point(e.position):
			equip(not rifle)
			return true
		if pack and save_button().has_point(e.position):
			if auto_save: checkpoint()
			hud.queue_redraw()
			return true
		if pack_button().has_point(e.position):
			toggle_pack()
			return true
		if pack and use_button().has_point(e.position):
			use_kit()
			hud.queue_redraw()
			return true
		if not pack and nearby_action()!="" and action_button().has_point(e.position):
			interact()
			return true
	return pack

func chip(rect,txt):
	hud.draw_rect(rect,Color("101d22db"))
	hud.draw_rect(rect,Color("e7c38066"),false,1.5)
	hud.draw_rect(Rect2(rect.position,Vector2(4,rect.size.y)),Color("e7bd71"))
	hud.draw_string(ThemeDB.fallback_font,rect.position+Vector2(0,rect.size.y/2+8),txt,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,21,Color("f2e3c7"))

func draw_supplies():
	var mint = Color("9affdf")
	draw_people()
	if nearby_action()!="":
		chip(action_button(),"[E]  "+nearby_action())
	if pack:
		var origin = hud.size/2
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("081925b8"))
		hud.draw_rect(Rect2(origin-Vector2(295,205),Vector2(590,410)),Color("142933"))
		var lines = ["LAST FRONTIER    /    PACK","Medkits   %d      Parts   %d      Cells   %d/3"%[kits,parts,3-boxes.size()],"Medic     "+("At base" if stationed else "Following" if recruited else "Find HELP in the northwest"),"Clinic     "+("Online" if clinic else "Build at Relay with 2 parts"),"Rifle equipped [2]" if rifle else ("Pistol [1]   /   Rifle [2]" if unlocked else "Rifle at west depot   /   west of Relay")]
		for i in lines.size():
			label_at(origin+Vector2(-258,-149+i*47),lines[i],22,mint if i==0 else Color.WHITE)
		chip(use_button(),"[H]  HEAL +40" if kits and hp<100 else ("FULL HEALTH" if hp==100 else "NO MEDKITS"))
	var hour = int(clock/10)
	label_at(Vector2(510,65),"%02d:%02d  %s"%[hour,int(clock*6)%60,"NIGHT" if night() else "DAY"],23,Color.WHITE)
	if pack: chip(save_button(),save_status)
	chip(weapon_button(),"RIFLE  [2]" if rifle else "PISTOL  [1]")
	chip(pack_button(),"CLOSE" if pack else "PACK  [TAB]")

const ARMORY = Vector2(-14,4)
var unlocked = false
var rifle = false
var sun
var lamp = OmniLight3D.new()
var clock = 160.0
var auto_save = true
var slot = "user://relay06.save"
var save_timer = 15.0
var save_status = "SAVE"

func weapon_button():
	return Rect2(hud.size.x-270,110,246,72)

func save_button():
	return Rect2(hud.size/2+Vector2(13,83),Vector2(251,77))

func equip(use_rifle):
	if loading>0 or (use_rifle and not unlocked): return
	rifle = use_rifle
	var weapon = hero.get_node("Gun")
	weapon.scale.z = 1.35 if rifle else .52
	weapon.position.z = -.69 if rifle else -.48
	hud.queue_redraw()

func night():
	return clock>=180 or clock<60

func apply_light():
	var daylight = smoothstep(-.24,.24,-cos(clock*TAU/240))
	sun.light_energy = .16+daylight*1.75
	camera.environment.ambient_light_energy = .32+daylight*.3
	camera.environment.ambient_light_color = Color("7998db").lerp(Color("afc5e1"),daylight)
	lamp.light_energy = (1.0-daylight)*3.4

func setup_district():
	hero.add_child(lamp)
	lamp.position.y = 2.4
	lamp.omni_range = 8
	lamp.light_color = Color("ffe8bc")
	for x in [-16,16]:
		spawn(Vector2(x,0))
		spawn(Vector2(x,-11))

func checkpoint():
	var foes = []
	for e in enemies:
		foes.append([e.p,e.hp])
	var state = [6,player,hp,kits,parts,clinic,recruited,medic.position,trail,
		clock,unlocked,rifle,boxes.keys(),caches.keys(),foes,wave,heal_timer,
		[rounds,reserve,car_pos,driving,truck.rotation.y,food,energy,meals,stationed],guards.map(func(g):return [g.p,g.hp,g.down,g.route])]
	save_timer = 15.0
	save_status = "SAVE FAILED"
	var file = FileAccess.open(slot+".tmp",FileAccess.WRITE)
	if not file: return
	file.store_var(state)
	file.flush()
	var error = file.get_error()
	file.close()
	if error==OK and DirAccess.rename_absolute(ProjectSettings.globalize_path(slot+".tmp"),ProjectSettings.globalize_path(slot))==OK:
		save_status = "SAVED"

func restore():
	if not FileAccess.file_exists(slot): return
	var file = FileAccess.open(slot,FileAccess.READ)
	if not file: return
	var state = file.get_var(false)
	if not state is Array or state.size()!=19 or state[0]!=6: return
	player = state[1]
	hero.position = pos(player)
	hp = state[2]
	kits = state[3]
	parts = state[4]
	if state[5]: install_clinic()
	recruited = state[6]
	medic.position = state[7]
	trail = state[8]
	clock = state[9]
	unlocked = state[10]
	rifle = state[11]
	for p in boxes.keys():
		if p not in state[12]:
			boxes.erase(p)
	for p in caches.keys():
		if p not in state[13]:
			open_drawer(p)
			caches.erase(p)
	for e in enemies: e.body.queue_free()
	enemies.clear()
	for foe in state[14]:
		spawn(foe[0])
		enemies.back().hp = foe[1]
	wave = state[15]
	heal_timer = state[16]
	if state.size()==19:
		var more = state[17]
		rounds = more[0]
		reserve = more[1]
		car_pos = more[2]
		driving = more[3]
		truck.rotation.y = more[4]
		food = more[5]
		energy = more[6]
		meals = more[7]
		stationed = more[8]
		truck.position = pos(car_pos)
		hero.visible = not driving
		for i in guards.size():
			var entry = state[18][i]
			var g = guards[i]
			g.p = entry[0]
			g.hp = entry[1]
			g.down = entry[2]
			g.route = entry[3]
			if g.body!=medic: g.body.position = pos(g.p)
			g.body.visible = g.hp>0 and not (g.body==medic and driving and recruited and not stationed)

var rounds = [12,20]
var reserve = [48,40]
var loading = 0.0
var truck = Node3D.new()
var car_pos = Vector2(4,11)
var driving = false
var food = 100.0
var energy = 100.0
var meals = 2
var stationed = false
var map_open = false

func reload_gun():
	var index = int(rifle)
	if not driving and loading<=0 and rounds[index]<[12,20][index] and reserve[index]>0:
		loading = 1.6 if rifle else 1.1

func make_truck():
	add_child(truck)
	truck.position = pos(car_pos)
	truck.rotation.y = -PI/2
	block(truck,Vector3(0,.48,0),Vector3(1.46,.53,2.86),"bd5826")
	block(truck,Vector3(0,1,-.28),Vector3(1.34,.6,1.22),"1e3942")
	block(truck,Vector3(0,1.34,-.28),Vector3(1.43,.13,1.27),"e68a48")
	block(truck,Vector3(0,.78,.89),Vector3(1.18,.1,.94),"343334")
	for side in [-1,1]:
		block(truck,Vector3(side*.52,.56,-1.44),Vector3(.31,.21,.06),"fff3b2")
		block(truck,Vector3(side*.66,.91,.85),Vector3(.12,.33,1.13),"bb5021")
		for z in [-.92,.92]:
			wheel(side*.73,z,.352,.25,"182027")
			wheel(side*.86,z,.178,.04,"aaa295")
	detail_truck()
	block(medic,Vector3(0,1.86,0),Vector3(.12,.05,.37),"ffffff")
	detail_truck()
	block(medic,Vector3(0,1.86,0),Vector3(.37,.05,.12),"ffffff")

func sync_car():
	truck.position = pos(car_pos)
	hero.visible = not driving
	medic.visible = not (driving and recruited and not stationed)
	if recruited and not stationed and not driving and medic.visible:
		trail.clear()
		medic.position = pos(player)
	hero.position = pos(player)

func stride(body,dt,speed):
	var phase = body.get_meta("gait",0.0)+dt*speed*9
	body.set_meta("gait",phase)
	for i in [0,1]:
		var leg = body.get_child(i)
		leg.rotation.x = sin(phase)*speed*(.52 if i==0 else -.52)
		leg.get_child(1).rotation.x = maxf(0,-leg.rotation.x)*.8

func travel(axis,dt):
	if loading>0:
		loading -= dt
		if loading<=0:
			var index = int(rifle)
			var amount = min(reserve[index],[12,20][index]-rounds[index])
			rounds[index] += amount
			reserve[index] -= amount
	food = maxf(0,food-dt*.42)
	if driving:
		if axis.length()>.1:
			truck.rotation.y = atan2(-axis.x,-axis.y)
			for step in [Vector2(axis.x,0),Vector2(0,axis.y)]:
				var dest = player+step*dt*10
				if road_clear(dest): player = dest
		car_pos = player
		truck.position = pos(player)
		if recruited and not stationed: medic.position = pos(player)
	else:
		if axis.length()>.1:
			energy = maxf(0,energy-dt*(2 if food<25 else .9))
		else:
			energy = minf(100,energy+dt*(15 if player.distance_to(HOME)<3 else 6))
		var speed = 5.0 if energy>10 and food>0 else 3.1
		player = move_actor(player,axis*dt*speed)
		stride(hero,dt,axis.length())

func road_clear(point):
	for x in [-1.22,0,1.22]:
		for y in [-1.22,0,1.22]:
			if not clear_at(point+Vector2(x,y)) or room_at(point+Vector2(x,y))!=null: return false
	return true

func eat():
	if meals>0 and food<100:
		meals -= 1
		food = minf(100,food+45)
		energy = minf(100,energy+20)

func assign_medic():
	if not recruited or driving or player.distance_to(HOME)>2.5: return
	stationed = not stationed
	trail.clear()
	medic.position = pos(HOME+Vector2(-1,0) if stationed else player)

func radar_rect():
	return Rect2(24,118,186,186)

func reload_rect():
	return Rect2(hud.size.x-270,194,246,72)

func meal_rect():
	return Rect2(hud.size/2+Vector2(-265,221),Vector2(248,72))

func duty_rect():
	return Rect2(hud.size/2+Vector2(10,221),Vector2(285,72))

func toggle_map():
	map_open = not map_open
	fingers.clear()
	shooting = false
	hud.queue_redraw()

func extra_input(e):
	var tap = (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT)) and e.pressed
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if map_open:
		if tap or key in [KEY_ESCAPE,KEY_M]: toggle_map()
		return true
	if not pack and (key==KEY_M or (tap and radar_rect().has_point(e.position))):
		toggle_map()
		return true
	if pack:
		if key==KEY_F or (tap and meal_rect().has_point(e.position)):
			eat()
			hud.queue_redraw()
			return true
		if key==KEY_B or (tap and duty_rect().has_point(e.position)):
			assign_medic()
			hud.queue_redraw()
			return true
	elif key==KEY_R or (tap and reload_rect().has_point(e.position)):
		reload_gun()
		return true
	return false

func draw_extras():
	var ink = Color("10212aef")
	var mint = Color("87f0cf")
	if pack:
		chip(meal_rect(),"[F]  EAT   x%d"%meals)
		var title = "RESCUE MEDIC" if not recruited else "VISIT BASE ON FOOT"
		if recruited and not driving and player.distance_to(HOME)<=2.5:
			title = "[B]  FOLLOW" if stationed else "[B]  STAFF BASE"
		chip(duty_rect(),title)
		return
	if not driving:
		var index = int(rifle)
		var status = "RELOADING" if loading>0 else "[R]   %d  /  %d"%[rounds[index],reserve[index]]
		chip(reload_rect(),"MELEE" if rounds[index]+reserve[index]==0 else status)
		if current_room==null: label_at(camera.unproject_position(pos(car_pos,1.95))-Vector2(34,0),"TRUCK",20,mint)
	else:
		label_at(hud.size/2+Vector2(-68,85),"DRIVING",22,mint)
	hud.draw_rect(Rect2(24,309,186,64),ink)
	label_at(Vector2(34,334),"FOOD     %d"%food,19,mint if food>25 else Color.SALMON)
	label_at(Vector2(34,359),"ENERGY  %d"%energy,19,mint if energy>10 else Color.SALMON)
	if map_open:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),ink)
		label_at(hud.size/2+Vector2(-545,-215),"DISTRICT 09",31,mint)
		label_at(hud.size/2+Vector2(-545,-166),"Tap to close  /  M",20,Color.WHITE)
		for i in legend.size():
			var line = hud.size/2+Vector2(356,-155+i*54)
			hud.draw_circle(line,7,Color(legend.values()[i]))
			label_at(line+Vector2(19,7),legend.keys()[i],21,Color.WHITE)
	var rect = Rect2(hud.size/2-Vector2(315,315),Vector2(630,630)) if map_open else radar_rect()
	var origin = rect.get_center()
	var scale_px = rect.size.x/52
	hud.draw_rect(rect,Color("142d30"))
	for road in [-20,-11,0,11,20]:
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			var midpoint = origin+axis*road*scale_px
			var span = axis.orthogonal()*25*scale_px
			hud.draw_line(midpoint-span,midpoint+span,Color("385257"),3.7*scale_px)
	for x in [-16,-6,6,16]:
		for z in [-6,6]:
			var room = Rect2(origin+(Vector2(x,z)-Vector2(3,3))*scale_px,Vector2(6,6)*scale_px)
			hud.draw_rect(room,Color("637376"),false,scale_px)
			hud.draw_rect(Rect2(origin+(Vector2(x,z+3)-Vector2(.65,.6))*scale_px,Vector2(1.3,1.2)*scale_px),Color("142d30"))
	for g in guards:
		if g.hp>0: hud.draw_circle(origin+g.p*scale_px,5 if map_open else 3,Color("98ee98"))
	for e in enemies: hud.draw_circle(origin+e.p*scale_px,4 if map_open else 2,Color(legend.Enemy))
	for p in boxes: hud.draw_circle(origin+p*scale_px,8 if map_open else 4,Color(legend.Cell))
	for p in caches:
		if caches[p].room==current_room and not boxes.has(p): hud.draw_circle(origin+p*scale_px,6 if map_open else 3,Color(legend.Gear))
	hud.draw_circle(origin+HOME*scale_px,10 if map_open else 6,Color(legend.Relay))
	hud.draw_circle(origin+car_pos*scale_px,7 if map_open else 4,Color(legend.Truck))
	hud.draw_circle(origin+Vector2(medic.position.x,medic.position.z)*scale_px,6 if map_open else 3,Color(legend.Medic))
	hud.draw_circle(origin+player*scale_px,6 if map_open else 4,Color.WHITE)
	hud.draw_rect(rect,mint,false,2)

const legend = {"You":"ffffff","Relay":"4be396","Cell":"ffcb49","Gear":"73ddea","Truck":"fa9244","Medic":"e7adff","Enemy":"ff6266"}

func oval(parent,p,s,c):
	var obj = block(parent,p,s,c)
	var shape = SphereMesh.new()
	shape.radial_segments = 9
	shape.rings = 4
	shape.radius = .5
	shape.height = 1
	obj.mesh = shape
	obj.scale = s
	return obj

func wheel(x,z,r,w,c):
	var obj = block(truck,Vector3(x,.36,z),Vector3.ONE,c)
	var cyl = CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = w
	cyl.radial_segments = 14
	obj.mesh = cyl
	obj.rotation.z = PI/2

func detail_truck():
	for side in [-1,1]:
		block(truck,Vector3(.63*side,1,-.33),Vector3(.08,.72,.08),"b84922")
		block(truck,Vector3(.77*side,1,-.81),Vector3(.19,.13,.13),"282f31")
		for z in [-.92,.92]:
			block(truck,Vector3(.73*side,.74,z),Vector3(.18,.09,.87),"453734")
		block(truck,Vector3(.54*side,.54,1.45),Vector3(.26,.2,.05),"db3520")
	for i in range(-3,4):
		block(truck,Vector3(i*.1,.53,-1.44),Vector3(.076,.22,.09),"20252a")
		block(truck,Vector3(i*.15,.826,.85),Vector3(.05,.04,1),"5c5041")
	block(truck,Vector3(0,.32,-1.49),Vector3(1.53,.16,.15),"656560")
	block(truck,Vector3(0,.32,1.49),Vector3(1.53,.16,.15),"656560")

var scenery = {}
func prop(p,s,c,rot=Vector3.ZERO,round_shape=false):
	var k = c+str(round_shape)
	if not scenery.has(k):
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if round_shape:
			var shape = SphereMesh.new()
			shape.radial_segments = 7
			shape.rings = 3
			shape.height = 1
			mm.mesh = shape
		else:
			mm.mesh = BoxMesh.new()
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(c)
		mm.mesh.material = mat
		var node = MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)
		scenery[k] = [mm,[]]
	scenery[k][1].append(Transform3D(Basis.from_euler(rot)*Basis.from_scale(s),p))

func landscape():
	for x in [-6,6,-16,16]:
		for z in [-6,6]:
			for side in [-1,1]:
				var base = Vector3(x+side*3.27,0,z-2.43)
				prop(base+Vector3.UP*1.46,Vector3(.24,2.96,.26),"594532")
				for i in range(13):
					var v = Vector3(randf_range(-1,1),randf_range(-.5,1),randf_range(-1,1))
					prop(base+Vector3.UP*3.03+v,Vector3(1.8,1.64,1.79),["435738","61713a","798043","324535"].pick_random(),v,true)
				for j in range(21):
					var point = Vector3(x+side*3.3,.11,z+randf_range(-3,3))
					prop(point,Vector3(.34,randf_range(.22,.9),.45),["53633b","839050","3f5636"].pick_random(),Vector3.ZERO,true)
	for i in range(-26,27,2):
		for p in [Vector2(i,26),Vector2(i,-26),Vector2(26,i),Vector2(-26,i)]:
			prop(pos(p,1),Vector3(.38,2,.39),"594532")
			prop(pos(p,2.1),Vector3(2.9,randf_range(2,4),3.1),["425731","5d703d","334832"].pick_random(),Vector3.ZERO,true)
	for i in range(1350):
		var x = randf_range(-24,24)
		var z = [-20,-11,0,11,20].pick_random()+randf_range(-2.4,2.4)
		var point = Vector3(x,.022,z) if i%2 else Vector3(z,.022,x)
		prop(point,Vector3(randf_range(.032,.16),.014,randf_range(.061,.25)),["766649","b29c68","4c493e","736f60"].pick_random(),Vector3(0,randf()*PI,0))
	for x in [-2.22,2.22]:
		var pole = Vector3(x,0,8.36)
		prop(pole+Vector3.UP*1.75,Vector3(.087,3.5,.087),"303e40")
		prop(pole+Vector3.UP*.34,Vector3(.2,.68,.2),"364143")
		prop(pole+Vector3(0,3.51,.42),Vector3(.088,.09,.93),"364143")
		prop(pole+Vector3(0,3.43,.92),Vector3(.32,.18,.6),"393c37")
		prop(pole+Vector3(0,3.34,.92),Vector3(.27,.05,.48),"ffda93")
		var bulb = OmniLight3D.new()
		add_child(bulb)
		bulb.position = pole+Vector3(0,3.12,.92)
		bulb.light_color = Color("ffad52")
		bulb.light_energy = 2.3
		bulb.omni_range = 5
	for i in range(25):
		var a = i*TAU/25
		prop(pos(HOME,.026)+Vector3(sin(a),0,cos(a))*1.42,Vector3(.29,.021,.06),"79dfb6",Vector3(0,a,0))
	for row in scenery.values():
		row[0].instance_count = row[1].size()
		for i in row[1].size():
			row[0].set_instance_transform(i,row[1][i])
	scenery.clear()

var roofs = {}
var current_room = null
var notice = ""
var notice_time = 0.0
var guards = []

func room_at(point):
	for site in roofs:
		var delta_p = (site-point).abs()
		if delta_p.x<2.55 and delta_p.y<2.55 or delta_p.x<.51 and delta_p.y<=3.5 and point.y>site.y:
			return site
	return null

func update_roofs():
	var entered = room_at(player)
	if entered!=current_room:
		if current_room!=null: roofs[current_room].visible = true
		current_room = entered
		if entered!=null: roofs[entered].visible = false
	camera.size = 10.8 if entered!=null else 13.5

func storefront(x,z):
	var site = Vector2(x,z)
	var origin = pos(site)
	var roof = Node3D.new()
	add_child(roof)
	roof.position = origin
	roofs[site] = roof
	var paint = "af6645" if x*z>0 else "557572"
	var trim = "973b2a" if x*z>0 else "2a625e"
	for i in range(-3,4):
		for j in range(-3,4):
			if (abs(i)==3 or abs(j)==3) and not (i==0 and j==3):
				grid.set_point_solid(Vector2i(x+i,z+j))
	for i in range(14):
		prop(origin+Vector3(0,.027,-2.6+i*.4),Vector3(5.66,.05,.394),["845e42","966d4d","a47c57"][i%3] if abs(x)==6 else "706e61")
	prop(origin+Vector3(0,1.25,-3),Vector3(6.34,2.5,.42),paint)
	prop(origin+Vector3(-3,1.25,0),Vector3(.42,2.5,6.14),paint)
	prop(origin+Vector3(3,.24,0),Vector3(.42,.48,6.14),paint)
	block(roof,Vector3(3,1.48,0),Vector3(.42,2.02,6.14),paint)
	for side in [-1,1]:
		var offset = side*1.94
		prop(origin+Vector3(offset,.23,3),Vector3(2.44,.46,.4),paint)
		block(roof,Vector3(offset,1.47,3),Vector3(2.44,2.04,.4),paint)
		block(roof,Vector3(offset,1.42,3.22),Vector3(1.77,1.32,.06),"193539")
		for h in [.78,1.43,2.08]:
			block(roof,Vector3(offset,h,3.27),Vector3(1.89,.064,.09),"c0aa84")
		block(roof,Vector3(offset,1.4,3.26),Vector3(.06,1.32,.1),"b8a77e")
		block(roof,Vector3(.72*side,1.12,3.24),Vector3(.12,2.26,.12),"463e35")
		prop(origin+Vector3(side*1.34,1.79,-2.77),Vector3(1.4,.66,.04),"283f41")
		prop(origin+Vector3(side*1.34,1.45,-2.74),Vector3(1.58,.07,.14),"ddbf8b")
	block(roof,Vector3(0,2.34,3),Vector3(1.46,.36,.4),paint)
	prop(origin+Vector3(0,.036,3.34),Vector3(1.42,.067,1.24),"c3aa78")
	for i in [-1,0,1]:
		prop(origin+Vector3(i*.38,.077,3.51),Vector3(.18,.017,.53),"f4cb76")
	block(roof,Vector3(0,2.53,0),Vector3(6.55,.16,6.56),"38443f")
	for side in [-1,1]:
		block(roof,Vector3(side*3.17,2.68,0),Vector3(.14,.28,6.42),"a59981")
		block(roof,Vector3(0,2.68,side*3.17),Vector3(6.45,.28,.14),"a59981")
	for i in range(-5,6):
		block(roof,Vector3(.55*i,2.625,0),Vector3(.535,.045,6.1),"64665e")
	for i in range(-6,7):
		var awning = block(roof,Vector3(i*.45,2.24,3.49),Vector3(.45,.1,.8),trim if i%2 else "d6c598")
		awning.rotation.x = .26
	block(roof,Vector3(-1.57,2.87,-1),Vector3(1.44,.48,1.3),"958f7a")
	oval(roof,Vector3(-1.57,3.115,-1),Vector3(1,.05,1),"28332e")
	for i in range(-3,4):
		block(roof,Vector3(-1.57+.14*i,3.16,-1),Vector3(.045,.04,1.05),"a19f8e")
	var light = OmniLight3D.new()
	add_child(light)
	light.position = origin+Vector3(.25,2.12,-.5)
	light.omni_range = 4.25
	light.light_color = Color("ffcc8a")
	light.light_energy = 1.45
	furnish(site,Vector2(-2,-2),"FRIDGE" if abs(x)==6 else "MEDICINE")
	furnish(site,Vector2(0,-2),"POWER BANK" if site in CELL_ROOMS else "DRAWERS")
	furnish(site,Vector2(2,-2),"GUN LOCKER" if site==Vector2(-16,6) else "MEDICINE" if abs(x)==6 else "TOOLBOX")
	furnish(site,Vector2(-2,1),"DRAWERS" if abs(x)==6 else "AMMO")
	if abs(x)==6:
		prop(origin+Vector3(.16,.065,.11),Vector3(2,.013,2.6),"704137")
		prop(origin+Vector3(.16,.078,.11),Vector3(1.84,.013,2.42),"b48659")
		prop(origin+Vector3(.16,.09,.11),Vector3(1.67,.013,2.24),"793c2c")
		for i in [0,1]:
			grid.set_point_solid(Vector2i(site+Vector2(2,i)))
			prop(origin+Vector3(2,.32,i),Vector3(1,.56,.96),"5e7866")
			prop(origin+Vector3(2.39,.68,i),Vector3(.25,.68,1),"466354")
		for i in [-.56,1.56]:
			prop(origin+Vector3(2,.54,i),Vector3(1,.49,.18),"435951")
	else:
		furnish(site,Vector2(2,1),"AMMO")

func furnish(site,offset,kind):
	var p = site+offset
	grid.set_point_solid(Vector2i(p))
	var tall = kind in ["FRIDGE","GUN LOCKER","MEDICINE"]
	var h = 1.68 if tall else .86
	var frame = "d2cdb6" if kind in ["FRIDGE","MEDICINE"] else "845337" if kind=="DRAWERS" else "394949"
	var base = pos(p,.06)
	prop(base+Vector3(0,h/2,0),Vector3(.98,h,.78),frame)
	prop(base+Vector3(0,h+.02,0),Vector3(1.04,.065,.84),"baa382" if kind=="DRAWERS" else "65675b")
	var face = block(self,base+Vector3(0,h*.5,.415),Vector3(.91,h-.08,.062),frame)
	var count = 3 if kind=="DRAWERS" else 2 if kind=="FRIDGE" else 1
	for i in count:
		var y = (i+.5)*h/count-h*.5
		block(face,Vector3(0,y,.05),Vector3(.39,.045,.079),"2a3233")
		block(face,Vector3(0,y-h/count*.44,.04),Vector3(.86,.022,.018),"393531")
	if kind=="MEDICINE":
		block(face,Vector3(0,.4,.06),Vector3(.36,.098,.031),"ae3b2e")
		block(face,Vector3(0,.4,.06),Vector3(.098,.36,.031),"ae3b2e")
	if kind=="POWER BANK":
		boxes[p] = site
		for i in range(4):
			block(face,Vector3(i*.14-.21,.24,.06),Vector3(.082,.084,.05),"ffce43")
	caches[p] = {"kind":kind,"room":site,"face":face,"height":h}

func nearest_loot():
	var here = room_at(player)
	var found = null
	var distance = 1.62
	for p in caches:
		if caches[p].room==here and player.distance_to(p)<distance:
			found = p
			distance = player.distance_to(p)
	return found

func open_drawer(p):
	var face = caches[p].face
	face.position.z += .21
	if caches[p].height>1:
		face.rotation.y = -.68

func search_item(p):
	match caches[p].kind:
		"POWER BANK":
			boxes.erase(p)
			notice = "+1 POWER CELL"
		"FRIDGE":
			meals += 2
			notice = "+2 FOOD"
		"MEDICINE":
			kits += 1
			notice = "+1 MEDKIT"
		"AMMO":
			reserve[0] += 12
			reserve[1] += 8
			notice = "+12 PISTOL   +8 RIFLE"
		"GUN LOCKER":
			unlocked = true
			loading = 0
			equip(true)
			notice = "RIFLE EQUIPPED"
		_:
			var amount = 2 if caches[p].kind=="TOOLBOX" else 1
			parts += amount
			notice = "+%d PARTS"%amount
	notice_time = 2
	open_drawer(p)
	caches.erase(p)

func clear_line(a,b):
	var steps = ceili(a.distance_to(b)*8)
	for i in range(1,steps):
		if not clear_at(a.lerp(b,float(i)/steps)): return false
	return true

func add_guard(point,title,existing=null):
	var body = existing if existing else actor(point,true)
	if not existing:
		var badge = ["af602d","495885","967647"][guards.size()]
		oval(body,Vector3(0,1.77,-.06),Vector3(.345,.172,.35),badge)
	guards.append({"body":body,"p":point,"title":title,"hp":100,"down":0.0,"hit":0.0,"fire":.48,"beam":0.0,"aim":point,"route":0,"path":[point,Vector2(0,0) if title=="NOK" else Vector2(point.x,11)],"wait":1.6})

func defend(dt):
	for g in guards:
		g.beam -= dt
		g.hit -= dt
		g.fire -= dt
		if g.body==medic: g.p = Vector2(medic.position.x,medic.position.z)
		if g.hp<=0:
			g.down -= dt
			if g.down>0:
				g.body.visible = false
				continue
			g.hp = 100
			g.body.visible = true
			g.p = g.path[0] if g.body!=medic or not recruited else HOME if stationed else player
			g.body.position = pos(g.p)
			g.route = 0
		if g.body==medic and driving and recruited and not stationed:
			medic.visible = false
			continue
		var foe = null
		var reach = 6.8
		for e in enemies:
			var d = e.p.distance_to(g.p)
			if d<reach and clear_line(g.p,e.p):
				foe = e
				reach = d
		if foe!=null:
			var aim = g.p.direction_to(foe.p)
			g.body.rotation.y = atan2(-aim.x,-aim.y)
			if g.fire<=0:
				g.fire = .84 if g.body!=medic else 1.25
				g.beam = .115
				g.aim = foe.p
				foe.hp -= 1
				if foe.hp<=0:
					foe.body.queue_free()
					enemies.erase(foe)
		elif g.body!=medic:
			g.wait -= dt
			if g.wait>0: continue
			var target = g.path[g.route]
			if g.p.distance_to(target)<.2:
				g.route = 1-g.route
				g.wait = 1.7
				continue
			var step = g.p.direction_to(target)
			g.p = move_actor(g.p,step*dt*1.7)
			g.body.position = pos(g.p)
			g.body.rotation.y = atan2(-step.x,-step.y)
			stride(g.body,dt,.77)

func draw_people():
	for g in guards:
		if not g.body.visible or (current_room!=null and room_at(g.p)!=current_room): continue
		var point = camera.unproject_position(pos(g.p,2.1))
		if g.body==medic:
			label_at(point-Vector2(27,0),"MEDIC" if recruited else "HELP",17,Color("b6fbb4"))
		else:
			label_at(point-Vector2(18,0),g.title,16,Color("b6fbb4"))
		hud.draw_rect(Rect2(point+Vector2(-19,4),Vector2(.38*g.hp,3)),Color("78ea92"))
		if g.beam>0:
			hud.draw_line(camera.unproject_position(pos(g.p,1.28)),camera.unproject_position(pos(g.aim,1)),Color("ffdf88"),2.5)
	for p in caches:
		if caches[p].room==current_room:
			var pt = camera.unproject_position(pos(p,caches[p].height+.29))
			hud.draw_circle(pt,6,Color("ffcf5c") if boxes.has(p) else Color("b5f6ec"))
			hud.draw_arc(pt,10,0,TAU,16,Color.WHITE,1.4,true)
	if notice_time>0:
		label_at(hud.size/2+Vector2(-97,131),notice,22,Color("ffe293"))

func build_body(n,jacket,skin,ally):
	var cloth = "2f3940" if ally else "444338"
	for side in [-1,1]:
		var hip = Node3D.new()
		n.add_child(hip)
		hip.position = Vector3(side*.109,.872,0)
		oval(hip,Vector3(0,-.195,-.024),Vector3(.207,.491,.244),cloth)
		var knee = Node3D.new()
		hip.add_child(knee)
		knee.position = Vector3(0,-.416,-.034)
		oval(knee,Vector3(0,-.16,.024),Vector3(.161,.416,.176),cloth)
		oval(knee,Vector3(0,-.363,-.045),Vector3(.186,.196,.324),"211e1c")
		if ally:
			oval(knee,Vector3(0,0,-.072),Vector3(.164,.186,.099),"181e22")
			block(hip,Vector3(side*.091,-.216,0),Vector3(.057,.173,.165),"58513d")
	oval(n,Vector3(0,.963,0),Vector3(.421,.447,.321),jacket)
	oval(n,Vector3(0,1.268,0),Vector3(.518,.52,.328),jacket)
	oval(n,Vector3(0,.937,0),Vector3(.469,.123,.357),"302b24")
	oval(n,Vector3(0,1.50,-.042),Vector3(.174,.246,.19),skin)
	oval(n,Vector3(0,1.65,-.064),Vector3(.276,.361,.315),skin)
	oval(n,Vector3(0,1.59,-.147),Vector3(.225,.224,.183),skin)
	oval(n,Vector3(0,1.62,-.237),Vector3(.054,.087,.067),skin)
	for side in [-1,1]:
		oval(n,Vector3(.063*side,1.664,-.21),Vector3(.06,.032,.035),"28211d" if ally else "cf973f")
		var upper = oval(n,Vector3(side*.274,1.308,-.115),Vector3(.177,.20,.412),jacket)
		upper.rotation.x = -.78 if ally else -.31
		var forearm = oval(n,Vector3(side*.216,1.22,-.368),Vector3(.139,.139,.367),jacket if ally else skin)
		forearm.rotation = Vector3(.39 if ally else .12,side*.52,0)
		oval(n,Vector3(side*.119,1.27,-.504),Vector3(.122,.131,.165),"302e28" if ally else skin)
	if ally:
		oval(n,Vector3(0,1.761,-.058),Vector3(.321,.198,.349),"23353c")
		oval(n,Vector3(0,1.733,-.23),Vector3(.29,.035,.226),"212e36")
		oval(n,Vector3(0,1.46,0),Vector3(.387,.121,.374),"c4864d")
		var gun = block(n,Vector3(.088,1.316,-.62),Vector3(.086,.114,.81),"20242a")
		gun.name = "Gun"
		block(gun,Vector3(0,0,-.48),Vector3(.049,.053,.194),"25282c")
		block(gun,Vector3(0,-.105,.029),Vector3(.07,.179,.103),"312e27")
		oval(n,Vector3(0,1.23,.205),Vector3(.41,.537,.28),"7e5d3d")
		block(n,Vector3(0,1.21,.313),Vector3(.326,.296,.086),"674729")
		for side in [-1,1]:
			block(n,Vector3(side*.123,1.235,.356),Vector3(.039,.309,.024),"3b3125")
			block(n,Vector3(side*.141,1.295,-.139),Vector3(.077,.326,.066),"333c37")
			block(n,Vector3(side*.101,1.158,-.158),Vector3(.147,.138,.085),"4f5137")
	else:
		n.rotation.x = -.23
		oval(n,Vector3(.036,1.774,-.048),Vector3(.22,.107,.276),"4b4538")
		oval(n,Vector3(.089,1.289,-.135),Vector3(.187,.19,.078),"5e2924")
