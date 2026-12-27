extends Node3D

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
	for x in [-0.16,0.16]:
		block(n,Vector3(x,0.24,0),Vector3(.21,.48,.29),"222b34")
		block(n,Vector3(x*2,.86,-.26),Vector3(.17,.2,.65),"e3bb8e" if ally else "93a175")
	block(n,Vector3(0,.73,0),Vector3(.59,.62,.4),"24c5c4" if ally else "a23b32")
	block(n,Vector3(0,1.21,0),Vector3(.43,.43,.43),"eec39d" if ally else "aabd83")
	if ally:
		block(n,Vector3(0,1.43,-.07),Vector3(.52,.15,.6),"193948")
		block(n,Vector3(.23,.98,-.63),Vector3(.17,.19,1.05),"17202a")
		block(n,Vector3(0,.78,.28),Vector3(.43,.5,.23),"835637")
	return n

func spawn(p):
	enemies.append({"body":actor(p,false),"p":p,"hp":2,"delay":0.0,"target":p})

func _ready():
	grid.region = Rect2i(-15,-15,31,31)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-52,-32,0)
	sun.shadow_enabled = true
	sun.light_color = Color("ffebcc")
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
	camera.size = 16
	camera.rotation_degrees.x = -59
	block(self,Vector3(0,-.2,0),Vector3(68,.36,68),"52654d")
	for i in [-11,0,11]:
		block(self,Vector3(i,-.01,0),Vector3(5,.02,40),"414b50")
		block(self,Vector3(0,0,i),Vector3(40,.02,5),"414b50")
		for j in range(-16,17,2):
			block(self,Vector3(i,.018,j),Vector3(.085,.01,.88),"cebb80")
			block(self,Vector3(j,.018,i),Vector3(.88,.01,.085),"cebb80")
	for x in [-6,6]:
		for z in [-6,6]:
			for a in range(x-3,x+4):
				for b in range(z-3,z+4):
					grid.set_point_solid(Vector2i(a,b))
			block(self,Vector3(x,.92,z),Vector3(6.25,1.84,6.25),"a78468" if x*z>0 else "748e88")
			block(self,Vector3(x,1.94,z),Vector3(6.48,.22,6.48),"30434a")
			block(self,Vector3(x,2.08,z),Vector3(6,.1,6),"617077")
			block(self,Vector3(x-1,2.37,z),Vector3(1.6,.53,1.3),"a9b1a9")
			for i in [-2,0,2]:
				block(self,Vector3(x+i,1.03,z+3.14),Vector3(1.15,.85,.06),"20343b")
	for i in range(-18,19,2):
		for p in [Vector2(i,17),Vector2(i,-17),Vector2(17,i),Vector2(-17,i)]:
			block(self,pos(p,1),Vector3(.45,2,.45),"624d39")
			block(self,pos(p,2.2),Vector3(1.9,randf_range(1.7,3.5),1.9),"254e41")
	block(self,pos(HOME,.04),Vector3(3,.05,3),"219573")
	for x in [-1.4,1.4]:
		block(self,pos(HOME+Vector2(x,1),1),Vector3(.14,2,.14),"bdfed4")
	for p in SUPPLIES:
		var crate = block(self,pos(p,.48),Vector3(1.1,.92,.85),"ffae29")
		block(crate,Vector3.ZERO,Vector3(.24,.97,.9),"553929")
		boxes[p] = crate
	hero = actor(player,true)
	for p in [Vector2(-11,2),Vector2(11,5),Vector2(2,-9),Vector2(-4,11),Vector2(0,0),Vector2(7,-11)]:
		spawn(p)
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	follow()

func follow():
	camera.position = pos(player,20)+Vector3(0,0,12.017)

func clear_at(p):
	return abs(p.x)<=15 and abs(p.y)<=15 and not grid.is_point_solid(Vector2i(p.round()))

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
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		fingers.clear()
		shooting = false

func aim_world(v):
	return Vector2(v.x,v.y/0.857).normalized()

func fire(direction):
	var distance = 10.0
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
		victim.hp -= 1
		if victim.hp<=0:
			victim.body.queue_free()
			enemies.erase(victim)
	elif direction==Vector2.ZERO:
		return
	else:
		for i in range(1,61):
			if not clear_at(player+direction*i/6.0):
				distance = i/6.0
				break
	hero.rotation.y = atan2(-direction.x,-direction.y)
	trace = player+direction*distance
	beam = .075
	cooldown = .22

func _physics_process(dt):
	if result!="":
		return
	cooldown -= dt
	grace -= dt
	beam -= dt
	wave -= dt
	var walk = stick(true)+Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	player = move_actor(player,walk.limit_length()*dt*5)
	hero.position = pos(player)
	follow()
	if walk.length()>.1 and cooldown<0:
		hero.rotation.y = atan2(-walk.x,-walk.y)
	for p in boxes.keys():
		if player.distance_to(p)<1.35:
			boxes[p].queue_free()
			boxes.erase(p)
	if boxes.is_empty() and player.distance_to(HOME)<1.5:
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
		wave = 4.0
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
			e.body.rotation.y = atan2(-axis.x,-axis.y)
		elif grace<=0 and result=="":
			hp -= 10
			grace = .75
			if hp<=0:
				result = "SIGNAL LOST"
	hud.queue_redraw()

func label_at(p,txt,size,color):
	hud.draw_string(ThemeDB.fallback_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_hud():
	var center = hud.size/2
	var gold = Color("ffd16b")
	var mint = Color("80fbd0")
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
	label_at(Vector2(42,57),"RELAY 09     HP %d"%hp,24,Color.WHITE)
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
	if result!="":
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),ink)
		hud.draw_string(ThemeDB.fallback_font,center-Vector2(300,24),result,HORIZONTAL_ALIGNMENT_CENTER,600,48,tint)
		hud.draw_rect(restart_rect(),mint)
		label_at(center+Vector2(-74,84),"PLAY AGAIN",26,ink)
