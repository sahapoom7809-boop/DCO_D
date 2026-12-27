extends Node3D

const YAW = 0.51
const HOME = Vector2(0,10)
const SUPPLIES = [Vector2(-11,5),Vector2(11,1),Vector2(0,-11)]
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
	for side in [-1,1]:
		var leg = oval(n,Vector3(side*.133,.385,0),Vector3(.226,.76,.254),"233039")
		oval(leg,Vector3(0,-.277,-.06),Vector3(.234,.224,.36),"191e21")
		var arm = oval(n,Vector3(side*.302,.994,-.146),Vector3(.202,.234,.54),jacket)
		arm.rotation.x = -.32 if ally else .24
		oval(arm,Vector3(-side*.055,0,-.265),Vector3(.154,.159,.258),skin)
	oval(n,Vector3(0,.91,0),Vector3(.613,.715,.426),jacket)
	oval(n,Vector3(0,1.36,-.06),Vector3(.385,.464,.399),skin)
	oval(n,Vector3(0,.70,0),Vector3(.579,.18,.42),"342c29")
	if ally:
		oval(n,Vector3(0,1.51,-.058),Vector3(.438,.265,.471),"23353c")
		oval(n,Vector3(0,1.47,-.245),Vector3(.377,.05,.304),"212e36")
		oval(n,Vector3(0,1.14,0),Vector3(.563,.164,.517),"d88936")
		var gun = block(n,Vector3(.16,1,-.64),Vector3(.116,.14,.96),"20242a")
		gun.name = "Gun"
		block(gun,Vector3(0,0,-.53),Vector3(.068,.07,.21),"25282c")
		oval(n,Vector3(0,.933,.226),Vector3(.56,.626,.352),"775133")
		for side in [-1,1]:
			block(n,Vector3(side*.16,.98,.362),Vector3(.055,.426,.07),"342d26")
	else:
		n.rotation.x = -.21
		oval(n,Vector3(.044,1.519,-.04),Vector3(.315,.138,.38),"4b4538")
		for side in [-1,1]:
			oval(n,Vector3(.082*side,1.38,-.242),Vector3(.065,.048,.036),"ff8c45")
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
	for x in [-6,6]:
		for z in [-6,6]:
			for a in range(x-3,x+4):
				for b in range(z-3,z+4):
					grid.set_point_solid(Vector2i(a,b))
			storefront(x,z)
	landscape()
	for p in SUPPLIES:
		var crate = block(self,pos(p,.48),Vector3(1.1,.92,.85),"ffae29")
		block(crate,Vector3.ZERO,Vector3(.24,.97,.9),"553929")
		boxes[p] = crate
	hero = actor(player,true)
	setup_supplies()
	make_truck()
	setup_district()
	for p in [Vector2(-11,2),Vector2(11,5),Vector2(2,-9),Vector2(-4,11),Vector2(0,0),Vector2(7,-11)]:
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
	for p in boxes.keys():
		if not driving and player.distance_to(p)<1.35:
			boxes[p].queue_free()
			boxes.erase(p)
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
		spawn([Vector2(-15,0),Vector2(15,0),Vector2(0,-15),Vector2(0,15)].pick_random())
	for e in enemies:
		e.delay -= dt
		if e.delay<=0 or e.p.distance_to(e.target)<.12:
			var path = grid.get_point_path(Vector2i(e.p.round()),Vector2i(player.round()))
			e.target = path[1] if path.size()>1 else player
			e.delay = .32
		var axis = e.p.direction_to(e.target)
		if e.p.distance_to(player)>.8:
			e.p = move_actor(e.p,axis*dt*1.85)
			e.body.position = pos(e.p)
			stride(e.body,dt,axis.length())
			e.body.rotation.y = atan2(-axis.x,-axis.y)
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
		label_at(camera.unproject_position(pos(p,1.6))-Vector2(26,0),"CELL",21,gold)
	label_at(camera.unproject_position(pos(HOME,1.9))-Vector2(34,0),"RELAY",21,mint)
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
	for p in [Vector2(-5,11),Vector2(0,4),Vector2(11,-6),Vector2(6,0)]:
		var chest = block(self,pos(p,.35),Vector3(1.35,.68,.72),"275561")
		block(chest,Vector3(0,.31,0),Vector3(1.42,.14,.8),"6ad3cc")
		block(chest,Vector3(0,.4,0),Vector3(.16,.05,.78),"edf8dd")
		caches[p] = chest

func nearby_action():
	if driving: return "EXIT TRUCK"
	for p in caches:
		if player.distance_to(p)<2:
			return "TAKE RIFLE" if p==ARMORY else "SEARCH"
	if not recruited and player.distance_to(RESCUE)<2:
		return "RESCUE"
	if not clinic and player.distance_to(HOME)<2 and parts>=2:
		return "BUILD CLINIC"
	if player.distance_to(car_pos)<2.2: return "DRIVE"
	return ""

func interact():
	match nearby_action():
		"DRIVE","EXIT TRUCK":
			driving = not driving
			if driving: player = car_pos
			sync_car()
		"SEARCH", "TAKE RIFLE":
			for p in caches.keys():
				if player.distance_to(p)<2:
					caches[p].queue_free()
					caches.erase(p)
					if p==ARMORY:
						unlocked = true
						equip(true)
					kits += 1
					meals += 1
					reserve[0] += 12
					reserve[1] += 8
					parts += 1
					break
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
	if recruited and not stationed and not driving:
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
	if heal_timer<=0 and hp<100:
		if (clinic or stationed) and player.distance_to(HOME)<3:
			hp = min(100,hp+10)
			heal_timer = .6
		elif recruited and not driving and medic.position.distance_to(hero.position)<3:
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
	return Rect2(Vector2(hud.size.x/2-145,hud.size.y-112),Vector2(290,82))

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
	for p in caches:
		label_at(camera.unproject_position(pos(p,1.2))-Vector2(30,0),"RIFLE" if p==ARMORY else "GEAR",19,mint)
	label_at(camera.unproject_position(medic.position+Vector3.UP*1.8)-Vector2(33,0),"MEDIC" if recruited else "HELP",19,mint)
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

const ARMORY = Vector2(-16,6)
var unlocked = false
var rifle = false
var sun
var lamp = OmniLight3D.new()
var clock = 160.0
var auto_save = true
var slot = "user://relay03.save"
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
	weapon.position.z = -.85 if rifle else -.48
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
		for z in [-6,6]:
			var site = Vector2(x,z)
			block(self,pos(site,.04),Vector3(7,.08,7),"887966")
			for i in range(-3,4):
				for j in range(-3,4):
					if abs(i)!=3 and abs(j)!=3: continue
					if i==-3*sign(x) and abs(j)<=1: continue
					var tile = site+Vector2(i,j)
					grid.set_point_solid(Vector2i(tile))
					var h = .65 if j==3 else 1.6
					block(self,pos(tile,h/2),Vector3(1,h,1),"456370" if site==ARMORY else "8f5140")
			var chest = block(self,pos(site,.45),Vector3(1.6,.8,.8),"b65524" if site==ARMORY else "275561")
			block(chest,Vector3(0,.44,0),Vector3(1.62,.11,.84),"ffca64" if site==ARMORY else "6ad3cc")
			caches[site] = chest
			spawn(Vector2(x,0 if z>0 else -11))

func checkpoint():
	var foes = []
	for e in enemies:
		foes.append([e.p,e.hp])
	var state = [3,player,hp,kits,parts,clinic,recruited,medic.position,trail,
		clock,unlocked,rifle,boxes.keys(),caches.keys(),foes,wave,heal_timer,
		[rounds,reserve,car_pos,driving,truck.rotation.y,food,energy,meals,stationed]]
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
	if not state is Array or state.size() not in [17,18] or state[0]!=3: return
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
			boxes[p].queue_free()
			boxes.erase(p)
	for p in caches.keys():
		if p not in state[13]:
			caches[p].queue_free()
			caches.erase(p)
	for e in enemies: e.body.queue_free()
	enemies.clear()
	for foe in state[14]:
		spawn(foe[0])
		enemies.back().hp = foe[1]
	wave = state[15]
	heal_timer = state[16]
	if state.size()==18:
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
		sync_car()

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
	block(medic,Vector3(0,1.66,0),Vector3(.12,.05,.37),"ffffff")
	detail_truck()
	block(medic,Vector3(0,1.66,0),Vector3(.37,.05,.12),"ffffff")

func sync_car():
	truck.position = pos(car_pos)
	hero.visible = not driving
	medic.visible = not (driving and recruited and not stationed)
	if recruited and not stationed and not driving:
		trail.clear()
		medic.position = pos(player)
	hero.position = pos(player)

func stride(body,dt,speed):
	var phase = body.get_meta("gait",0.0)+dt*speed*9
	body.set_meta("gait",phase)
	for i in [0,2]:
		body.get_child(i).rotation.x = sin(phase)*speed*(.52 if i==0 else -.52)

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
			if not clear_at(point+Vector2(x,y)): return false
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
		label_at(camera.unproject_position(pos(car_pos,1.95))-Vector2(34,0),"TRUCK",20,mint)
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
			hud.draw_rect(room,Color("637376"),abs(x)==6,-1.0 if abs(x)==6 else scale_px)
			if abs(x)==16:
				hud.draw_rect(Rect2(origin+(Vector2(x-sign(x)*3,z)-Vector2(.6,1.5))*scale_px,Vector2(1.2,3)*scale_px),Color("142d30"))
	for e in enemies: hud.draw_circle(origin+e.p*scale_px,4 if map_open else 2,Color(legend.Enemy))
	for p in boxes: hud.draw_circle(origin+p*scale_px,8 if map_open else 4,Color(legend.Cell))
	for p in caches: hud.draw_circle(origin+p*scale_px,6 if map_open else 3,Color(legend.Gear))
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

func storefront(x,z):
	var origin = Vector3(x,0,z)
	var trim = "973b2a" if x*z>0 else "2a625e"
	var stone = "a17f60" if x*z>0 else "8a9680"
	prop(origin+Vector3.UP*1.22,Vector3(6.26,2.44,6.26),stone)
	prop(origin+Vector3.UP*.29,Vector3(6.42,.58,6.42),"514b40")
	prop(origin+Vector3.UP*2.49,Vector3(6.57,.2,6.57),"3a403c")
	for i in range(-5,6):
		prop(origin+Vector3(i*.551,2.61,0),Vector3(.54,.07,6.1),"64655e")
	for side in [-1,1]:
		prop(origin+Vector3(side*3.16,2.68,0),Vector3(.17,.27,6.45),"aaa083")
		prop(origin+Vector3(0,2.68,side*3.16),Vector3(6.45,.27,.17),"aaa083")
		for j in [-2,0,2]:
			prop(origin+Vector3(side*3.15,1.49,j),Vector3(.1,1.03,1.34),"1c3136")
			prop(origin+Vector3(side*3.21,1.49,j),Vector3(.06,1.07,.06),"544f43")
			prop(origin+Vector3(side*3.23,1,j),Vector3(.17,.11,1.58),"c3ae87")
	for j in [-2,0,2]:
		prop(origin+Vector3(j,1.02,3.15),Vector3(1.66,1.94,.1),"192f32")
		for i in [-1,0,1]:
			prop(origin+Vector3(j+i*.78,1,3.22),Vector3(.074,2,.066),"797568")
		prop(origin+Vector3(j,1.45,3.22),Vector3(1.65,.084,.06),"968b72")
		if j!=0:
			for i in [0,1]:
				prop(origin+Vector3(j,.71+i*.36,3.28),Vector3(1.86,.2,.07),"815b3a",Vector3(0,0,randf_range(-.25,.25)))
	for i in range(-7,8):
		prop(origin+Vector3(i*.402,2.12,3.46),Vector3(.4,.095,.76),trim if i%2==0 else "c5ae80",Vector3(.32,0,0))
		prop(origin+Vector3(i*.402,1.92,3.8),Vector3(.4,.21,.07),trim if i%2==0 else "c5ae80")
	for i in [-1,1]:
		var vent = origin+Vector3(i*1.52,2.88,-1)
		prop(vent,Vector3(1.42,.5,1.31),"9a9788")
		prop(vent+Vector3.UP*.26,Vector3(1,.1,1),"273433",Vector3.ZERO,true)
		for j in range(-4,5):
			prop(vent+Vector3(j*.11,.32,0),Vector3(.035,.04,1.06),"777976")
	for i in range(24):
		prop(origin+Vector3(randf_range(-2.95,2.95),2.66,randf_range(1.2,2.96)),Vector3(.38,.12,.4),"58603d",Vector3.ZERO,true)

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
