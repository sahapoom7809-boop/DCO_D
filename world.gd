extends Node3D

const YAW = 0.51
const HOME = Vector2(0,10)
const SUPPLY_ROOMS = [Vector2(-6,6),Vector2(6,-6),Vector2(16,6)]
var openings = preload("res://openings.gd").new()
var townsfolk = preload("res://townsfolk.gd").new()
var city = preload("res://boroughs.gd").new()
var succession = preload("res://succession.gd").new()
var velocity = Vector2.ZERO
var ram_cooldown = 0.
var player = HOME
var hero
var camera = Camera3D.new()
var grid = AStarGrid2D.new()
var hud = Control.new()
var enemies = []
var squad = preload("res://squad.gd").new()
var expedition = preload("res://expedition.gd").new()
var survival = preload("res://survival.gd").new()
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
# Box geometry is immutable. Thousands of repeating boards, trim pieces
# and furniture parts can use the same mesh on mobile.
var geometry = {}
var sphere_geometry = SphereMesh.new()

func pos(p,h=0.0):
	return Vector3(p.x,h,p.y)

func block(parent,p,s,color):
	var m = MeshInstance3D.new()
	if not geometry.has(s):
		var mesh = BoxMesh.new()
		mesh.size = s
		geometry[s] = mesh
	m.mesh = geometry[s]
	if not materials.has(color):
		var mat = patina(color)
		materials[color] = mat
	m.material_override = materials[color]
	parent.add_child(m)
	m.position = p
	return m

var armory = preload("res://armory.gd").new()
var loadout = preload("res://loadout.gd").new()
var motion = preload("res://motion.gd").new()
var tailor = preload("res://tailor.gd").new()

var fitting = preload("res://fitting.gd").new()

func actor(p,ally,id=-1,profile=null,parent=null):
	var n = Node3D.new()
	(self if parent==null else parent).add_child(n)
	n.position = pos(p)
	if ally and profile==null: profile = people[id]
	var jacket = profile.coat if ally else ["7e4031","493930","5b6548","815337"].pick_random()
	var face_id = profile.face if ally else posmod(roundi(p.x+7*p.y),12)
	var skin = tailor.cast.SKIN[face_id] if ally else "898671"
	tailor.outfit(n,jacket,skin,ally,id,profile.look if ally else 0,face_id)
	if ally:
		n.set_meta("survivor_id",id)
		loadout.arm(self,n)
	else:
		n.rotation.x = -.23
	n.set_meta("offset",fposmod(p.x*3.7+p.y*.32,TAU))
	dress_actor(n,ally)
	return n

func spawn(p,raider=false):
	p = free_place(p)
	if p==null or (not raider and survival.protected_area(self,p)): return null
	var e = {"body":actor(p,false),"p":p,"hp":survival.health(),"delay":0.0,"target":p}
	enemies.append(e)
	return e

var transfer = preload("res://transfer.gd").new()
var journey = preload("res://journey.gd").new()

func _ready():
	sphere_geometry.radial_segments = 16
	sphere_geometry.rings = 8
	sphere_geometry.height = 1
	grid.region = Rect2i(-300,-300,601,601)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-37,-47,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	sun.shadow_bias = .045
	sun.shadow_normal_bias = .55
	get_viewport().msaa_3d = Viewport.MSAA_2X
	sun.light_color = Color("ffe7c5")
	sun.light_energy = 1.35
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("293f3e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0e4ff")
	env.ambient_light_energy = .62
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = .87
	camera.environment = env
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	camera.far = 85.
	camera.rotation = Vector3(deg_to_rad(-46),YAW,0)
	var road = block(self,Vector3(0,-.11,0),Vector3(628,.22,628),"404442")
	asphalt = ShaderMaterial.new()
	asphalt.shader = preload("res://street.gdshader")
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road.material_override = asphalt
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	var resume = read_run() if auto_save else []
	if not resume.is_empty(): journey.menu(self,resume)
	else: prepare_world([])

func prepare_world(resume):
	if not resume.is_empty():
		run_seed = resume[25]
		if resume[24].size()>9: journey.choice = resume[24][9]
	elif run_seed<=0:
		var entropy = RandomNumberGenerator.new()
		entropy.randomize()
		run_seed = entropy.randi_range(1,2147483646)
	if resume.is_empty():
		SITES = [Vector2(-67,-32),Vector2(53,-77),Vector2(73,-54),Vector2(68,49),Vector2(-51,57),Vector2(-92,34)]
		if run_seed%2==0: SITES[0] = Vector2(-51,-2)
		if run_seed%3==1: SITES[4] = Vector2(-28,-46)
		if run_seed%5<2: SITES[3] = Vector2(44,6)
	else:
		# Save the actual layout, including older islands with the original spacing.
		SITES = resume[22].keys()
	seed(741)
	build_island()
	for x in [-16,-6,6,16]:
		for z in [-6,6]:
			storefront(x,z)
	landscape()
	if not resume.is_empty() and resume[24].size()>23:
		survival.load_state(resume[24][23].get("survival",{}))
	survival.capture(self)
	roll_survivors()
	journey.prepare(self)
	if resume.is_empty():
		journey.start(self)
	else:
		people[0] = journey.candidates[journey.choice]
		if resume[24].size()>19:
			people[0] = resume[24][19]
		elif resume[24].size()>15 and not resume[24][15].is_empty():
			var id = resume[24][15].back()
			people[0] = people[id+1].duplicate()
			people[0].origin_id = id
		begin_world(resume)

func begin_world(resume):
	stock.expand(pockets)
	xp = skills.initial(people[0])
	hp = skills.max_hp(self)
	energy = skills.max_energy(self)
	player = origins[0]
	RESCUE = origins[4]
	hero = actor(player,true,0)
	setup_supplies()
	fleet.setup(self,resume[17][9] if not resume.is_empty() and resume[17].size()>9 else [])
	mark_medic()
	setup_district()
	if resume.is_empty():
		for p in [Vector2(-5,11),Vector2(11,5)]: spawn(p)
	setup_weather()
	move_child(hud,-1)
	if resume.is_empty():
		for e in enemies.duplicate():
			if origins.any(func(pt):return pt.distance_to(e.p)<3.4):
				e.body.queue_free()
				enemies.erase(e)
		if start_region<6:
			for i in 2: spawn_local()
		notice = people[0].name+"  •  "+HERO_TALENTS[people[0].perk][0]
		notice_time = 4
	else: restore(resume)
	var expansion = resume[24][23] if not resume.is_empty() and resume[24].size()>23 else {}
	squad.stance = expansion.get("stance",squad.DEFEND)
	townsfolk.setup(self,expansion.get("groups",[]))
	openings.prepare(self,expansion.get("portals",[]))
	expedition.resume(self)
	reseat()
	setup_effects()
	refresh_vehicle()
	apply_light()
	setup_blades()
	choose_weapon(selected)
	follow()

func reseat():
	# A road or building introduced in a new version may overlap a saved vehicle.
	if truck.visible and not truck_clear(car_pos,truck.rotation.y,false):
		for i in range(1,1601):
			var q = car_pos+Vector2.from_angle(i*2.4)*sqrt(i)*.55
			if room_at(q)!=null or not truck_clear(q,truck.rotation.y): continue
			car_pos = q
			truck.position = pos(q)
			if driving:
				player = q
				sync_car()
			break
	# Only repair invalid placements after loading, spawning or construction.
	if not driving:
		var spawn_at = free_place(player,hero)
		if spawn_at!=null:
			player = spawn_at
			hero.position = pos(player)
	for a in guards+enemies:
		if a.hp<=0 or a.get("in_car",false): continue
		var q = free_place(a.p,a.body)
		if q!=null and q!=a.p:
			a.p = q
			a.body.position = pos(q)
			if a.has("life"): end_shift(a)

func follow():
	update_roofs()
	for row in interior_walls:
		var offset = player-Geometry2D.get_closest_point_to_segment(player,row[0],row[2])
		row[1].visible = not (offset.length_squared()<5.4 and offset.dot(Vector2(.49,.87))<.18)
	camera.position = pos(player,.85 if view_mode==1 else .52)+camera.basis.z*28+camera.basis.y*kick

var terrain = preload("res://terrain.gd").new()
var senses = preload("res://senses.gd").new()

func clear_at(p):
	return abs(p.x)<300 and abs(p.y)<300 and not grid.is_point_solid(Vector2i(p.round())) and not terrain.hits(p,0.) and not homes.hits(p,0.)

const RADIUS = .31
const SPACE2 = .3844
const TRUCK_HALF = Vector2(.95,1.6)
var rocks = []

# Register every touched cell for A*, body sweeps and line-of-sight.
func obstacle(center,radius):
	for x in range(floori(center.x-radius-.5),ceili(center.x+radius+.5)+1):
		for y in range(floori(center.y-radius-.5),ceili(center.y+radius+.5)+1):
			var delta = ((Vector2(x,y)-center).abs()-Vector2(.5,.5)).max(Vector2.ZERO)
			if delta.length_squared()<radius*radius: grid.set_point_solid(Vector2i(x,y))

func floor_clear(p):
	if not clear_at(p) or inside_car(p) or terrain.hits(p,RADIUS) or homes.hits(p,RADIUS): return false
	var cell = Vector2i(p.round())
	var offset = p-Vector2(cell)
	var dx = 1 if offset.x>0 else -1
	var dy = 1 if offset.y>0 else -1
	var gap = Vector2(.5,.5)-offset.abs()
	if gap.x<RADIUS and grid.is_point_solid(cell+Vector2i(dx,0)): return false
	if gap.y<RADIUS and grid.is_point_solid(cell+Vector2i(0,dy)): return false
	return gap.length_squared()>=RADIUS*RADIUS or not grid.is_point_solid(cell+Vector2i(dx,dy))

func occupied_by_actor(q,body):
	if body!=hero and not driving and q.distance_squared_to(player)<SPACE2: return true
	for g in guards+townsfolk.people:
		if g.body!=body and not g.in_car and g.hp>0 and q.distance_squared_to(g.p)<SPACE2: return true
	for e in enemies:
		if e.body!=body and e.hp>0 and q.distance_squared_to(e.p)<SPACE2: return true
	return false

func free_place(p,body=null):
	if floor_clear(p) and not occupied_by_actor(p,body): return p
	for ring in range(1,18):
		for index in 16:
			var q = p+Vector2.from_angle(index*TAU/16)*ring*.34
			if floor_clear(q) and not occupied_by_actor(q,body): return q
	return null

func move_actor(p,d,body=null):
	if body==null: body = hero
	var steps = maxi(1,ceili(d.length()/.085))
	var step = d/steps
	for i in steps:
		var q = p+step
		if floor_clear(q) and not occupied_by_actor(q,body):
			p = q
			continue
		# Slide along a wall without letting a diagonal step cut a corner.
		var before = p
		for delta in [Vector2(step.x,0),Vector2(0,step.y)]:
			q = p+delta
			if delta!=Vector2.ZERO and floor_clear(q) and not occupied_by_actor(q,body): p = q
		if p==before:
			if body==hero or d.is_zero_approx(): break
			# Detour around a stopped companion. Never displace another body.
			var side = step.orthogonal()
			for delta in [side,-side]:
				q = p+delta
				if floor_clear(q) and not occupied_by_actor(q,body):
					p = q
					break
			if p==before: break
	return p

# Separating axes of an oriented vehicle and the unit squares of the map.
func truck_clear(point,yaw,actors=true,include_undead=true,skip=-1):
	if fleet.collides(self,point,yaw,skip) or terrain.truck(point,yaw,TRUCK_HALF): return false
	var c = absf(cos(yaw))
	var s = absf(sin(yaw))
	var bound = Vector2(c*.95+s*1.6,s*.95+c*1.6)+Vector2(.5,.5)
	var local_bound = TRUCK_HALF+Vector2.ONE*(c+s)*.5
	for x in range(ceili(point.x-bound.x),floori(point.x+bound.x)+1):
		for y in range(ceili(point.y-bound.y),floori(point.y+bound.y)+1):
			if not grid.region.has_point(Vector2i(x,y)): return false
			if not grid.is_point_solid(Vector2i(x,y)): continue
			var v = (Vector2(x,y)-point).rotated(yaw).abs()
			if v.x<local_bound.x and v.y<local_bound.y: return false
	if actors:
		for e in enemies:
			if include_undead and vehicle_gap(e.p,point,yaw)<RADIUS: return false
		for g in guards+townsfolk.people:
			if g.hp>0 and not g.in_car and vehicle_gap(g.p,point,yaw)<RADIUS: return false
	return true

func vehicle_gap(p,center,yaw):
	return ((p-center).rotated(yaw).abs()-TRUCK_HALF).max(Vector2.ZERO).length()

func drive_step(axis,dt):
	if fleet.hp<=0:
		velocity = Vector2.ZERO
		return
	var starting_point = player
	var yaw = truck.rotation.y
	# Integrate acceleration at the same small intervals used by vehicle sweeps.
	var count = maxi(1,ceili(dt*155))
	var tick = dt/count
	for i in count:
		ram_cooldown = maxf(0.,ram_cooldown-tick)
		velocity = velocity.move_toward(axis*fleet.SPEED[fleet.kind],tick*(fleet.ACCEL[fleet.kind] if axis.length()>.1 else 26.))
		if velocity.length_squared()<.0001: continue
		var desired = atan2(-velocity.x,-velocity.y)
		var turn = angle_difference(yaw,desired)
		if absf(turn)>PI*.5: turn = angle_difference(yaw,desired+PI)
		var angle = yaw+clampf(turn,-tick*4.5,tick*4.5)
		if truck_clear(player,angle): yaw = angle
		var target = player+velocity*tick
		if not truck_clear(target,yaw,true,false):
			if velocity.length()>4.5: fleet.damage(self,roundi(velocity.length()*1.25))
			velocity = Vector2.ZERO
			break
		if not bump(target,yaw) or fleet.hp<=0:
			velocity = Vector2.ZERO
			break
		player = target
		car_pos = player
		truck.rotation.y = yaw
	truck.rotation.y = yaw
	fleet.turn_wheels(self,(player-starting_point).dot(Vector2.UP.rotated(-yaw)))

func bump(at,yaw):
	for e in enemies.duplicate():
		if vehicle_gap(e.p,at,yaw)>=RADIUS: continue
		var local = (e.p-player).rotated(yaw)
		var outward = (local-local.clamp(-TRUCK_HALF,TRUCK_HALF)).normalized().rotated(-yaw)
		var speed = maxf(0.,velocity.dot(outward))
		if speed<1.6 or e.get("ram_lock",0.)>0: return false
		var damage = clampi(floori(speed/2.6),1,4)
		e.hp -= damage
		fleet.damage(self,damage)
		kick = minf(.22,.018*speed)
		if ram_cooldown<=0:
			sounds[3].pitch_scale = .68+speed*.035
			sounds[3].play()
			senses.noise(self,at,6.+speed)
			ram_cooldown = .18
		dust_hits.append([pos(e.p,.91),.24])
		velocity *= .82
		if e.hp<=0:
			collapse(e.body,outward)
			enemies.erase(e)
		else:
			e.ram_lock = .6
			e.stagger = .35+speed*.073
			e.p = move_actor(e.p,outward*(.23+speed*.14),e.body)
			e.body.position = pos(e.p)
			if vehicle_gap(e.p,at,yaw)<RADIUS: return false
	return true

func door_point(body):
	for y in [0.,.68,-.68,1.36,-1.36]:
		for x in [1.34,-1.34]:
			var q = car_pos+Vector2(x,y).rotated(-truck.rotation.y)
			if floor_clear(q) and not occupied_by_actor(q,body): return q
	for y in [2.,-2.]:
		var q = car_pos+Vector2(0,y).rotated(-truck.rotation.y)
		if floor_clear(q) and not occupied_by_actor(q,body): return q
	return null

func can_board(p):
	if inside_car(p): return true
	var q = (p-car_pos).rotated(truck.rotation.y)
	var edge = q.clamp(-TRUCK_HALF,TRUCK_HALF)
	return clear_line(p,car_pos+edge.rotated(-truck.rotation.y))

func stick(left):
	for f in fingers.values():
		if f.left == left:
			return (f.at-f.start).limit_length(76)/76
	return Vector2.ZERO

func restart_rect():
	return Rect2(hud.size/2+Vector2(-150,30),Vector2(300,88))

var pinch = {}
var waiting = false

func pause_rect(i):
	return Rect2(hud.size/2+Vector2(-333+i*342,24),Vector2(324,74))

func pause_game():
	fingers.clear()
	pinch.clear()
	shooting = false
	if hero==null or result!="": return
	if auto_save: checkpoint()
	waiting = true
	transfer.note = ""
	hud.queue_redraw()

func zoom_rect(i):
	return Rect2(hud.size.x-270+181*i,343,65,54)

func set_zoom(value):
	zoom = clampf(value,.50,2.2)
	view_mode = 1 if zoom<.77 else 2 if zoom>1.16 else 0
	follow()
	hud.queue_redraw()

func field_touch(pt):
	for x in [146,hud.size.x-146]:
		if pt.distance_to(Vector2(x,hud.size.y-145))<110: return false
	return true

func zoom_input(e):
	if e is InputEventScreenTouch and e.pressed:
		if not pinch.is_empty(): return true
		if fingers.size()==1 and field_touch(e.position):
			var id = fingers.keys()[0]
			if id!=e.index and field_touch(fingers[id].start):
				pinch[id] = fingers[id].at
				pinch[e.index] = e.position
				fingers.clear()
				return true
	if e is InputEventScreenDrag and pinch.has(e.index):
		if pinch.size()==2:
			var id = pinch.keys()[int(pinch.keys()[0]==e.index)]
			var old = maxf(38,pinch[id].distance_to(pinch[e.index]))
			pinch[e.index] = e.position
			set_zoom(zoom*old/maxf(38,pinch[id].distance_to(e.position)))
		return true
	var step = 0
	if e is InputEventKey and e.pressed:
		if e.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]: step = 1
		if e.keycode in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]: step = -1
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: step = 1
		if e.button_index==MOUSE_BUTTON_WHEEL_UP: step = -1
	if (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed:
		for i in 2:
			if zoom_rect(i).has_point(e.position): step = 1-2*i
	if step==0: return false
	set_zoom(zoom*pow(1.18,step))
	return true

func _input(e):
	if e is InputEventScreenTouch and not e.pressed:
		pinch.erase(e.index)
		fingers.erase(e.index)
	if waiting or (journey.choosing and not journey.confirm):
		if transfer.handle(self,e): return
	if waiting:
		var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
		if (tap and pause_rect(0).has_point(e.position)) or e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel"):
			waiting = false
			hud.queue_redraw()
		elif tap and pause_rect(1).has_point(e.position) and save_status=="SAVED":
			get_tree().reload_current_scene()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_P and hero!=null:
		pause_game()
		return
	if journey.input(self,e): return
	if result != "":
		if e.is_action_pressed("ui_accept") or ((e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and restart_rect().has_point(e.position)):
			get_tree().reload_current_scene()
		return
	if team_input(e): return
	if managing:
		fort_input(e)
		return
	if opened!=null or pack:
		bag_input(e)
		return
	if not openings.vault.is_empty(): return
	if not map_open and openings.use(self,e): return
	if not map_open and squad.input(self,e): return
	if not map_open and zoom_input(e): return
	if handle_ui(e): return
	if e is InputEventScreenTouch:
		if e.pressed:
			fingers[e.index] = {"start":e.position,"at":e.position,"left":e.position.x<hud.size.x/2,"ready":Time.get_ticks_msec()+(125 if field_touch(e.position) else 0)}
		else:
			fingers.erase(e.index)
	if e is InputEventScreenDrag and fingers.has(e.index):
		fingers[e.index].at = e.position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		shooting = e.pressed

func _exit_tree():
	# Before a campaign starts these nodes have no parent yet. Loading
	# a portable checkpoint also reloads this scene from the picker.
	for resource in [lamp,truck,flash_light,flag,atmosphere,torch,fleet.headlight]:
		if is_instance_valid(resource) and resource.get_parent()==null: resource.free()

func _notification(what):
	if not is_node_ready(): return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST]:
		pause_game()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if not transfer.pending.is_empty():
			transfer.pending = []
			hud.queue_redraw()
		elif waiting:
			waiting = false
			hud.queue_redraw()
		elif hero!=null: pause_game()
		elif journey.confirm:
			journey.confirm = false
			hud.queue_redraw()
		elif journey.replace_save: get_tree().reload_current_scene()
		else: get_tree().quit()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if auto_save and result=="" and not waiting: checkpoint()
		fingers.clear()
		pinch.clear()
		shooting = false

func aim_world(v):
	return Vector2(v.x,v.y/0.71934).normalized().rotated(-YAW)

func gun_index():
	return maxi(0,stock.GUNS.find(selected))

func mag():
	var i = gun_index()
	return rounds[i] if i<2 else stock.cylinders[i-2]

func ammo():
	return stock.counts.Shells if selected=="Shotgun" else reserve[int(selected=="Rifle")]

func charge(amount):
	var i = gun_index()
	if i<2: rounds[i] += amount
	else: stock.cylinders[i-2] += amount

func dry_switch():
	if selected in CLOSE or mag()+ammo()>0: return
	choose_weapon(backup())
	notice = "กระสุนหมด • เปลี่ยนเป็น"+thai(selected)
	notice_time = 3.2

func targets_in_reach():
	if townsfolk.hostile.is_empty(): return enemies
	return enemies+townsfolk.hostile.filter(func(g):return g.hp>0 and not g.in_car)

func defeated(victim,direction):
	if victim.has("faction"):
		townsfolk.down(self,victim)
		return
	collapse(victim.body,direction)
	enemies.erase(victim)

func fire(direction):
	if driving or cooldown>0 or loading>0 or swing_time>0 or searching!=null: return
	dry_switch()
	if selected in CLOSE:
		begin_swing(direction,selected)
		return
	if mag()<=0:
		reload_gun()
		return
	var distance = [10.,14.,12.,7.][gun_index()]+.75*skills.effect(0,0)+(2.8 if inherited(4) else 0.)
	var victim = null
	for enemy in targets_in_reach():
		var delta_p = enemy.p-player
		var length_p = delta_p.length()
		if length_p>=distance:
			continue
		if direction!=Vector2.ZERO and (direction.dot(delta_p)<0 or abs(direction.cross(delta_p))>(1.35 if selected=="Shotgun" else .61)):
			continue
		if shot_line(player,enemy.p):
			victim = enemy
			distance = length_p
	if victim:
		skills.award(self,0,1)
		direction = player.direction_to(victim.p)
		victim.stagger = .13+.06*skills.effect(0,2)
		skills.follow_through(self,null,victim,player,true)
		victim.hp -= [1,2,2,3][gun_index()]*(2 if inherited(8) and distance<3.5 else 1)+skills.hit_bonus(0)
		if selected=="Shotgun":
			for other in enemies.duplicate():
				if other==victim or player.distance_to(other.p)>7. or player.direction_to(other.p).dot(direction)<.95 or not shot_line(player,other.p): continue
				other.stagger = .48
				other.hp -= 2 if player.distance_to(other.p)<3.5 else 1
				if other.hp<=0:
					collapse(other.body,player.direction_to(other.p))
					enemies.erase(other)
		if victim.hp<=0:
			defeated(victim,direction)
	elif direction==Vector2.ZERO:
		return
	else:
		for i in range(1,int(distance*6)+1):
			if not shot_clear(player+direction*i/6.0,survival.inside(self,player)):
				distance = i/6.0
				break
	hero.rotation.y = atan2(-direction.x,-direction.y)
	trace = player+direction*distance
	charge(-1)
	beam = .075
	cooldown = [.29,.16,.51,.94][gun_index()]*(1.0-.045*rank_of(xp[0]))*(1.-.04*skills.effect(0,1))*(.72 if inherited(0) else 1.)
	aim_time = .72
	combat_pose(hero,true,0)
	blast(hero,trace,victim!=null,rifle)
	kick = .105 if rifle else .075
	dry_switch()

func _process(dt):
	if waiting: return
	if pack and opened==null and not near_store():
		var k = inspect_key()
		if k!="": armory.inspect(self,k)
	if journey.talking!=null: journey.animate(dt)

func _physics_process(dt):
	if waiting or journey.choosing or journey.talking!=null: return
	if team_open or managing or pack or map_open or opened!=null: return
	if result!="":
		return
	var climbing = not openings.vault.is_empty()
	openings.tick(self,dt)
	update_fx(dt)
	stock.tick(self,dt)
	if windmill: windmill.rotation.z += dt*.42
	aim_time = maxf(0,aim_time-dt)
	production(dt)
	survival.advance(self,dt)
	apply_light()
	cooldown -= dt
	grace -= dt
	beam -= dt
	wave -= dt
	var walk = stick(true)+Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	walk = walk.rotated(-YAW)
	if searching!=null:
		var attack = shooting or Input.is_key_pressed(KEY_SPACE) or fingers.values().any(func(f):return not f.left)
		if walk.length()>.12 or attack: searching = null
		else:
			advance_search(dt)
			if opened!=null: return
	if not climbing:
		travel(walk.limit_length(),dt)
		hero.position = pos(player,hero.position.y if not driving else 0.)
	motion.soil(hero,hp,skills.max_hp(self))
	aid(dt)
	follow()
	var right = stick(false)
	if swing_time>0:
		hero.rotation.y = atan2(-swing_dir.x,-swing_dir.y)
	elif not driving and (shooting or right.length()>.2):
		var manual = aim_world(hud.get_local_mouse_position()-hud.size/2 if shooting else right)
		hero.rotation.y = atan2(-manual.x,-manual.y)
	elif walk.length()>.1 and cooldown<0 and aim_time<=0:
		hero.rotation.y = atan2(-walk.x,-walk.y)
	notice_time -= dt
	if not climbing: animate_player(dt,walk.length())
	defend(dt)
	townsfolk.tick(self,dt)
	region_tick(dt)
	if cooldown<=0 and not climbing:
		if shooting:
			fire(aim_world(hud.get_local_mouse_position()-hud.size/2))
		elif Input.is_key_pressed(KEY_SPACE):
			fire(Vector2.ZERO)
		else:
			for f in fingers.values():
				if not f.left and Time.get_ticks_msec()>=f.get("ready",0):
					var axis = stick(false)
					fire(aim_world(axis) if axis.length()>.2 else Vector2.ZERO)
					break
	if wave<=0 and enemies.size()<survival.limit():
		wave = maxf(2.7,10.-survival.day*.65)*(1. if night() else 1.35)
		spawn_local()
	for e in enemies.duplicate():
		if e.get("ram_lock",0.)>0: e.ram_lock -= dt
		if e.get("stagger",0)>0:
			e.stagger -= dt
			e.body.rotation.x = -.22+e.stagger*2.7
			continue
		var contact = survival.contact(self,e,dt)
		if contact==null: continue
		var focus = contact[0]
		var prey = contact[1]
		e.delay -= dt
		if e.delay<=0 or e.p.distance_to(e.target)<.12:
			e.target = next_step(e.p,focus)
			e.delay = .32
		var axis = e.p.direction_to(e.target)
		if not contact[2] or (not (driving and prey==null and car_distance(e.p)<.48) and e.p.distance_to(focus)>.82):
			e.p = move_actor(e.p,axis*minf(e.p.distance_to(e.target),dt*survival.pace()*(1.85 if contact[2] else 1.39)),e.body)
			if not e.has("approach") and survival.protected_area(self,e.p):
				survival.remove(self,e)
				continue
			e.body.position = pos(e.p)
			stride(e.body,dt,axis.length())
			e.body.rotation.y = atan2(-axis.x,-axis.y)
		else:
			stride(e.body,0,0)
			shamble(e.body,0,true)
			e.body.rotation.y = atan2(e.p.x-focus.x,e.p.y-focus.y)
			if prey==null:
				if grace<=0 and result=="":
					searching = null
					if driving: fleet.damage(self,4)
					else:
						hp -= maxi(1,10+survival.damage()-protection()-(5 if inherited(2) else 2 if talent(3) else 0)-skills.block_hit())
						if randf()<.18: survival.infected = true
					grace = .75
					if hp<=0:
						if succession.pass_on(self): return
						result = "SIGNAL LOST"
				continue
			if prey.has("faction"):
				if prey.hit<=0:
					prey.hp -= 1
					prey.hit = 1.2
					if prey.hp<=0: townsfolk.down(self,prey)
				continue
			if prey.hit<=0:
				prey.hp -= (10 if prey.bio.perk==2 else 15)+survival.damage()-skills.block_hit(prey)
				if prey.joined and randf()<.2: prey.life.infected = true
				prey.hit = .9
				if prey.hp<=0:
					prey.body.visible = false
					prey.down = 18.0

	hud.queue_redraw()

	if auto_save:
		save_timer -= dt
		if result!="":
			if FileAccess.file_exists(slot): DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
			auto_save = false
		elif save_timer<=0: checkpoint()

var ui_font = preload("res://thai.gd").make()

func label_at(p,txt,size,color):
	txt = thai(txt)
	hud.draw_string_outline(ui_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color("101918ab"))
	hud.draw_string(ui_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_hud():
	if waiting:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("09161bee"))
		hud.draw_string(ui_font,hud.size/2-Vector2(320,89),"พักเกม",HORIZONTAL_ALIGNMENT_CENTER,640,38,Color.WHITE)
		var ok = save_status=="SAVED"
		hud.draw_string(ui_font,hud.size/2-Vector2(320,31),"บันทึกเกมแล้ว" if ok else "ยังบันทึกไม่สำเร็จ",HORIZONTAL_ALIGNMENT_CENTER,640,21,Color("96e4ca"))
		chip(pause_rect(0),"เล่นต่อ")
		if ok: chip(pause_rect(1),"กลับหน้าแรก")
		transfer.draw(self)
		return
	if journey.choosing or journey.talking!=null:
		journey.draw(self)
		if journey.choosing and not journey.confirm: transfer.draw(self)
		return
	if team_open:
		draw_team()
		return
	if pack or opened!=null:
		draw_bag()
		return
	if managing:
		draw_fort()
		return
	var center = hud.size/2
	var gold = Color("ffd16b")
	var mint = Color("76d4bc")
	var ink = Color("10212aea")
	var target = camp
	draw_camp_hint()
	if current_room==null: label_at(camera.unproject_position(pos(HOME,1.9))-Vector2(34,0),"RELAY",21,mint)
	if camp==HOME:
		target = closest_shelter()
		if not forts[target].fixed: target = gate(target)+Vector2.DOWN
	var contact = radio_contact()
	if contact!=null and city.target==null:
		target = city.surface(contact.p)
		var dist = city.surface(player).distance_to(target)
		if dist<3.5 and room_at(player)==room_at(contact.p): radio_id = -1
		else: label_at(Vector2(29,406),"วิทยุ • "+contact.title+"  %d ม."%roundi(dist),18,Color("d3c0ff"))
	if city.target!=null: target = city.target+Vector2(0,city.buildings[city.target].z+.4)
	if city.upstairs(player):
		var level = city.levels[current_room]
		target = current_room+Vector2(1-level.x,level.z-2)
	var v = (camera.unproject_position(pos(target))-center).normalized()
	var tip = center+v*102
	var tint = gold if survival.raid_time>0 else mint
	hud.draw_colored_polygon(PackedVector2Array([tip,tip-v*23+v.orthogonal()*11,tip-v*23-v.orthogonal()*11]),tint)
	draw_shots()
	stock.indicators(self)
	hud.draw_rect(Rect2(24,22,265,80),ink)
	label_at(Vector2(34,57),people[0].name+"   •   ชีวิต %d"%hp,20,Color.WHITE)
	hud.draw_rect(Rect2(42,73,226,10),Color("354448"))
	hud.draw_rect(Rect2(42,73,226.*maxf(0,hp)/skills.max_hp(self),10),mint if grace<.5 else Color.SALMON)
	hud.draw_rect(Rect2(hud.size.x-302,22,278,64),ink)
	var status = "ค้นหาฐาน" if camp==HOME else "ฐาน  /  "+shelters[camp]
	if survival.raid_time>0: status = "ฐานถูกบุก • %d วิ."%ceili(survival.raid_time)
	elif survival.inside(self,player): status = "เขตปลอดภัย • "+shelters[camp]
	label_at(Vector2(hud.size.x-289,63),status,20,tint)
	if survival.infected: label_at(Vector2(35,104),"ติดเชื้อ • ต้องใช้ยา 1 ชุด",16,Color.SALMON)
	for left in [true,false]:
		var anchor = Vector2(146 if left else hud.size.x-146,hud.size.y-145)
		for f in fingers.values():
			if f.left==left:
				anchor = f.start
				break
		hud.draw_circle(anchor,83,Color("10212a55"))
		hud.draw_arc(anchor,83,0,TAU,64,Color("ffffff99"),3,true)
		hud.draw_circle(anchor+stick(left)*65,33,Color("ffffff45"))
		label_at(anchor+Vector2(-30,7),("ย่อง" if senses.quiet else "MOVE") if left else "โจมตี" if selected in CLOSE or mag()+ammo()==0 else "FIRE",19,Color.WHITE)
	if result=="":
		draw_supplies()
		draw_extras()
		draw_search()
	if result!="":
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),ink)
		hud.draw_string(ui_font,center-Vector2(300,24),"รอดถึงวันที่ %d"%survival.day,HORIZONTAL_ALIGNMENT_CENTER,600,48,tint)
		hud.draw_rect(restart_rect(),mint)
		label_at(center+Vector2(-74,84),"PLAY AGAIN",26,ink)

var RESCUE = Vector2(-11,-7)
var caches = {}
var cache_rooms = {}
var kits = 0
var parts = 0
var pack = false
var clinic = false
var medic
var recruited = false
var trail = []
var heal_timer = 0.0

func setup_supplies():
	medic = actor(RESCUE,true,4)
	for i in 3: add_guard(origins[i+1],people[i+1].name)
	add_guard(RESCUE,people[4].name,medic)
	for i in range(5,8): add_guard(origins[i],people[i].name)

func nearby_action():
	if driving: return "EXIT TRUCK"
	var p = nearest_loot()
	if searching!=null: return "CANCEL SEARCH"
	var flight = city.stairs(player)
	if flight!=null: return ("ขึ้น" if flight.dir>0 else "ลง")+"ชั้น "+str(city.levels[flight.to].storey+1)
	if p!=null: return ("OPEN " if caches[p].seen else "SEARCH ")+caches[p].kind

	for site in forts:
		var f = forts[site]
		if not f.fixed and player.distance_to(gate(site)+Vector2.DOWN)<1.85:
			if danger(gate(site)): return "CLEAR GATE FIRST"
			return "REPAIR GATE / %d PARTS"%f.cost if parts>=f.cost else "NEED %d PARTS"%f.cost
		if f.fixed and player.distance_to(site)<2.2:
			if camp==site: return "MANAGE BASE"
			return "CLEAR AREA FIRST" if danger(site) else "CLAIM BASE"
	if camp==HOME and not clinic and player.distance_to(camp)<2 and parts>=2:
		return "BUILD CLINIC"
	if fleet.nearest(self)!=-2: return "DRIVE"
	var people_here = near_people()
	if not people_here.is_empty(): return "คุยกับ "+people_here[0].title
	return ""

func interact():
	if opened!=null or swing_time>0: return
	aim_time = 0.0
	if searching!=null:
		searching = null
		return
	var flight = city.stairs(player)
	if not driving and flight!=null:
		city.climb(self,flight)
		return
	var nearby = nearest_loot()
	if not driving and nearby!=null:
		begin_search(nearby)
		return
	match nearby_action():
		"CLAIM BASE":
			claim(closest_shelter())
		"MANAGE BASE":
			managing = true
			shooting = false
			fingers.clear()
			hud.queue_redraw()
		var action when action.begins_with("REPAIR GATE"):
			repair(closest_shelter())
		"DRIVE","EXIT TRUCK":
			if driving:
				var door = door_point(hero)
				if door==null:
					notice = "ประตูถูกขวาง • ขยับรถก่อน"
					notice_time = 2.5
					return
				player = door
			else:
				var index = fleet.nearest(self)
				if index==-2: return
				fleet.swap(self,index)
				player = car_pos
				if fleet.hp<=0:
					notice = "รถเสีย • ใช้อะไหล่ซ่อมก่อน"
					notice_time = 3.
			velocity = Vector2.ZERO
			driving = not driving
			sync_car()
		var action when action.begins_with("คุยกับ "):
			journey.open(self,near_people()[0])
		"BUILD CLINIC":
			parts -= 2
			install_clinic()

func install_clinic():
	clinic = true
	var signpost = block(self,pos(HOME+Vector2(1.4,1),2.45),Vector3(1,.95,.2),"12634c")
	block(signpost,Vector3.ZERO,Vector3(.72,.21,.24),"ffffff")
	block(signpost,Vector3.ZERO,Vector3(.21,.72,.24),"ffffff")
	clinic_sign = signpost
	position_camp()

func store_supply(key,amount):
	if amount>0: stash[key] = stash.get(key,0)+amount

func withdraw(key,amount):
	var n = mini(stash.get(key,0),maxi(0,amount))
	if n>0:
		stash[key] -= n
		if stash[key]==0: stash.erase(key)
	return n

func stored_ammo():
	return stash.get("Pistol rounds",0)+stash.get("Rifle rounds",0)

func build_parts():
	return parts+stash.get("Parts",0)

func dose():
	if withdraw("Medkit",1)>0: return true
	if kits<1: return false
	kits -= 1
	return true

func aid(dt):
	heal_timer -= dt
	if heal_timer>0 or (hp>=skills.max_hp(self) and not survival.infected): return
	if player.distance_to(camp)<3 and (available_job(0) or (camp==HOME and clinic)):
		if survival.infected and not dose(): return
		survival.infected = false
		hp = mini(skills.max_hp(self),hp+10)
		heal_timer = .6
	elif not survival.infected and recruited and medic.visible and not driving and medic.position.distance_to(hero.position)<3 and clear_line(player,guards[3].p):
		hp = mini(skills.max_hp(self),hp+5)
		heal_timer = 3

func use_kit():
	if kits>0 and (hp<skills.max_hp(self) or survival.infected):
		hp = mini(skills.max_hp(self),hp+(64 if inherited(7) else 40))
		survival.infected = false
		kits -= 1

func toggle_pack():
	reset_bag()
	pack = not pack
	save_status = "SAVE"
	shooting = false
	fingers.clear()
	hud.queue_redraw()

func pack_button():
	return Rect2(308,22,175,76)

func use_button():
	return bag_button(0)

func action_button():
	if squad.present(self): return Rect2(hud.size.x*.5-200,hud.size.y-149,400,65)
	return Rect2(Vector2(hud.size.x/2-200,hud.size.y-112),Vector2(400,82))

func handle_ui(e):
	if extra_input(e): return true
	if not driving and searching==null and swing_time<=0:
		var talk_key = e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_T
		var talk_tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed and talk_button().has_point(e.position)
		if talk_key or talk_tap:
			var nearby = near_people()
			if not nearby.is_empty():
				journey.open(self,nearby[0])
				return true
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: equip(false)
			KEY_2: equip(true)
			KEY_3: choose_weapon(backup())
			KEY_0: choose_weapon("Fists")
			KEY_Q: cycle_weapon()
			KEY_Z: change_view()
			KEY_G: cycle_detail()
			KEY_L: toggle_lamp()
			KEY_TAB, KEY_ESCAPE: toggle_pack()
			KEY_H: use_kit()
			KEY_E:
				if not pack: interact()
		hud.queue_redraw()
	if (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT)) and e.pressed:
		if Rect2(492,22,201,66).has_point(e.position):
			pause_game()
			return true
		if not map_open and graphics_button().has_point(e.position):
			cycle_detail()
			return true
		if not map_open and torch_button().has_point(e.position):
			toggle_lamp()
			return true
		if view_button().has_point(e.position):
			change_view()
			return true
		if not driving and weapon_button().has_point(e.position):
			cycle_weapon()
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
	txt = thai(txt)
	hud.draw_rect(rect,Color("101d22db"))
	hud.draw_rect(rect,Color("e7c38066"),false,1.5)
	hud.draw_rect(Rect2(rect.position,Vector2(4,rect.size.y)),Color("e7bd71"))
	hud.draw_string(ui_font,rect.position+Vector2(0,rect.size.y/2+8),txt,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,21,Color("f2e3c7"))

func draw_supplies():
	var mint = Color("9affdf")
	draw_people()
	if not map_open: openings.draw(self)
	if not driving and searching==null and not map_open:
		var nearby = near_people()
		if not nearby.is_empty() and not nearby_action().begins_with("คุยกับ "):
			chip(talk_button(),"คุยกับ "+nearby[0].title+"  [T]")
	if nearby_action()!="":
		chip(action_button(),"[E]  "+nearby_action())
	var hour = int(clock/10)
	label_at(Vector2(510,65),"วันที่ %d  •  %02d:%02d"%[survival.day,hour,int(clock*6)%60],23,Color.WHITE)
	if pack: chip(save_button(),save_status)
	if driving: fleet.draw(self)
	else: chip(weapon_button(),thai(selected)+"    [Q]")
	chip(view_button(),str(roundi(100./zoom))+"% [Z]")
	chip(zoom_rect(0),"-")
	chip(zoom_rect(1),"+")
	chip(graphics_button(),"ภาพ "+DETAIL[quality])
	chip(torch_button(),"ไฟ "+("ปิด" if not lamp_on else "เปิด")+" [L]")
	chip(pack_button(),"กระเป๋า [Tab]")
	chip(team_button(),"ชุมชน [C]")

const ARMORY = Vector2(-14,4)
var unlocked = false
var rifle = false
var sun
var lamp = OmniLight3D.new()
var clock = 160.0
var auto_save = true
var slot = "user://island13.save"
var save_timer = 15.0
var save_status = "SAVE"

func weapon_button():
	return Rect2(hud.size.x-270,110,246,72)

func save_button():
	return bag_button(3)

func equip(use_rifle):
	choose_weapon("Rifle" if use_rifle else "Pistol")

func night():
	return clock>=180 or clock<60

func apply_light():
	var daylight = smoothstep(-.24,.24,-cos(clock*TAU/240))
	var dusk = smoothstep(.0,.85,-cos(clock*TAU/240))
	sun.light_energy = lerpf(.54,1.34,daylight)
	sun.light_color = Color("adc9ff").lerp(Color("ffb274").lerp(Color("ffedcf"),dusk),daylight)
	# Quantize sun updates to avoid rebuilding shadow maps for tiny changes.
	var arc = floorf(clampf((clock-50.)/140.,0.,1.)*96.)/96.
	var pitch = lerpf(20.,57.,sin(arc*PI))
	sun.rotation_degrees = Vector3(-pitch,-87.+arc*152.,0) if daylight>.01 else Vector3(-43,-61,0)
	sun.shadow_opacity = lerpf(.32,.78,daylight)
	camera.environment.ambient_light_energy = lerpf(.86,.72,daylight)
	camera.environment.ambient_light_color = Color("98b7e7").lerp(Color("afc5e1"),daylight)
	lamp.light_energy = (1.0-daylight)*2.48
	update_weather(daylight)

func setup_district():
	hero.add_child(lamp)
	lamp.position.y = 2.85
	lamp.omni_attenuation = .74
	lamp.omni_range = 8
	lamp.light_color = Color("ffe8bc")

func checkpoint():
	if journey.choosing or hero==null or result!="": return
	var foes = []
	for e in enemies:
		foes.append([e.p,e.hp,e.approach,e.climb] if e.has("approach") else [e.p,e.hp])
	var state = [13,player,hp,kits,parts,clinic,recruited,medic.position,trail,
		clock,unlocked,rifle,[],caches.keys(),foes,wave,heal_timer,
		[rounds,reserve,car_pos,driving,truck.rotation.y,food,energy,meals,stationed,fleet.save()],guards.map(func(g):return [g.p,g.hp,g.down,g.stock,g.ammo,g.visited,g.life,g.home,g.joined,g.order,g.need,g.watch,g.goal,g.wait,g.event_time,g.in_car,g.encounter]),loot_save(),camp,true,fort_save(),supply_time,[gear,worn,pockets,stash,xp,owned,selected,preferred,view_mode,journey.choice,skills.branches,skills.mastery,stock.counts,stock.cylinders,stock.timers,succession.retired,succession.memorial,city.visited,city.target,people[0],zoom,radio_id,radio_delay,{"stance":squad.stance,"survival":survival.save(),"groups":townsfolk.save(),"portals":openings.changed.keys()}],run_seed]
	save_timer = 15.0
	save_status = "SAVED" if store_run(state) else "SAVE FAILED"

func store_run(state):
	var file = FileAccess.open(slot+".tmp",FileAccess.WRITE)
	if not file: return false
	file.store_var(state)
	file.flush()
	var error = file.get_error()
	file.close()
	return error==OK and DirAccess.rename_absolute(ProjectSettings.globalize_path(slot+".tmp"),ProjectSettings.globalize_path(slot))==OK

func read_run():
	if not FileAccess.file_exists(slot): return []
	var file = FileAccess.open(slot,FileAccess.READ)
	if not file: return []
	var data = file.get_var(false)
	return data if data is Array and data.size()==26 and data[0]==13 else []

func restore(state):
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
	var legacy = state[24].size()<13
	for p in caches.keys():
		var key = homes.old_keys.get(p,p) if legacy else p
		if state[24].size()<24 and caches[p].room in city.avenues.additions: continue
		if state[24].size()<16 and caches[p].room in city.levels: continue
		if legacy and caches[p].kind in ["PANTRY","ENDTABLE"]: continue
		if key not in state[13]:
			open_drawer(p)
			caches.erase(p)
		elif state[19].has(key):
			open_drawer(p)
			caches[p].seen = true
			caches[p].items = state[19][key]
			caches[p].items.erase("Power cell")
	for e in enemies: e.body.queue_free()
	enemies.clear()
	car_pos = state[17][2]
	truck.rotation.y = state[17][4]
	for foe in state[14]:
		var before = enemies.size()
		var enemy = spawn(foe[0],foe.size()==4)
		if enemy!=null and foe.size()==4:
			enemy.approach = foe[2]
			enemy.climb = foe[3]
		if enemies.size()>before: enemies.back().hp = foe[1]
	wave = state[15]
	heal_timer = state[16]
	if state.size()==26:
		gear = state[24][0]
		worn = state[24][1]
		pockets = state[24][2]
		if not legacy:
			stock.counts = state[24][12]
			stock.cylinders = state[24][13]
			stock.timers = state[24][14]
		stock.expand(pockets)
		stash = state[24][3]
		xp = state[24][4]
		while xp.size()<5: xp.append(0)
		if state[24].size()>10: skills.branches = state[24][10]
		if state[24].size()>11: skills.mastery = state[24][11]
		owned = state[24][5]
		selected = state[24][6]
		preferred = state[24][7]
		view_mode = state[24][8]
		zoom = clampf(state[24][20],.5,2.2) if state[24].size()>20 else [1.,.53,1.35][view_mode]
		show_armor()
		load_forts(state[22])
		supply_time = state[23]
		camp = state[20]

		survival.secure(self)
		pockets = pockets.map(func(k):return "" if k=="Power cell" else k)
		position_camp()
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
		for i in state[18].size():
			var entry = state[18][i]
			var g = guards[i]
			g.p = entry[0]
			g.hp = entry[1]
			g.down = entry[2]
			g.stock = entry[3]
			g.ammo = entry[4]
			g.visited = entry[5]
			g.life = entry[6]
			skills.seed_member(g)
			g.home = entry[7]
			g.next = g.p
			if entry.size()>=16:
				g.joined = entry[8]
				g.order = entry[9]
				g.need = entry[10]
				g.watch = entry[11]
				g.goal = entry[12]
				g.wait = entry[13]
				g.event_time = entry[14]
				g.in_car = entry[15]
				if entry.size()>16: g.encounter = entry[16]
			else:
				g.joined = g.body!=medic or recruited
				g.order = "base" if camp!=HOME and (g.body!=medic or stationed) else "follow" if g.body==medic and recruited else "scout"
				g.need = ""
			g.body.position = pos(g.p)
			g.body.visible = g.hp>0 and not g.in_car
		succession.resume(self,state[24])
		if state[24].size()>=19:
			city.visited = state[24][17]
			city.target = state[24][18]
		if state[24].size()>22:
			radio_id = state[24][21]
			radio_delay = state[24][22]

var rounds = [0,0]
var reserve = [0,0]
var loading = 0.0
var fleet = preload("res://fleet.gd").new()
var truck = Node3D.new()
var car_pos = Vector2(4,11)
var driving = false
var food = 100.0
var energy = 100.0
var meals = 2
var stationed = false
var map_open = false

func reload_gun():
	if selected in CLOSE or swing_time>0: return
	if mag()+ammo()<=0:
		dry_switch()
		return
	if not driving and loading<=0 and mag()<stock.CAP[gun_index()] and ammo()>0:
		loading = reload_seconds()

func mark_medic():
	block(medic,Vector3(0,1.86,0),Vector3(.12,.05,.37),"ffffff")
	block(medic,Vector3(0,1.86,0),Vector3(.37,.05,.12),"ffffff")

func sync_car():
	truck.position = pos(car_pos)
	hero.visible = not driving
	if driving:
		ready_time = 0.
		motion.reset()
	for g in guards:
		if driving and g.order=="follow" and g.hp>0 and g.p.distance_to(car_pos)<6 and room_at(g.p)==null and can_board(g.p):
			g.in_car = true
			g.body.visible = false
		elif not driving and g.in_car and not g.life.has("trip"):
			var exit_point = door_point(g.body)
			if exit_point==null: continue
			g.in_car = false
			g.p = exit_point
			g.body.visible = g.hp>0
			g.body.position = pos(g.p)
	hero.position = pos(player)

func stride(body,dt,speed):
	var undead = not body.has_node("Gun")
	if not undead:
		motion.walk(self,body,dt,speed)
		return
	var phase = body.get_meta("gait",0.0)+dt*speed*7.1
	body.set_meta("moving",speed)
	body.set_meta("gait",phase)
	var lift = abs(sin(phase))*speed
	body.position.y = .034*lift
	var coat = body.get_node("Coat")
	coat.position.y = .009*sin(breath*2.4+body.get_meta("offset"))
	coat.rotation.y = -.117*sin(phase)*speed
	coat.rotation.z =  .014*cos(phase)*speed
	for i in 2:
		var leg = body.get_child(i)
		var a = phase+i*PI
		var bend = pow(maxf(0,cos(a)),1.7)*speed
		var arc = .37
		leg.rotation.x = sin(a)*speed*arc+bend*.52
		leg.get_child(1).rotation.x = -bend*.9-.09*speed
	shamble(body,phase,false)

func shamble(body,phase,strike):
	var t = breath*3.2+body.get_meta("offset")
	var push = (.5+.5*sin(t*2.25)) if strike else 0.0
	body.rotation.x = -.17-.051*sin(phase*2)-push*.14
	body.get_node("Head").rotation = Vector3(.08+.16*sin(t),.18*sin(t*.5),.17*cos(t))
	for j in 2:
		var side = j*2-1
		var reach = .42+.097*sin(t+side*1.5)+.195*push
		bend_arm(body,j,Vector3(side*.317,1.208+push*.152,-.246),Vector3(side*.203,1.212+.088*cos(t+side)+push*.255,-reach))

var walking = Vector2.ZERO

func move_member(g,d):
	var old = g.p
	g.p = move_actor(old,d,g.body)
	g.steps = g.get("steps",0.)+old.distance_to(g.p)
	if g.steps>.95:
		g.steps = 0.
		senses.noise(self,g.p,3.7)
	if not g.has("faction"): skills.award(self,2,old.distance_to(g.p)*.056,g)

func make_way(g,dt):
	if driving or walking.length_squared()<.01: return false
	var to = g.p-player
	if to.length_squared()>3.61: return false
	var dir = walking.normalized()
	if to.dot(dir)<-.06 or absf(dir.cross(to))>.79 or not clear_line(g.p,player): return false
	var side = dir.orthogonal()
	if to.dot(side)<0: side = -side
	# Probe the whole step before yielding. In narrow doorways, back
	# out along the hall until there's room to turn to one side.
	var vectors = [side,-side,(dir+side).normalized(),(dir-side).normalized(),dir]
	if g.get("sidestep",0)>0 and g.evade.dot(dir)>-.25: vectors.push_front(g.evade)
	for v in vectors:
		var span = minf(.38,dt*5.6)
		var safe = true
		for distance in [.1,.23,maxf(.34,span)]:
			var pt = g.p+v*distance
			if not floor_clear(pt) or occupied_by_actor(pt,g.body):
				safe = false
				break
		if not safe: continue
		if g.active or g.life.job>=0: end_shift(g)
		move_member(g,v*span)
		g.body.position = pos(g.p)
		g.body.rotation.y = atan2(-v.x,-v.y)
		g.repath = 0
		g.task = "หลบทาง"
		g.sidestep = .27
		g.evade = v
		if g.order=="wait": g.watch = g.p
		stride(g.body,dt,.82)
		combat_pose(g.body,false,dt)
		return true
	return false

func travel(axis,dt):
	walking = axis
	senses.quiet = not driving and (Input.is_key_pressed(KEY_SHIFT) or axis.length()<.53 and axis.length()>.1)
	if loading>0:
		loading -= dt
		if loading<=0:
			var amount = mini(ammo(),stock.CAP[gun_index()]-mag())
			charge(amount)
			if selected=="Shotgun": stock.counts.Shells -= amount
			else: reserve[int(selected=="Rifle")] -= amount
	food = maxf(0,food-dt*.42)
	if driving:
		if axis.length()>.1 or not velocity.is_zero_approx():
			drive_step(axis,dt)
			senses.engine -= dt
			if senses.engine<=0:
				senses.noise(self,player,16.)
				senses.engine = .42
		car_pos = player
		refresh_vehicle()
		truck.position = pos(player)
		for g in guards:
			if g.in_car and not g.life.has("trip"): g.p = player
	else:
		if axis.length()<=.1 and swing_time<=0:
			energy = minf(skills.max_energy(self),energy+dt*(15 if player.distance_to(camp)<3 else 7)*(1.4 if talent(5) else 1.0)*(1.+.1*skills.effect(2,2)))
		var speed = (5.0 if energy>10 and food>0 else 3.1)*(1.22 if inherited(1) else 1.16 if talent(0) else 1.0)
		if senses.quiet: speed = 1.85/maxf(.47,axis.length())
		speed *= 1.+.02*skills.effect(2,0)
		if swing_time>0: speed *= .40 if swing_key in ["Spade","Axe","Bat"] else .64
		var before = player
		player = move_actor(player,axis*dt*speed)
		var meters = before.distance_to(player)
		if meters>.001:
			senses.steps += meters
			if senses.steps>=.87:
				senses.steps = 0.
				senses.noise(self,player,1.1 if senses.quiet else 4.7)
			skills.award(self,2,meters*.056)
			energy = maxf(0,energy-(.55 if inherited(3) else 1.)*(1.-.1*skills.effect(2,1))*dt*(2 if food<25 else .9)*(1.0-.07*rank_of(xp[2])))
		stride(hero,dt,axis.length()*(.48 if swing_time>0 else 1.) if meters>.001 else 0.)

func road_clear(point):
	return room_at(point)==null and truck_clear(point,-PI/2,false)

func eat():
	if meals>0 and food<100:
		meals -= 1
		food = minf(100,food+45)
		energy = minf(skills.max_energy(self),energy+20)

func assign_medic():
	if not recruited or guards[3].in_car or driving or player.distance_to(camp)>2.5 or guards[3].p.distance_to(player)>4: return
	give_order(guards[3],"follow" if stationed else "base" if camp!=HOME else "wait")

func radar_rect():
	return Rect2(24,118,186,186)

func reload_rect():
	return Rect2(hud.size.x-270,194,246,72)

func meal_rect():
	return bag_button(1)

func duty_rect():
	return bag_button(2)

func toggle_map():
	map_open = not map_open
	fingers.clear()
	shooting = false
	hud.queue_redraw()

func extra_input(e):
	var tap = (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT)) and e.pressed
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if map_open:
		if tap and not townsfolk.select_marker(self,e.position): city.mark(self,e.position)
		if tap or key in [KEY_ESCAPE,KEY_M]: toggle_map()
		return true
	if not pack and (key==KEY_M or (tap and radar_rect().has_point(e.position))):
		toggle_map()
		return true
	if key==KEY_B:
		assign_medic()
		return true
	if key==KEY_R or (tap and reload_rect().has_point(e.position)):
		if driving:
			fleet.repair(self)
			return true
		if selected in CLOSE: return true
		reload_gun()
		return true
	return false

func draw_extras():
	var ink = Color("10212aef")
	var mint = Color("87f0cf")
	if not driving:
		var status = "RELOADING" if loading>0 else "[R]   %d  /  %d"%[mag(),ammo()]
		if selected in CLOSE:
			var stats = CLOSE[selected]
			var text_at = reload_rect()
			hud.draw_rect(text_at,Color("101d22d9"))
			label_at(text_at.position+Vector2(14,29),"ระยะ %.2f ม.   ใช้แรง %d"%[stats[0],swing_cost(stats)],17,Color("fae6ba"))
			hud.draw_rect(Rect2(text_at.position+Vector2(14,45),Vector2(216,7)),Color("32423e"))
			hud.draw_rect(Rect2(text_at.position+Vector2(14,45),Vector2(216*(1-clampf(cooldown/stats[2],0,1)),7)),mint)
		else: chip(reload_rect(),"หมด • "+thai(backup()) if mag()+ammo()==0 else status)
		if current_room==null:
			if truck.visible: label_at(camera.unproject_position(pos(car_pos,2.13))-Vector2(36,0),fleet.NAMES[fleet.kind],19,mint)
			for c in fleet.parked:
				if c.node.visible and c.p.distance_squared_to(player)<620:
					label_at(camera.unproject_position(pos(c.p,2.13))-Vector2(36,0),fleet.NAMES[c.kind],19,mint)
	else:
		label_at(hud.size/2+Vector2(-68,85),"%d กม./ชม."%roundi(velocity.length()*3.6),22,mint)
	hud.draw_rect(Rect2(24,309,186,64),ink)
	label_at(Vector2(34,334),"อาหาร     %d"%food,19,mint if food>25 else Color.SALMON)
	label_at(Vector2(34,359),"กำลัง  %d"%energy,19,mint if energy>10 else Color.SALMON)
	draw_island_map()
	if not map_open:
		draw_county()
		squad.draw(self)

func oval(parent,p,s,c):
	var obj = block(parent,p,Vector3.ONE,c)
	obj.mesh = sphere_geometry
	obj.scale = s
	return obj

func wheel(x,z,r,w,c,parent):
	var obj = block(parent,Vector3(x,.36,z),Vector3.ONE,c)
	var cyl = CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = w
	cyl.radial_segments = 14
	obj.mesh = cyl
	obj.rotation.z = PI/2

var scenery = {}
func prop(p,s,c,rot=Vector3.ZERO,round_shape=false):
	var k = c+str(round_shape)+str(Vector2i(floor((p.x+24)/48),floor((p.z+24)/48)))
	if not scenery.has(k):
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if round_shape:
			var shape = SphereMesh.new()
			shape.radial_segments = 12
			shape.rings = 6
			shape.height = 1
			mm.mesh = shape
		else:
			mm.mesh = BoxMesh.new()
		if round_shape and c in ["385539","677736","889046","294d3a","435738","61713a","798043","324535","658042","53633b","839050","3f5636"]:
			mm.mesh = botany.foliage(c)
		else: mm.mesh.material = patina(c)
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
				obstacle(Vector2(base.x,base.z),.15)
				prop(base+Vector3.UP*1.46,Vector3(.24,2.96,.26),"594532")
				for i in range(13):
					var v = Vector3(randf_range(-1,1),randf_range(-.5,1),randf_range(-1,1))
					prop(base+Vector3.UP*3.03+v,Vector3(1.8,1.64,1.79),["435738","61713a","798043","324535"].pick_random(),v,true)
				for j in range(21):
					var point = Vector3(x+side*3.3,.11,z+randf_range(-3,3))
					prop(point,Vector3(.34,randf_range(.22,.9),.45),["53633b","839050","3f5636"].pick_random(),Vector3.ZERO,true)
	for i in range(1350):
		var x = randf_range(-24,24)
		var z = [-20,-11,0,11,20].pick_random()+randf_range(-2.4,2.4)
		var point = Vector3(x,.022,z) if i%2 else Vector3(z,.022,x)
		prop(point,Vector3(randf_range(.032,.16),.014,randf_range(.061,.25)),["766649","b29c68","4c493e","736f60"].pick_random(),Vector3(0,randf()*PI,0))
	for x in [-2.22,2.22]:
		var pole = Vector3(x,0,8.36)
		obstacle(Vector2(x,8.36),.13)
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
	overgrowth()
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
	var building = city.room(point)
	if building!=null: return building
	for site in roofs:
		var delta_p = (site-point).abs()
		if delta_p.x<2.55 and delta_p.y<2.55 or delta_p.x<.51 and delta_p.y<=3.5 and point.y>site.y:
			return site
	return null

var cutaways = []
var last_focus = Vector2.INF
var cutaway_tick = 0

func update_cutaways():
	# Intersect the line from waist to orthographic camera with the
	# upper facades. Keep collision walls and navigation unchanged.
	cutaway_tick = (cutaway_tick+1)%10
	if cutaway_tick!=0 and player.distance_squared_to(last_focus)<.01: return
	last_focus = player
	for node in cutaways: node.visible = true
	cutaways.clear()
	var subjects = [player]
	for g in guards:
		if g.body.visible and g.p.distance_squared_to(player)<22. and room_at(g.p)==current_room:
			subjects.append(g.p)
	var ray = Vector2(camera.basis.z.x,camera.basis.z.z)/camera.basis.z.y
	for site in roofs.keys()+city.buildings.keys():
		if player.distance_squared_to(site)>540.: continue
		var b = city.buildings.get(site)
		var half = Vector2(3.38,3.38) if b==null else Vector2(b.x+.38,b.z+.38)
		var limit = 3.64 if b==null else 3.05*b.height+.86
		for pt in subjects:
			var start = (site-half-pt)/ray
			var end = (site+half-pt)/ray
			var wing_cover = false
			if site in city.wings:
				var low = (site+Vector2(b.x-.3,-.4)-pt)/ray
				var high = (site+Vector2(b.x+b.wing+.38,4.38)-pt)/ray
				wing_cover = maxf(0.,maxf(low.x,low.y))<minf(3.7,minf(high.x,high.y))
			if site==current_room or wing_cover or maxf(0.,maxf(start.x,start.y))<minf(limit,minf(end.x,end.y)):
				var node = roofs[site] if b==null else b.roof
				node.visible = false
				cutaways.append(node)
				break

func update_roofs():
	var entered = room_at(player)
	if entered!=current_room:
		last_focus = Vector2.INF
		if current_room in roofs: roofs[current_room].visible = true
		if current_room in city.buildings: city.buildings[current_room].roof.visible = true
		current_room = entered
		if entered in roofs: roofs[entered].visible = false
		if entered in city.buildings: city.buildings[entered].roof.visible = false
		if entered!=null and entered==city.target: city.target = null
	update_cutaways()
	camera.size = .92*zoom*(city.levels[entered].z*1.14+6. if entered in city.levels else 9.6 if entered!=null else 11.8 if camp!=HOME and player.distance_to(camp)<11 else 15.4 if SITES.any(func(p):return player.distance_to(p)<14) else 11.6)

func storefront(x,z):
	var site = Vector2(x,z)
	var origin = pos(site)
	var district = district_ids.get(site,-1)
	var roof = Node3D.new()
	add_child(roof)
	roof.position = origin
	roofs[site] = roof
	botany.verge(self,site,roof)
	var paint = ["a95339","657864","c19766","597579","aa875e"][int(abs(x+z))%5]
	var trim = "973b2a" if x*z>0 else "2a625e"
	if district>=0:
		paint = district_art.WALLS[district][district_sites[district].find(site)%2]
		trim = district_art.ACCENT[district]
	for i in range(-3,4):
		for j in range(-3,4):
			if (abs(i)==3 or abs(j)==3) and not (i==0 and j==3):
				grid.set_point_solid(Vector2i(x+i,z+j))
	for i in range(14):
		prop(origin+Vector3(0,.027,-2.6+i*.4),Vector3(5.66,.05,.394),["845e42","966d4d","a47c57"][i%3] if residential(site) else "706e61")
	prop(origin+Vector3(0,1.25,-3),Vector3(6.34,2.5,.42),paint)
	prop(origin+Vector3(-3,1.25,0),Vector3(.42,2.5,6.14),paint)
	prop(origin+Vector3(3,.24,0),Vector3(.42,.48,6.14),paint)
	block(roof,Vector3(3,1.48,0),Vector3(.42,2.02,6.14),paint)
	for side in [-1,1]:
		var offset = side*1.94
		prop(origin+Vector3(offset,.23,3),Vector3(2.44,.46,.4),paint)
		block(roof,Vector3(offset,1.47,3),Vector3(2.44,2.04,.4),paint)
		var panes = block(roof,Vector3(offset,1.42,3.22),Vector3(1.77,1.32,.06),"193539")
		if int(x+z+side)%4!=0: panes.material_override = glass
		block(roof,Vector3(offset,.72,3.32),Vector3(2.02,.103,.31),"947a54")
		for end in [-1,1]:
			block(roof,Vector3(offset+end*.92,1.41,3.27),Vector3(.08,1.417,.11),"9c8b70")
		block(roof,Vector3(side*3.17,1.258,3.231),Vector3(.146,2.52,.136),"635849")
		if int(x+z+side)%3!=0:
			for j in 2:
				var plank = block(roof,Vector3(offset,1.2+j*.48,3.33+.05*j),Vector3(2.04,.174,.07),"775339" if j==0 else "886749")
				plank.rotation.z = side*(.31 if j else -.18)
				for end in [-1,1]: block(plank,Vector3(end*.87,0,.046),Vector3(.05,.05,.018),"393632")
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
	if district>=0:
		district_art.architecture(self,roof,district,district_sites[district].find(site))
	else:
		for side in [-1,1]:
			block(roof,Vector3(side*3.17,2.68,0),Vector3(.14,.28,6.42),"a59981")
			block(roof,Vector3(0,2.68,side*3.17),Vector3(6.45,.28,.14),"a59981")
		for i in range(-5,6):
			block(roof,Vector3(.55*i,2.625,0),Vector3(.535,.045,6.1),"64665e")
		var ac = block(roof,Vector3(-1.6,2.96,-1.55),Vector3(1.63,.58,.94),"898779")
		for j in 12:
			block(ac,Vector3(-.69+j*.125,.295,0),Vector3(.078,.024,.71),"2e3330")
		for j in 2:
			block(roof,Vector3(2.43+j*.18,2.73,-1.24),Vector3(.105,.13,3.73),"8c8071")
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
	if residential(site):
		homes.porch(self,roof,3,3,2.5,posmod(int(x+z),3))
		homes.build(self,site)
	else:
		var style = posmod(int(x-z)+run_seed,3)
		furnish(site,Vector2(-2,-1 if style==0 else -2),"MEDICINE")
		furnish(site,Vector2(0,-2),"DRAWERS")
		furnish(site,Vector2(2,-2),"GUN LOCKER" if site==Vector2(-16,6) else "TOOLBOX")
		furnish(site,Vector2(-2,2 if style else 1),"AMMO")
		furnish(site,Vector2(2,1 if site==Vector2(16,6) or style==0 else 2),"AMMO")
		city.desk(self,site+Vector2(1 if style==1 else -1,1 if style==0 else 0),style!=2)
		for j in 3:
			prop(pos(site+Vector2(-1.91,0),.26+j*.44),Vector3(.77,.063,.61),"77533b")
		grid.set_point_solid(Vector2i(site+Vector2(-2,0)))

var stock = preload("res://stock.gd").new()
var homes = preload("res://homes.gd").new()

func furnish(site,offset,kind):
	var p = site+offset
	grid.set_point_solid(Vector2i(p))
	var tall = kind in ["FRIDGE","GUN LOCKER","MEDICINE"]
	var h = 1.68 if tall else .49 if kind in ["NIGHTSTAND","ENDTABLE"] else .80 if kind=="VANITY" else .86
	var frame = "d2cdb6" if kind in ["FRIDGE","MEDICINE"] else "845337" if kind in ["DRAWERS","NIGHTSTAND","ENDTABLE","PANTRY"] else "69837b" if kind=="VANITY" else "394949"
	var base = pos(p,.06)
	var small = kind in ["NIGHTSTAND","ENDTABLE","DRAWERS"]
	var bottom = .17 if small else .035
	prop(base+Vector3(0,(h+bottom)/2,0),Vector3(.89,h-bottom,.784),frame)
	prop(base+Vector3(0,h+.02,0),Vector3(.965,.065,.848),"a98258" if small else "d8d6bb" if kind=="FRIDGE" else "65675b")
	var unit = Node3D.new()
	add_child(unit)
	unit.position = base
	if kind in ["FRIDGE","PANTRY","VANITY"]: unit.rotation.y = -signf(offset.x)*PI*.5
	elif residential(site) and offset.y>0: unit.rotation.y = PI
	homes.detailing(self,unit,kind,h,frame)
	var face = block(unit,Vector3(0,(h+bottom)*.5,.415),Vector3(.86,h-bottom-.053,.062),frame)
	var count = 3 if kind=="DRAWERS" else 0 if kind=="FRIDGE" else 1
	for i in count:
		var y = (i+.5)*h/count-h*.5
		block(face,Vector3(0,y,.05),Vector3(.39,.045,.079),"2a3233")
		block(face,Vector3(0,y-h/count*.44,.04),Vector3(.86,.022,.018),"393531")
	if kind=="MEDICINE":
		block(face,Vector3(0,.4,.06),Vector3(.36,.098,.031),"ae3b2e")
		block(face,Vector3(0,.4,.06),Vector3(.098,.36,.031),"ae3b2e")
	if not cache_rooms.has(site): cache_rooms[site] = []
	cache_rooms[site].append(p)
	caches[p] = {"kind":kind,"room":site,"face":face,"height":h,"seen":false,"items":contents(kind)}
	if kind=="AMMO": caches[p].items["Helmet"] = 1
	if district_ids.has(site) and offset==Vector2(0,-2):
		var bonus = ["Bat","Medkit","Parts","Food","Food","Crowbar"][district_ids[site]]
		caches[p].items[bonus] = caches[p].items.get(bonus,0)+[1,2,3,2,4,1][district_ids[site]]
	if kind=="TOOLBOX":
		caches[p].items["Vest"] = 1
		caches[p].items["Axe" if site.x>0 else "Crowbar"] = 1
	if kind=="NIGHTSTAND":
		caches[p].items["Knife" if site.x>0 else "Bat"] = 1
	if kind=="AMMO" and offset.x>0 and site.x>0: caches[p].items["Pistol"] = 1
	stock.fill(self,site,p,kind)

func marker_visible(p):
	if not caches.has(p) or caches[p].seen or player.distance_to(p)>1.71: return false
	var site = caches[p].room
	return room_at(player)==site and homes.unobstructed(site,player,p) and (not city.levels.has(site) or clear_line(player,p.move_toward(player,.6)))

func nearest_loot():
	var here = room_at(player)
	var found = null
	var distance = 1.62
	if here==null: return null
	for p in cache_rooms.get(here,[]):
		if not caches.has(p) or player.distance_to(p)>=distance or (caches[p].seen and caches[p].items.is_empty()): continue
		if here in city.levels and not clear_line(player,p.move_toward(player,.6)): continue
		if homes.unobstructed(here,player,p):
			found = p
			distance = player.distance_to(p)
	return found

func open_drawer(p):
	var face = caches[p].face
	face.position.z += .21
	if caches[p].height>1:
		face.rotation.y = -.68

func shot_clear(p,outbound):
	if inside_car(p,.01): return false
	if outbound and survival.fence.get(Vector2i(p.round()))==camp:
		return not terrain.hits(p,0.) and not homes.hits(p,0.)
	return clear_at(p)

func shot_line(a,b):
	var outbound = survival.inside(self,a) and not survival.inside(self,b)
	var steps = ceili(a.distance_to(b)*8)
	for i in range(1,steps):
		if not shot_clear(a.lerp(b,float(i)/steps),outbound): return false
	return true

func clear_line(a,b):
	var steps = ceili(a.distance_to(b)*8)
	for i in range(1,steps):
		if not clear_at(a.lerp(b,float(i)/steps)) or inside_car(a.lerp(b,float(i)/steps),.01): return false
	return true

func add_guard(point,title,existing=null):
	var body = existing if existing else actor(point,true,guards.size()+1)
	guards.append({"body":body,"p":point,"title":title,"hp":100,"down":0.0,"hit":0.0,"fire":.48,"beam":0.0,"aim":point,"home":point,"wait":0.0,"task":"SCOUT","stock":0,"ammo":12,"visited":[],"goal":null,"next":point,"repath":0.0})

	init_member(guards.back(),guards.size()-1)

func rearm(g):
	if not g.joined:
		g.ammo = 12
		return
	if not survival.inside(self,g.p): return
	for key in ["Pistol rounds","Rifle rounds"]:
		g.ammo += withdraw(key,12-g.ammo)
		if g.ammo>=12: break

func defend(dt):
	if not driving and guards.any(func(g):return g.in_car and not g.life.has("trip")): sync_car()
	for g in guards:
		if g.order=="retired": continue
		if g.life.has("trip"):
			expedition.tick(self,g,dt)
			continue
		if city.upstairs(g.p) and city.room(g.p)!=city.room(player) and g.order!="wait":
			var ground = city.surface(g.p)
			var q = free_place(ground+Vector2(0,city.buildings[ground].z+1),g.body)
			if q!=null:
				g.p = q
				g.next = q
				g.body.position = pos(q)
		if city.upstairs(g.p) and g.order!="follow" and g.order!="wait" and g.hp>0:
			g.task = "รอลงบันได"
			continue
		g.beam -= dt
		g.hit -= dt
		g.fire -= dt
		if g.in_car: continue
		motion.soil(g.body,g.hp,skills.max_hp(self,g))
		if g.hp<=0:
			end_shift(g)
			g.task = "บาดเจ็บหนัก"
			g.down -= dt
			if g.down>0:
				g.body.visible = false
				continue
			g.hp = 25 if g.joined else skills.max_hp(self,g)
			g.body.visible = true
			var recovery = free_place(camp if g.order=="base" and camp!=HOME else g.watch if g.joined else g.home,g.body)
			if recovery==null:
				g.hp = 0
				g.body.visible = false
				continue
			g.p = recovery
			g.body.position = pos(g.p)
			g.goal = null
			rearm(g)

		squad.supplies(self,g,dt)
		if squad.steer(self,g,dt): continue
		if make_way(g,dt): continue
		if g.get("sidestep",0.)>0:
			g.sidestep -= dt
			stride(g.body,dt,0.)
			continue
		if g.joined and g.ammo==0: rearm(g)
		var reach = (9.6 if g.bio.perk==4 else 6.8)+(level(8)*1.5 if survival.inside(self,g.p) else 0.)+.75*skills.effect(0,0,g)
		var pick = squad.choose_target(self,g,reach)
		var foe = pick[0]
		var field = g.joined and g.order=="follow"
		if field and foe!=null and pick[1]>reach:
			g.task = "เข้าประชิดเป้าหมาย"
			combat_pose(g.body,false,dt)
			go_to(g,foe.p,dt,4.6,reach*.8)
			continue
		reach = pick[1]
		if foe!=null and g.life.job>=0: end_shift(g)
		if foe!=null and not g.joined and g.id==1 and g.encounter and reach<4.8 and g.p.distance_to(player)>2.1 and clear_line(g.p,player):
			g.task = "วิ่งหนีซอมบี้"
			combat_pose(g.body,false,0)
			go_to(g,player,dt,4.8,1.95)
			continue
		if not g.active: stride(g.body,0,0)
		if not g.active or g.life.job==8:
			var draw_gun = g.ammo>0 and (foe!=null or g.beam>-.46 and g.fire>0 and g.aim!=g.home)
			combat_pose(g.body,draw_gun,dt)
		if foe!=null and g.ammo==0 and reach<1.13:
			g.task = "กระสุนหมด • สู้ประชิด"
			g.body.rotation.y = atan2(g.p.x-foe.p.x,g.p.y-foe.p.y)
			if g.fire<=0:
				g.fire = .85*(1.-.05*rank_of(g.life.fight))
				skills.award(self,3,1,g)
				g.punch = .22
				skills.follow_through(self,g,foe,g.p,false)
				foe.hp -= 1+skills.hit_bonus(3,g)
				foe.stagger = .25+.075*skills.effect(3,2,g)
				if foe.hp<=0:
					defeated(foe,g.p.direction_to(foe.p))
			g.punch = maxf(0,g.get("punch",0.)-dt)
			bend_arm(g.body,1,Vector3(.29,1.27,-.25),Vector3(.14,1.32,-.32-.38*sin(g.punch*PI/.22)))
			continue
		if foe!=null and g.ammo==0:
			g.task = "กระสุนหมด • สู้ประชิด"
			if g.hp<35 and not field: flee(g,foe.p,dt)
			else: go_to(g,foe.p,dt,3.8,.91)
			continue
		if foe!=null and not field and g.body!=medic and not survival.inside(self,g.p) and (g.hp<40 or reach<2.15 or g.ammo==0):
			flee(g,foe.p,dt)
		if foe!=null and g.ammo>0:
			g.task = squad.TITLES[squad.stance] if field else "DEFEND" if reach>2.15 and g.hp>=40 else "RETREAT"
			var aim = g.p.direction_to(foe.p)
			g.body.rotation.y = atan2(-aim.x,-aim.y)
			if g.fire<=0:
				g.fire = (.84 if g.body!=medic else 1.25)*(1.0-.05*rank_of(g.life.shots))*(.72 if g.bio.perk==0 else 1.0)
				g.fire *= 1.-.04*skills.effect(0,1,g)
				skills.award(self,0,1,g)
				g.beam = .115
				g.aim = foe.p
				g.ammo -= 1
				blast(g.body,foe.p,true,true)
				foe.stagger = .1+.06*skills.effect(0,2,g)
				skills.follow_through(self,g,foe,g.p,true)
				foe.hp -= (2 if g.bio.perk==8 and reach<3.5 else 1)+skills.hit_bonus(0,g)
				if foe.hp<=0:
					defeated(foe,aim)
		elif foe==null:
			orders(g,dt)

func draw_people():
	for g in guards+townsfolk.people:
		if not g.body.visible or room_at(g.p)!=current_room: continue
		var point = camera.unproject_position(pos(g.p,2.37))
		var tint = Color("94ebc4") if g.joined else Color("ffcb86")
		if g.has("faction"): tint = Color("ff6861") if g in townsfolk.hostile else Color(city.avenues.COLORS[g.faction])
		hud.draw_string_outline(ui_font,point-Vector2(96,0),g.title,HORIZONTAL_ALIGNMENT_CENTER,192,18,4,Color("101918"))
		hud.draw_string(ui_font,point-Vector2(96,0),g.title,HORIZONTAL_ALIGNMENT_CENTER,192,18,tint)
		hud.draw_rect(Rect2(point+Vector2(-19,4),Vector2(.38*g.hp*(25 if g.has("faction") else 1),3)),tint)
		var desc = thai(g.task)
		var width = ui_font.get_string_size(desc,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		hud.draw_string_outline(ui_font,point+Vector2(-width/2,27),desc,HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,Color("101918"))
		label_at(point+Vector2(-width/2,27),desc,16,Color("ffe09b"))
		if g.active: hud.draw_rect(Rect2(point+Vector2(-width/2,34),Vector2(width*min(1.0,g.life.time/shift_length(g)),2)),Color("87e9bf"))
	for p in cache_rooms.get(current_room,[]):
		if marker_visible(p):
			var pt = camera.unproject_position(pos(p,caches[p].height+.29))
			hud.draw_circle(pt,6,Color("b5f6ec"))
			hud.draw_arc(pt,10,0,TAU,16,Color.WHITE,1.4,true)
	if notice_time>0:
		var line = thai(notice)
		var span = minf(hud.size.x-320,ui_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+32)
		var banner = Rect2(hud.size*.5-Vector2(span*.5,194),Vector2(span,40))
		hud.draw_rect(banner,Color("111c20ed"))
		hud.draw_string(ui_font,banner.position+Vector2(0,27),line,HORIZONTAL_ALIGNMENT_CENTER,span,20,Color("ffe293"))


var searching = null
var opened = null
var elapsed = 0.0
var duration = 0.0

func contents(kind):
	match kind:
		"FRIDGE": return {"Food":2}
		"MEDICINE": return {"Medkit":1}
		"AMMO": return {"Pistol rounds":12,"Rifle rounds":8}
		"GUN LOCKER": return {"Rifle":1,"Rifle rounds":12}
		"TOOLBOX": return {"Parts":2}
	return {"Parts":1}

func loot_save():
	var saved = {}
	for p in caches:
		if caches[p].seen: saved[p] = caches[p].items
	return saved

func begin_search(p):
	searching = p
	if not caches[p].seen: senses.noise(self,player,5.4)
	elapsed = 0
	duration = {"DRAWERS":1.5,"GUN LOCKER":3.0}.get(caches[p].kind,2.0)*(1.0-.065*rank_of(xp[1]))*(.74 if talent(1) else 1.0)*(1.-.04*skills.effect(1,0))
	if caches[p].seen: advance_search(duration)

func advance_search(dt):
	if searching==null: return
	if nearest_loot()!=searching:
		searching = null
		return
	elapsed += dt
	if elapsed<duration: return
	reset_bag()
	opened = searching
	searching = null
	if not caches[opened].seen:
		skills.award(self,1,1)
		skills.scavenge(caches[opened].items)
		open_drawer(opened)
		caches[opened].seen = true
	fingers.clear()
	shooting = false
	hud.queue_redraw()

func take(index):
	if opened==null and not near_store(): return
	var items = container_items()
	if index>=items.size(): return
	var keys = items.keys() if index<0 else [items.keys()[index]]
	for key in keys:
		var number = items[key]
		match key:
			"Helmet","Vest": gear[key] += number
			"Parts": parts += number
			"Food": meals += number
			"Medkit": kits += number
			"Pistol rounds": reserve[0] += number
			"Rifle rounds": reserve[1] += number
			_ when key in stock.STACK: stock.counts[key] += number
			_ when key in CLOSE or key in stock.GUNS:
				if not key in owned:
					owned.append(key)
					if key=="Rifle": unlocked = true
					if key in ["Rifle","Pistol"]: rounds[int(key=="Rifle")] = 8 if key=="Pistol" else 12
					if key=="Revolver": stock.cylinders[0] = 6
					if key=="Shotgun": stock.cylinders[1] = 3
					if selected=="Fists" or key=="Rifle": choose_weapon(key)
		items.erase(key)
		if key in stock.EXTRA: stock.page = int(pockets.find(key)>=16)
	notice = "ไม่พบของ" if keys.is_empty() else "เก็บแล้ว  "+", ".join(keys.map(func(k):return thai(k)))
	notice_time = 1.7
	if items.is_empty() and opened!=null:
		opened = null
	hud.queue_redraw()

func draw_search():
	var mid = hud.size/2
	if searching!=null:
		hud.draw_rect(Rect2(mid+Vector2(-186,95),Vector2(372,68)),Color("112027ef"))
		label_at(mid+Vector2(-163,126),"กำลังค้นหา    %.1f วินาที"%(duration-elapsed),22,Color.WHITE)
		hud.draw_rect(Rect2(mid+Vector2(-163,141),Vector2(326,7)),Color("405456"))
		hud.draw_rect(Rect2(mid+Vector2(-163,141),Vector2(326*elapsed/duration,7)),Color("ffcd76"))

var nav = AStarGrid2D.new()
var occupied = []
var blocked_paths = {}
var last_pose = Vector3.INF

func car_distance(p):
	return vehicle_gap(p,car_pos,truck.rotation.y) if truck.visible else INF

func inside_car(p,padding=RADIUS):
	return car_distance(p)<padding or fleet.obstacle(self,p,padding)

func outside_car(p):
	var v = (p-car_pos).rotated(truck.rotation.y)
	var sx = 1 if v.x>=0 else -1
	var sy = 1 if v.y>=0 else -1
	var exits = [Vector2(sx*1.34,v.y),Vector2(v.x,sy*2.0),Vector2(-sx*1.34,v.y),Vector2(v.x,-sy*2.0)]
	exits.sort_custom(func(a,b):return a.distance_squared_to(v)<b.distance_squared_to(v))
	for side in exits:
		var q = car_pos+side.rotated(-truck.rotation.y)
		if clear_at(q) and not inside_car(q): return q
	return safe_tile(p)

var parked_stamp = -1
var parking_cells = []

func refresh_vehicle():
	var pose = Vector3(car_pos.x,car_pos.y,truck.rotation.y)
	if last_pose==pose and parked_stamp==truck.get_instance_id(): return
	last_pose = pose
	blocked_paths.clear()
	if nav.region.size==Vector2i.ZERO:
		nav.region = grid.region
		nav.diagonal_mode = grid.diagonal_mode
		nav.update()
		for x in range(-300,301):
			for y in range(-300,301):
				var cell = Vector2i(x,y)
				if grid.is_point_solid(cell) or terrain.blocked.has(cell) or homes.blocked.has(cell): nav.set_point_solid(cell)
	for cell in occupied:
		if not grid.is_point_solid(cell) and not terrain.blocked.has(cell) and not homes.blocked.has(cell):
			nav.set_point_solid(cell,false)
	occupied.clear()
	var centers = [car_pos] if truck.visible else []
	if parked_stamp!=truck.get_instance_id() or parking_cells.is_empty():
		parked_stamp = truck.get_instance_id()
		for cell in parking_cells:
			if not grid.is_point_solid(cell) and not homes.blocked.has(cell) and not terrain.blocked.has(cell): nav.set_point_solid(cell,false)
		parking_cells.clear()
		centers.append_array(fleet.parked.filter(func(c):return c.node.visible).map(func(c):return c.p))
	for center in centers:
		for x in range(-3,4):
			for y in range(-3,4):
				var q = center.round()+Vector2(x,y)
				var cell = Vector2i(q)
				if clear_at(q) and not terrain.blocked.has(cell) and not homes.blocked.has(cell) and (car_distance(q)<.35 if center==car_pos else fleet.obstacle(self,q,.35)):
					nav.set_point_solid(cell)
					if center==car_pos: occupied.append(cell)
					else: parking_cells.append(cell)

func safe_tile(p):
	var start = Vector2i(p.round())
	if nav.region.has_point(start) and not nav.is_point_solid(start): return Vector2(start)
	var best = Vector2(start)
	var cost = INF
	for x in range(-3,4):
		for y in range(-3,4):
			var tile = start+Vector2i(x,y)
			if not nav.region.has_point(tile) or nav.is_point_solid(tile): continue
			var d = p.distance_squared_to(Vector2(tile))
			if d<cost and (inside_car(p) or clear_line(p,Vector2(tile))):
				best = Vector2(tile)
				cost = d
	return best

func route_around(start,end):
	var a = Vector2i(start)
	var b = Vector2i(end)
	var path = nav.get_point_path(a,b)
	if path.size()<3: return path
	var skip = []
	for i in range(1,mini(6,path.size()-1)):
		if occupied_by_actor(path[i],null):
			var cell = Vector2i(path[i])
			nav.set_point_solid(cell)
			skip.append(cell)
	if skip.is_empty(): return path
	var detour = nav.get_point_path(a,b)
	for cell in skip: nav.set_point_solid(cell,false)
	return path if detour.is_empty() else detour

func next_step(p,goal):
	var start = safe_tile(p)
	var end = safe_tile(goal)
	if start.distance_to(p)>.78: return start
	if nav.is_point_solid(Vector2i(start)):
		var local = (p-car_pos).rotated(truck.rotation.y)
		var edge = Vector2.RIGHT if abs(local.x)-1.56<abs(local.y)-.87 else Vector2.DOWN
		var side = -1 if local.dot(edge)<0 else 1
		var tangent = edge.rotated(-truck.rotation.y)*side
		return p+tangent if clear_line(p,p+tangent*.38) else p-tangent
	if blocked_paths.has(end): return p
	var path = route_around(start,end)
	if path.is_empty():
		blocked_paths[end] = true
		return p
	if path.size()>1: return path[1]
	if inside_car(goal): return p.move_toward(goal,.6)
	return goal if p.distance_to(goal)<1.25 else p

func flee(g,danger,dt):
	var away = danger.direction_to(g.p)
	var best = g.p
	var high = -INF
	for angle in [0,.8,-.8,1.57,-1.57,2.3,-2.3]:
		var step = away.rotated(angle)
		if not clear_line(g.p,g.p+step*.93): continue
		var score = step.dot(away)+step.dot(g.p.direction_to(camp))*.38
		if score>high:
			best = g.p+step
			high = score
	move_member(g,g.p.direction_to(best)*dt*3.45*pace(g))
	g.body.position = pos(g.p)
	g.task = "RETREAT"
	g.repath = 0
	stride(g.body,dt,1)

func survive(g,dt):
	var refuge = g.home if not g.joined else camp if camp!=HOME else g.watch

	if g.stock>=2 or g.ammo<=3 or g.hp<=55 or g.life.get("infected",false):
		g.goal = refuge
		g.task = "RETURN"
	if g.goal==null:
		var best = INF
		for site in roofs.keys()+city.buildings.keys():
			if blocked_paths.has(site+Vector2(-1,1)) or site==refuge or site in g.visited: continue
			var cost = g.p.distance_to(site)+randf_range(0,6)
			for other in guards:
				if other!=g and other.goal==site: cost += 30
			for e in enemies:
				if e.p.distance_to(site)<5: cost += 6
			if cost<best:
				g.goal = site
				best = cost
		if g.goal==null:
			g.goal = refuge
			g.visited.clear()
		g.repath = 0
	var target = g.goal if g.goal==refuge else g.goal+Vector2(-1,1)
	if g.p.distance_to(target)<.56:
		if g.goal==refuge:
			g.task = "REST"
			if not g.joined or camp==HOME:
				if not g.life.get("infected",false): g.hp = minf(skills.max_hp(self,g),g.hp+dt*12)
			rearm(g)
			if g.joined and g.stock>0:
				var found_parts = maxi(0,g.stock-1)+g.stock*skills.supplies(1,g)
				var found_food = 1+g.stock*skills.supplies(2,g)
				var found_kits = g.stock*skills.supplies(3,g)
				if camp!=HOME:
					store_supply("Food",found_food)
					store_supply("Medkit",found_kits)
					store_supply("Parts",found_parts)
				else:
					meals += found_food
					kits += found_kits
					parts += found_parts
				skills.award(self,4,g.stock,g)
				notice = g.title+" ส่งเสบียงแล้ว"
				notice_time = 2.5
			g.stock = 0
			if g.joined and camp!=HOME and (needs_care(g) or g.ammo<=3):
				give_order(g,"base")
				return
			if (not g.joined or camp==HOME) and g.hp<skills.max_hp(self,g)-1 and not g.life.get("infected",false): return
		else:
			g.task = "SEARCH"
			g.body.rotation.y = PI/2
			bend_arm(g.body,1,Vector3(.298,1.085,-.247),Vector3(.135,1.137,-.53+.127*sin(g.wait*7)))
		g.wait += dt
		if g.wait>=2.4*(1.-.06*rank_of(g.life.sense))*(1.-.04*skills.effect(1,0,g)):
			if g.goal!=refuge:
				skills.award(self,1,1,g)
				g.stock += 1
				g.visited.append(g.goal)
			g.goal = null
			g.wait = 0
		return
	g.task = "RETURN" if g.goal==refuge else "SCOUT"
	g.repath -= dt
	if g.repath<=0 or g.p.distance_to(g.next)<.14:
		g.next = next_step(g.p,target)
		if blocked_paths.has(target) and g.goal!=refuge:
			g.goal = null
			return
		g.repath = .32
	var direction = g.p.direction_to(g.next)
	move_member(g,direction*minf(g.p.distance_to(g.next),dt*(3.9 if g.order!="base" else 2.45)*pace(g)))
	g.body.position = pos(g.p)
	g.body.rotation.y = atan2(-direction.x,-direction.y)
	stride(g.body,dt,.82)

var flashes = []
var kick = 0.0
var sounds = []
var flash_light = OmniLight3D.new()

func setup_effects():
	add_child(flash_light)
	flash_light.light_color = Color("ffaf42")
	flash_light.omni_range = 3.8
	flash_light.light_energy = 0
	var rng = RandomNumberGenerator.new()
	rng.seed = 8132
	for index in 5:
		var sample = AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = 22050
		var data = PackedByteArray()
		data.resize(22050)
		var bass = 0.0
		for i in 11025:
			var t = float(i)/22050
			var noise = rng.randf_range(-1,1)
			bass = lerpf(bass,noise,.14)
			var pop = noise*exp(-t*94)*.6+sin(t*(890-315*index)*exp(-t*5))*.48*exp(-t*28)
			var tail = bass*exp(-t*(12-3*index))*.9
			if index==2:
				pop = bass*.64*sin(PI*minf(t*4.9,1))
				tail = 0.0
			if index==3:
				pop = sin(t*TAU*116.0*exp(-t*8))*.63*exp(-t*25)
				tail = bass*exp(-t*15)+noise*.35*exp(-t*96)
			if index==4:
				pop = .35*sin(t*TAU*1710.)*sin(PI*clampf(fmod(t,.16)/.095,0.,1.))
				tail = 0.
			data.encode_s16(i*2,int(clampf(pop+tail,-1,1)*30000))
		sample.data = data
		var audio = AudioStreamPlayer.new()
		audio.stream = sample
		audio.max_polyphony = 5
		add_child(audio)
		sounds.append(audio)

func blast(body,impact,hit,long_gun):
	senses.noise(self,Vector2(body.position.x,body.position.z),25. if long_gun else 19.)
	var distance = body.position.distance_to(hero.position)
	if distance>17: return
	var gun = body.get_node("Gun")
	var muzzle = gun.to_global(Vector3(0,.08,-.649 if long_gun else -.202))
	var dest = pos(impact,1.22)
	flashes.append({"at":muzzle,"end":dest,"hit":hit,"age":0.0,"strong":long_gun})
	gun.set_meta("kick",1.0)
	loadout.hands(self,body)
	flash_light.position = muzzle
	flash_light.light_energy = 3.5
	var audio = sounds[int(long_gun)]
	audio.volume_db = -6 if body==hero else -11-distance
	audio.pitch_scale = randf_range(.94,1.06)
	audio.play()

func collapse(body,direction):
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(body,"rotation:x",-1.48,.28)
	tween.tween_property(body,"position:y",.18,.28)
	var end = Vector2(body.position.x,body.position.z)+direction*.31
	if clear_at(end) and not inside_car(end):
		tween.tween_property(body,"position:x",end.x,.2)
		tween.tween_property(body,"position:z",end.y,.2)
	tween.chain().tween_interval(1.8)
	tween.chain().tween_property(body,"scale",Vector3.ONE*.01,.42)
	tween.chain().tween_callback(body.queue_free)

func update_fx(dt):
	kick = move_toward(kick,0,dt*1.6)
	flash_light.light_energy = move_toward(flash_light.light_energy,0,dt*54)
	for f in flashes.duplicate():
		f.age += dt
		if f.age>.22: flashes.erase(f)
	reset_gun(hero,dt)
	for g in guards: reset_gun(g.body,dt)

func reset_gun(body,dt):
	var gun = body.get_node("Gun")
	gun.set_meta("kick",move_toward(gun.get_meta("kick"),0.,dt*8.5))

func draw_shots():
	swing_fx()
	var axis = stick(false)
	if not driving and selected not in CLOSE and (shooting or axis.length()>.2):
		var reticle = hud.get_local_mouse_position() if shooting else hud.size/2+axis.normalized()*175
		for i in 4:
			var arm = Vector2.RIGHT.rotated(i*PI/2)
			var base = reticle+arm*(6+kick*85)
			hud.draw_line(base,base+arm*10,Color("181a17"),4,true)
			hud.draw_line(base,base+arm*10,Color("ffefc3"),2,true)
	if loading>0:
		var middle = hud.size/2+Vector2(0,42)
		var amount = 1-loading/reload_seconds()
		hud.draw_arc(middle,22,0,TAU,40,Color("142125"),6,true)
		hud.draw_arc(middle,22,-PI/2,TAU*amount-PI/2,40,Color("ffd884"),4,true)
	for f in flashes:
		var start = camera.unproject_position(f.at)
		var end = camera.unproject_position(f.end)
		var dir = start.direction_to(end)
		var age = f.age
		if age<.064:
			var scale_fx = (1-age/.065)*(1.28 if f.strong else 1)
			hud.draw_circle(start,22*scale_fx,Color("ffad3544"))
			for i in 6:
				var ray = dir.rotated(i*TAU/6)
				hud.draw_line(start,start+ray*scale_fx*(24 if i==0 else 10),Color("ffb541"),4,true)
			hud.draw_circle(start,6*scale_fx,Color("fff8cf"))
			var tip = minf(1,.46+age*18)
			hud.draw_line(start.lerp(end,tip-.26),start.lerp(end,tip),Color("ffe9aaca"),2,true)
		if age>.025:
			var t = (age-.025)/.195
			for j in 7:
				var a = dir.rotated((j-3)*.58)
				var center = end+a*t*(20+j*4)+Vector2.DOWN*t*t*19
				var tone = Color("b84732") if f.hit else Color("f6ce8e")
				tone.a = 1-t
				hud.draw_circle(center,3*(1-t),tone)
			if f.hit and age<.14:
				for i in 4:
					var mark = Vector2.ONE.rotated(i*PI/2)
					hud.draw_line(end+mark*4,end+mark*9,Color("fff1d3"),2,true)

const TOWNS = [Vector2(-88,-70),Vector2(32,-116),Vector2(105,-38),Vector2(83,81),Vector2(-41,111),Vector2(-119,28)]
const NAMES = ["ซีดาร์","เฮเวน","ไอรอนฮิลล์","ปาล์มเบย์","เวสต์ฟิลด์","โคฟ"]
var shelters = {}
var coast = PackedVector2Array()
var routes = []
var highway = {}
var camp = HOME
var clinic_sign
var flag = Node3D.new()

var sector_timer = 0.0
var groves = []

func shore(angle):
	return 260+13*sin(angle*3+.7)+8*sin(angle*7)+5*cos(angle*11)

func residential(site):
	if district_ids.has(site): return district_sites[district_ids[site]].find(site) in [0,2]
	return abs(site.x)==6 or shelters.has(site) or site.length()>25 and int(site.x+site.y)%2==0

func build_island():
	for i in 240:
		var angle = TAU*i/240
		coast.append(Vector2.from_angle(angle)*shore(angle))
	for x in range(-300,301):
		for z in range(-300,301):
			var p = Vector2(x,z)
			if p.length()>shore(p.angle())-.7: grid.set_point_solid(Vector2i(x,z))
	var ring = []
	for i in TOWNS.size():
		var town = TOWNS[i]
		ring.append(town)
		var next = TOWNS[(i+1)%6]
		ring.append((town+next)*.56)
		var start = [Vector2(-11,-20),Vector2(0,-20),Vector2(20,0),Vector2(11,20),Vector2(0,20),Vector2(-20,0)][i]
		var middle = (town+start)*.5
		var bend = (town-start).normalized().orthogonal()*13
		make_road([start,start.lerp(middle,.56)+bend,middle,middle.lerp(town,.44)-bend,town],false)
		var safe = SITES[i]
		shelters[safe] = NAMES[i]
		district_sites.append([])
		for shift in district_art.PLAN[i]:
			var site = town+Vector2(shift[0],shift[1])
			district_ids[site] = i
			district_sites[i].append(site)
			storefront(site.x,site.y)
			district_art.street_details(self,i,site)
		district_art.decorate(self,i,town)
	make_road(ring,true)
	for i in 6:
		build_fort(i)
		partitions(i)
	city.plan_city(self)
	for i in 8500:
		var extent = 184 if i<4400 else 284
		var p = Vector2(randi_range(-extent,extent),randi_range(-extent,extent))
		if i>=4400 and p.length()<171: continue
		if i<4400 and p.length()>shore(p.angle())-101.: continue
		if city.HUBS.any(func(h):return absf(p.x-h.x)<45 and absf(p.y-h.y)<35): continue
		if city.room(p)!=null or city.buildings.keys().any(func(at):return at.distance_squared_to(p)<118.): continue
		if maxf(abs(p.x),abs(p.y))<25 or p.length()>shore(p.angle())-6: continue
		if highway.has(Vector2i(p)) or not clear_at(p): continue
		var skip = false
		for t in TOWNS:
			if maxf(abs(t.x-p.x),abs(t.y-p.y))<18: skip = true
		for t in SITES:
			if p.distance_to(t)<16: skip = true
		if skip: continue
		var v = randf_range(.7,1.52)
		if i%3==0:
			rocks.append([p,.8*v])
			prop(pos(p,.16),Vector3(1.6,.65,1.3)*v,"71735f",Vector3(.13,p.x,.1),true)
		elif i%3==1 or p.y<0:
			grid.set_point_solid(Vector2i(p))
			prop(pos(p,1.4*v),Vector3(.33,2.8,.33)*v,"543f2a")
			var leaf = ["385539","677736","889046","294d3a"][i%4]
			prop(pos(p,2.7*v),Vector3(2.9,2.6,2.8)*v,leaf,Vector3(0,p.x,.12),true)
			prop(pos(p+Vector2(.62,.26),3.57*v),Vector3(2.18,2.04,2.12)*v,leaf,Vector3(.12,p.y,.1),true)
			if i%18==0: groves.append(p)
		else:
			for j in 4:
				prop(pos(p+Vector2.from_angle(j*1.5)*.4,.26),Vector3(.165,.75,.24),"979248",Vector3(.45,j*1.5,0))
	for rock in rocks: terrain.register(rock,RADIUS)
	add_child(flag)
	block(flag,Vector3(-.85,1.53,3.48),Vector3(.067,3.06,.067),"292f2c")
	block(flag,Vector3(-1.36,2.65,3.48),Vector3(1.04,.65,.06),"139777")
	block(flag,Vector3(-1.37,2.65,3.52),Vector3(.43,.104,.04),"fff7c4")
	block(flag,Vector3(-1.37,2.65,3.52),Vector3(.104,.43,.04),"fff7c4")
	flag.visible = false

func make_road(points,closed):
	var line = PackedVector2Array()
	var count = points.size()
	for i in (count if closed else count-1):
		var a = points[(i-1+count)%count] if closed or i>0 else points[i]
		var b = points[i]
		var c = points[(i+1)%count]
		var d = points[(i+2)%count] if closed or i+2<count else c
		var steps = ceili(b.distance_to(c)/1.35)
		for k in steps:
			line.append(b.cubic_interpolate(c,a,d,float(k)/steps))
	line.append(points[0] if closed else points.back())
	routes.append(line)
	var mesh = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run = 0.0
	for i in line.size():
		var pt = line[i]
		for a in range(-4,5):
			for b in range(-4,5): highway[Vector2i(pt.round())+Vector2i(a,b)] = true
		if i==0: continue
		var start = line[i-1]
		var axis = pt-start
		var n = axis.normalized().orthogonal()*3.15
		for uv in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(0,1),Vector2(1,0),Vector2(1,1)]:
			mesh.set_uv(Vector2(uv.x,run+uv.y*axis.length()))
			mesh.set_normal(Vector3.UP)
			mesh.add_vertex(pos(start+axis*uv.y+n*(uv.x*2-1),.018+routes.size()*.001))
		run += axis.length()
	var road = MeshInstance3D.new()
	road.mesh = mesh.commit()
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://highway.gdshader")
	road_surfaces.append(mat)
	road.material_override = mat
	add_child(road)

func danger(site):
	for enemy in enemies:
		if enemy.p.distance_to(site)<(forts[site].r+1 if forts.has(site) else 5.8): return true
	return false

func closest_shelter():
	var found = shelters.keys()[0]
	for p in shelters:
		if p.distance_to(player)<found.distance_to(player): found = p
	return found

func claim(site):
	if not forts.has(site) or not forts[site].fixed or camp==site or player.distance_to(site)>=2.2 or danger(site): return
	camp = site
	survival.secure(self,true)
	radio_message = ""
	radio_id = -1
	position_camp()
	for g in members():
		if g.order=="base":
			end_shift(g)
			g.goal = camp
			g.visited.clear()
			g.repath = 0
	notice = "ฐาน  /  "+shelters[site]
	notice_time = 3
	if auto_save: checkpoint()

func position_camp():
	flag.visible = camp!=HOME
	flag.position = pos(camp+Vector2(0,0.2))
	if clinic_sign: clinic_sign.visible = camp==HOME

func draw_camp_hint():
	for site in forts:
		var f = forts[site]
		var target = site if f.fixed else gate(site)
		if player.distance_to(target)>13 or site==camp: continue
		var anchor = camera.unproject_position(pos(target,3.6))
		label_at(anchor-Vector2(96,0),f.title+"  /  "+f.size,18,Color("ffe3a2"))
		if camp!=site: label_at(anchor+Vector2(-96,23),"ยึดที่ธงกลางฐาน" if f.fixed else "ซ่อมจากด้านนอก",17,Color.WHITE)

func spawn_local():
	if city.upstairs(player) or survival.protected_area(self,player) or enemies.size()>=survival.limit(): return
	for i in 14:
		var point = (player+Vector2.from_angle(randf()*TAU)*randf_range(14,20)).round()
		if not SITES.any(func(p):return point.distance_to(p)<15) and not guards.any(func(g):return g.p.distance_to(point)<3.2) and clear_at(point) and not inside_car(point) and room_at(point)==null and point.distance_to(camp)>8:
			spawn(point)
			break

func region_tick(dt):
	if city.upstairs(player): return
	sector_timer -= dt
	if sector_timer>0: return
	sector_timer = 1.4
	for enemy in enemies.duplicate():
		if not enemy.has("approach") and (enemy.p.distance_to(player)>49 or survival.protected_area(self,enemy.p)):
			enemy.body.queue_free()
			enemies.erase(enemy)
	if enemies.size()<mini(6,survival.day+1) and player.distance_to(HOME)>30: spawn_local()

func draw_island_map():
	var mid = hud.size/2
	var rect = Rect2(mid-Vector2(334,334),Vector2(668,668)) if map_open else radar_rect()
	var scale_px = 1.10 if map_open else 3.65
	var origin = mid if map_open else rect.get_center()-city.surface(player)*scale_px
	var cream = Color("f6dc9e")
	var green = Color("89f2be")
	var dark = Color("10232b")
	if map_open:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("081822f8"))
		label_at(mid+Vector2(-603,-223),"เกาะคลื่นเหนือ",27,cream)
		label_at(mid+Vector2(-603,-187),"แผนที่เกาะ",17,Color("98b7ae"))
		label_at(mid+Vector2(-603,-24),"ซ่อมประตูแล้วยึดฐานที่ธง",17,green)
		label_at(mid+Vector2(-603,19),"ฐานหลัก",16,cream)
		label_at(mid+Vector2(-603,73),shelters.get(camp,"RELAY"),25,Color.WHITE)
		label_at(mid+Vector2(-603,240),"แตะเพื่อปิด   /   M",18,Color("bad1cc"))
		var legend = {"คุณ":"ffffff","รถ":"fd8258","ที่มั่น":"ffcf70","สมาชิก":"68f4ef","ผู้รอดชีวิต":"b399ff","ซอมบี้":"ff5c55","ค่ายอื่น":"68f3d8"}
		for i in legend.size():
			var point = mid+Vector2(-597+119*(i%2),-151+int(i/2)*28)
			hud.draw_circle(point,5,Color(legend.values()[i]))
			label_at(point+Vector2(12,6),legend.keys()[i],15,Color.WHITE)
		hud.draw_rect(rect,Color("103340"))
		for i in 16:
			hud.draw_line(rect.position+Vector2(i*42,0),rect.position+Vector2(i*42,668),Color("254450"),1)
			hud.draw_line(rect.position+Vector2(0,i*42),rect.position+Vector2(668,i*42),Color("254450"),1)
		var polygon = PackedVector2Array()
		for p in coast: polygon.append(origin+p*scale_px)
		hud.draw_colored_polygon(polygon,Color("445846"))
		hud.draw_polyline(polygon,Color("bcaa7b"),3,true)
		for p in groves: hud.draw_circle(origin+p*scale_px,6,Color("273f31a6"))
	else:
		hud.draw_rect(rect,Color("1d3835f5"))
	for line in routes:
		if map_open:
			var mapped = PackedVector2Array()
			for p in line: mapped.append(origin+p*scale_px)
			hud.draw_polyline(mapped,Color("25322d"),7,true)
			hud.draw_polyline(mapped,Color("d1c393"),2.6,true)
		else:
			for i in range(1,line.size()):
				var p = origin+line[i]*scale_px
				if rect.grow(-5).has_point(p): hud.draw_line(origin+line[i-1]*scale_px,p,Color("b1a47f"),5)
	for r in [-20,-11,0,11,20]:
		for axis in [Vector2.DOWN,Vector2.RIGHT]:
			var q = origin+axis*r*scale_px
			var a = q-axis.orthogonal()*21*scale_px
			var b = q+axis.orthogonal()*21*scale_px
			if rect.intersects(Rect2(a,b-a).abs().grow(1)):
				hud.draw_line(a.clamp(rect.position,rect.end),b.clamp(rect.position,rect.end),Color("97a191"),2 if map_open else 4)
	for p in roofs:
		var q = origin+p*scale_px
		if not rect.grow(-10).has_point(q): continue
		hud.draw_rect(Rect2(q-Vector2.ONE*2.7*scale_px,Vector2.ONE*5.4*scale_px),Color("6c7665"))
	city.draw(self,rect,origin,scale_px)
	for p in shelters:
		var q = origin+p*scale_px
		if rect.grow(-10).has_point(q):
			var color = green if p==camp else cream
			var contour = PackedVector2Array()
			for v in forts[p].outline: contour.append(q+v*scale_px)
			if map_open or rect.grow(-42).has_point(q):
				hud.draw_polyline(contour,color,2.2,true)
			else: hud.draw_circle(q,5,color)
			if map_open:
				var above = SITES.find(p) in [0,1,4]
				label_at(q+Vector2(-36,-21 if above else 33),shelters[p]+" / "+forts[p].size,15,color)
	for e in enemies: pin(rect,origin,e.p,scale_px,"ff5c55",3)
	for g in guards:
		if g.hp<=0 or g.in_car: continue
		if g.joined or g.id==radio_id or g.p.distance_to(player)<16:
			pin(rect,origin,g.p,scale_px,"68f4ef" if g.joined else "b399ff",5 if g.joined else 4)
			if map_open and g.id==radio_id:
				var point = origin+city.surface(g.p)*scale_px
				hud.draw_arc(point,13,0,TAU,32,Color("dbb1ff"),3,true)
				label_at(point+Vector2(16,-6),g.title,18,Color.WHITE)
	pin(rect,origin,HOME,scale_px,"6aedac",4)
	pin(rect,origin,camp,scale_px,"6aedac",6)
	for c in fleet.parked:
		if c.node.visible: pin(rect,origin,c.p,scale_px,"fd8258",4)
	if truck.visible: pin(rect,origin,car_pos,scale_px,"fd8258",4)
	pin(rect,origin,player,scale_px,"ffffff",5)
	hud.draw_rect(rect,Color("95bfae"),false,1.5)
	if map_open: townsfolk.map_panel(self,mid)

func pin(rect,origin,p,s,c,r):
	var q = origin+city.surface(p)*s
	if rect.grow(-r).has_point(q):
		hud.draw_circle(q,r+1.5,Color("152528"))
		hud.draw_circle(q,r,Color(c))

func item_art(center,key):
	hud.draw_set_transform(center,0,Vector2(.86,.86))
	var cream = Color("f5e6bf")
	var gold = Color("ffbe58")
	var dark = Color("152325")
	var edge = Color("c5d2c8")
	hud.draw_rect(Rect2(-34,-33,68,66),Color("172a2d"))
	hud.draw_rect(Rect2(-34,-33,68,66),Color("627670"),false,1)
	hud.draw_circle(Vector2(3,5),25,Color("0a161886"))
	match key:
		_ when key in stock.EXTRA: stock.icon(hud,key,edge,gold)
		"Parts":
			for i in 8:
				var axis = Vector2.RIGHT.rotated(i*PI/4)
				hud.draw_line(axis*14,axis*23,edge,8,true)
			hud.draw_arc(Vector2.ZERO,13,0,TAU,32,Color("9aafaf"),10,true)
			hud.draw_line(Vector2(-14,16),Vector2(14,-12),gold,6,true)
			hud.draw_arc(Vector2(14,-12),7,-.38,4.1,18,gold,5,true)
		"Food":
			hud.draw_rect(Rect2(-15,-20,30,41),edge)
			hud.draw_rect(Rect2(-15,-15,30,31),Color("bf552e"))
			hud.draw_rect(Rect2(-15,3,30,10),cream)
			hud.draw_circle(Vector2(0,-5),6,Color("ffb457"))
			hud.draw_line(Vector2(0,-9),Vector2(5,-14),Color("91ae59"),4)
		"Medkit":
			hud.draw_rect(Rect2(-10,-21,20,11),edge,false,4)
			hud.draw_rect(Rect2(-23,-13,46,32),Color("be4e42"))
			hud.draw_rect(Rect2(-4,-9,8,24),cream)
			hud.draw_rect(Rect2(-12,-1,24,8),cream)
		"Helmet":
			hud.draw_arc(Vector2(0,6),14,PI,TAU,24,Color("aab189"),15,true)
			hud.draw_line(Vector2(-21,5),Vector2(21,5),edge,6)
			hud.draw_line(Vector2(-15,6),Vector2(-12,17),gold,5)
		"Vest":
			for x in [-13,5]: hud.draw_rect(Rect2(x,-22,9,21),edge)
			hud.draw_rect(Rect2(-18,-11,36,31),Color("81855c"))
			for x in [-15,-4,7]: hud.draw_rect(Rect2(x,0,8,14),Color("484c38"))
		"Knife","Axe","Bat","Crowbar":
			var handle = Color("d19857") if key!="Crowbar" else Color("da5f44")
			hud.draw_line(Vector2(-17,20),Vector2(12,-14),handle,6,true)
			hud.draw_line(Vector2(-17,20),Vector2(-9,11),Color("93846d"),7,true)
			match key:
				"Axe":
					hud.draw_colored_polygon(PackedVector2Array([Vector2(4,-16),Vector2(11,-23),Vector2(26,-11),Vector2(14,1)]),edge)
					hud.draw_line(Vector2(14,1),Vector2(26,-11),cream,3,true)
				"Bat": hud.draw_line(Vector2(-1,1),Vector2(17,-20),Color("e8b771"),11,true)
				"Knife":
					hud.draw_colored_polygon(PackedVector2Array([Vector2(-8,3),Vector2(21,-23),Vector2(16,-8),Vector2(2,9)]),edge)
					hud.draw_line(Vector2(-11,-1),Vector2(6,12),gold,4,true)
				"Crowbar": hud.draw_arc(Vector2(16,-11),6,3.6,6.8,18,edge,5,true)
		"Pistol":
			hud.draw_rect(Rect2(-21,-11,43,11),edge)
			hud.draw_line(Vector2(-10,-5),Vector2(-15,18),Color("906649"),13)
			hud.draw_rect(Rect2(-7,-2,13,10),edge,false,2)
		"Rifle":
			hud.draw_line(Vector2(-26,15),Vector2(27,-14),edge,4,true)
			hud.draw_line(Vector2(-24,15),Vector2(-11,8),Color("b87e42"),11,true)
			hud.draw_line(Vector2(-8,6),Vector2(12,-5),Color("708783"),9,true)
			hud.draw_line(Vector2(4,1),Vector2(10,13),edge,6,true)
			hud.draw_line(Vector2(-9,-3),Vector2(4,-10),gold,4,true)
		_:
			var h = 29 if key=="Rifle rounds" else 19
			for x in [-13,0,13]:
				hud.draw_rect(Rect2(x-4,19-h,8,h),gold)
				hud.draw_rect(Rect2(x-5,16,10,4),cream)
				hud.draw_colored_polygon(PackedVector2Array([Vector2(x-4,19-h),Vector2(x,8-h),Vector2(x+4,19-h)]),Color("c77a49"))
	hud.draw_set_transform(Vector2.ZERO)

var SITES = [Vector2(-99,-94),Vector2(21,-140),Vector2(78,-45),Vector2(72,55),Vector2(-15,92),Vector2(-92,34)]
const TYPES = ["ค่ายป่าไม้","โรงพยาบาลสนาม","โรงถลุงเหล็ก","คลังทหาร","ไร่นา","อู่ต่อเรือ"]
const FAC = ["ห้องพยาบาล","แปลงผัก","โรงช่าง","โรงผลิตกระสุน","ลานรีไซเคิล","เสาวิทยุ","เตียงนอน","ครัวสนาม","หอสังเกตการณ์"]
const EFFECT = ["เตียงรักษา • ติดเชื้อใช้ยา 1","ผลิตอาหาร","อะไหล่ • ซ่อมรถดีขึ้น","ปืนพก ไรเฟิล ลูกซอง","อะไหล่","ค้นหาผู้รอดชีวิต","ฟื้นกำลัง","อาหารเพิ่มต่อรอบ","เพิ่มระยะยิงของยาม"]
# Pairs of adjacent cells along the inside of each perimeter. Full rooms
# and these compact plots have independent construction orders.
const PLOTS = [
	[[-5,-2]], [[-8,3],[5,-3]], [[-4,7],[2,-6],[-9,-7]],
	[[-6,-7],[5,-7],[-2,-8]], [[-6,-2]], [[-8,0],[3,-5]]
]
const BONUS = [5,0,2,3,1,4]
const PAINT = ["477870","7a8544","af632e","536272","93795b","88624c"]
var forts = {}
var managing = false
var supply_time = 0.0

func gate(site):
	return site+Vector2(0,forts[site].r)

func build_fort(i):
	var site = SITES[i]
	var tier = [0,1,2,2,0,1][i]
	var r = 6+tier*2
	var f = {"r":r,"cost":tier+2,"slots":SITES_PLAN[i].size(),"plots":PLOTS[i].size(),"size":["เล็ก","กลาง","ใหญ่"][tier],"title":TYPES[i],"fixed":false,"levels":{},"bonus":BONUS[i],"models":{}}
	forts[site] = f
	var paint = ["694a32","828775","695a4c","4a594b","836345","475d65"][i]
	# Each perimeter starts at the right gatepost and ends at the left.
	var outline = PackedVector2Array()
	for pair in SHAPES[i]: outline.append(Vector2(pair[0],pair[1]))
	f.outline = outline
	meadow(site)
	for j in outline.size()-1:
		var start = outline[j]
		var end = outline[j+1]
		var axis = end-start
		var turn = Vector3(0,-axis.angle(),0)
		var count = ceili(axis.length())
		var length = axis.length()/count
		for x in range(floori(min(start.x,end.x))-1,ceili(max(start.x,end.x))+2):
			for z in range(floori(min(start.y,end.y))-1,ceili(max(start.y,end.y))+2):
				var cell = Vector2(x,z)
				if cell.distance_to(Geometry2D.get_closest_point_to_segment(cell,start,end))<.73:
					grid.set_point_solid(Vector2i(site+cell))
					survival.fence[Vector2i(site+cell)] = site
		for n in count:
			var point = site+start+axis*n/count
			var panel = point+axis*.5/count
			var h = [1.84,1.72,2.35,2.15,1.46,1.92][i]+sin(n*21+j)*.06
			prop(pos(point,h*.54),Vector3(.15,h*1.12,.24),"403e36",turn)
			if i in [0,4]:
				for y in [.34,.83]:
					prop(pos(panel,h*y),Vector3(length+.02,.16,.18),paint,turn)
				for k in 4:
					var q = point+axis*(k+.5)/(count*4)
					prop(pos(q,h*.48),Vector3(length*.21 if i==0 else .075,h*.96,.12),paint,turn)
			else:
				prop(pos(panel,h*.5),Vector3(length,h,.24),paint,turn)
				prop(pos(panel,.25),Vector3(length,.5,.48),"545148",turn)
				for y in [.87,1.04,1.11]:
					prop(pos(panel,h*y),Vector3(length,.043,.07),"383832",turn)
				if i in [2,5]:
					for k in range(1,5):
						prop(pos(point+axis*k/(5*count),h*.52),Vector3(.043,h,.31),"524c41",turn)
	grid.set_point_solid(Vector2i(gate(site)))
	for x in [-1,1]:
		var p = gate(site)+Vector2(x*1.21,0)
		prop(pos(p,1.44),Vector3(.42,2.88,.57),"383a35")
		for j in 4: prop(pos(p,.55+j*.39),Vector3(.44,.16,.6),"d29c41")
		if i in [1,3]:
			for j in 4:
				for k in 3:
					prop(pos(p+Vector2(x*(.73+j*.73),.52+.09*k),.17+k*.255),Vector3(.93,.41,.59),"928162",Vector3(0,j*.07,0),true)
		if i!=3 and (x==1 or i!=0): continue
		var tower = site+Vector2(x*6,-8) if i==3 else site+Vector2(-1,-5)
		grid.set_point_solid(Vector2i(tower))
		for a in [-1,1]:
			for b in [-1,1]: prop(pos(tower+Vector2(a,b)*.86,1.94),Vector3(.14,3.88,.14),"403731")
		for h in [2.36,3.99]: prop(pos(tower,h),Vector3(2.46,.16,2.46),paint)
		for j in [-1,1]:
			prop(pos(tower+Vector2(j,0),2.77),Vector3(.1,.72,2),paint)
			prop(pos(tower+Vector2(0,j),2.77),Vector3(2,.72,.1),paint)
	var debris = Node3D.new()
	add_child(debris)
	debris.position = pos(gate(site))
	f.debris = debris
	for j in 7:
		block(debris,Vector3(0,.19+j*.21,.15),Vector3(2.2,.23,.33),["534032","916143","684934"][j%3]).rotation.z = sin(j*2.4)*.43
	for x in [-1,1]:
		block(debris,Vector3(x*.33,1.08,.38),Vector3(.19,2.42,.14),"c78a39").rotation.z = .87*x
	prop(pos(gate(site),2.9),Vector3(3.48,.62,.41),paint)
	var signboard = Label3D.new()
	add_child(signboard)
	signboard.font = ui_font
	signboard.text = NAMES[i]+"  //  "+f.title
	signboard.position = pos(gate(site)+Vector2(0,.23),2.91)
	signboard.pixel_size = .005
	signboard.font_size = 43
	signboard.outline_size = 8
	signboard.modulate = Color("ffe5ab")
	signboard.visibility_range_end = 50
	if i not in [0,4]:
		var surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ids = Geometry2D.triangulate_polygon(outline)
		for j in range(0,ids.size(),3):
			for k in [0,1,2]:
				surface.set_normal(Vector3.UP)
				surface.add_vertex(pos(site+outline[ids[j+k]],.042))
		var floor_node = MeshInstance3D.new()
		floor_node.mesh = surface.commit()
		add_child(floor_node)
		floor_node.material_override = patina("797162" if i!=1 else "988f7c",false,true)
	prop(pos(site+Vector2(-.93,0),1.61),Vector3(.07,3.22,.07),"393f3a")
	prop(pos(site+Vector2(-.47,0),2.82),Vector3(.91,.5,.05),paint)
	var landmark_at = site+[Vector2(-1,-5),Vector2(0,-7),Vector2(-7,-8),Vector2(6,-8),Vector2(-5,-3),Vector2(-7,-3)][i]
	grid.set_point_solid(Vector2i(landmark_at))
	if i==1:
		for span in [Vector3(2,.42,.14),Vector3(.42,2,.14)]:
			prop(pos(landmark_at,2.55),span,"c24438")
		prop(pos(landmark_at,1.15),Vector3(.16,2.3,.16),"484136")
	if i in [2,4]:
		var anchor = Node3D.new()
		add_child(anchor)
		anchor.position = pos(landmark_at)
		if i==4:
			drum(anchor,Vector3(0,1.58,0),1,3.16,"aa8356")
			drum(anchor,Vector3(0,3.6,0),1.11,.89,"72554a",.05)
		else:
			for col in 3:
				var height = 5.7-col*.94
				drum(anchor,Vector3(col,height*.5,0),.47,height,"874733",.34)
				for m in 3: drum(anchor,Vector3(col,height-.35-m*.58,0),.39,.24,"d4c4a5")
				grid.set_point_solid(Vector2i(landmark_at+Vector2(col,0)))
	if i==5:
		prop(pos(landmark_at,2),Vector3(.31,4,.31),"cd8744")
		prop(pos(landmark_at+Vector2(1.5,0),4),Vector3(5,.29,.26),"d99c42",Vector3(0,0,.22))
		prop(pos(landmark_at+Vector2(3.8,0),3.22),Vector3(.049,2.62,.049),"353533")
		prop(pos(landmark_at+Vector2(3.8,0),1.85),Vector3(.38,.43,.24),"c79737")

const SHAPES = [
	[[1,6],[4,6],[7,2],[6,-4],[1,-7],[-4,-6],[-7,-2],[-6,3],[-3,6],[-1,6]],
	[[1,8],[4,8],[4,5],[9,5],[9,-4],[4,-4],[4,-9],[-4,-9],[-4,-4],[-9,-4],[-9,5],[-4,5],[-4,8],[-1,8]],
	[[1,10],[6,10],[10,6],[10,-3],[6,-3],[6,-7],[1,-10],[-10,-10],[-10,3],[-6,3],[-6,8],[-3,10],[-1,10]],
	[[1,10],[6,10],[10,6],[10,3],[8,1],[10,-2],[10,-6],[6,-10],[-6,-10],[-10,-6],[-10,-2],[-8,1],[-10,3],[-10,6],[-6,10],[-1,10]],
	[[1,6],[8,6],[8,2],[5,-5],[-5,-6],[-8,-3],[-8,2],[-3,6],[-1,6]],
	[[1,8],[6,8],[10,3],[10,-3],[5,-6],[-5,-6],[-10,-4],[-10,4],[-6,7],[-1,8]]
]
const SITES_PLAN = [
	[[-4,0],[3,-2],[3,3]],
	[[-5,-1],[5,2],[0,-5],[-2,4]],
	[[-6,-4],[6,1],[-3,5],[3,-4],[4,7],[-6,0]],
	[[-5,-4],[5,-4],[-6,3],[6,3],[-2,7],[3,7]],
	[[1,-3],[-4,1],[5,3]],
	[[-6,2],[5,-2],[-2,-3],[4,4]]
]

func pad_at(site,n):
	var pair = SITES_PLAN[SITES.find(site)][n]
	return site+Vector2(pair[0],pair[1])

func built(f,small):
	return f.levels.keys().filter(func(id):return (id>=6)==small)

func space_full(f,k):
	return level(k)==0 and built(f,k>=6).size()>=(f.plots if k>=6 else f.slots)

func anchor_at(site,k):
	var keys = built(forts[site],k>=6)
	var i = keys.find(k) if k in keys else keys.size()
	if k<6: return pad_at(site,i)
	var pair = PLOTS[SITES.find(site)][i]
	return site+Vector2(pair[0]+.5,pair[1])

func drum(parent,p,r,h,c,top=-1):
	var node = block(parent,p,Vector3.ONE,c)
	var shape = CylinderMesh.new()
	shape.radial_segments = 20
	shape.height = h
	shape.bottom_radius = r
	shape.top_radius = top if top>=0 else r
	node.mesh = shape
	return node

func repair(site,restoring=false):
	var f = forts[site]
	if f.fixed: return
	if not restoring:
		if player.distance_to(gate(site)+Vector2.DOWN)>=1.85 or parts<f.cost or danger(gate(site)): return
		parts -= f.cost
		skills.award(self,4,4)
	f.fixed = true
	f.debris.visible = false
	var cell = Vector2i(gate(site))
	grid.set_point_solid(cell,false)
	if nav.region.has_point(cell): nav.set_point_solid(cell,false)
	blocked_paths.clear()
	for x in [-1,1]:
		var door = block(self,pos(gate(site)+Vector2(.88*x,-.57),1.14),Vector3(.16,2.28,1.14),"456258")
		for h in [-.86,.86]:
			block(door,Vector3(0,h,0),Vector3(.2,.12,1.16),"252e2a")
	if auto_save and not restoring: checkpoint()

func level(k):
	return forts[camp].levels.get(k,0) if camp!=HOME else 0

func output(k):
	var n = level(k)
	if k in [0,6,7,8]: return n
	return (n+int(forts[camp].bonus==k)) if n>0 else 0

func make_ammo(batches):
	store_supply("Pistol rounds",8*batches)
	store_supply("Rifle rounds",5*batches)
	store_supply("Shells",2*batches)

var radio_id = -1
var radio_delay = 0.
var radio_message = ""

func scan_radius():
	return [0.,110.,220.,580.][level(5)]

func scan_radio():
	if camp==HOME or level(5)==0 or radio_delay>0: return
	var list = guards.filter(func(g):return not g.joined and g.order!="retired" and g.hp>0 and city.surface(g.p).distance_to(camp)<=scan_radius())
	list.sort_custom(func(a,b):return a.p.distance_squared_to(camp)<b.p.distance_squared_to(camp))
	if list.is_empty():
		radio_message = "ไม่มีคนตอบในระยะ %d ม."%int(scan_radius())
		hud.queue_redraw()
		return
	var ids = list.map(func(g):return g.id)
	radio_id = ids[(ids.find(radio_id)+1)%ids.size()]
	var g = guards[radio_id]
	radio_message = "รับสัญญาณ • "+g.title+"  %d ม."%roundi(city.surface(g.p).distance_to(camp))
	notice = radio_message+" • ดูแผนที่ [M]"
	notice_time = 5.
	radio_delay = [0.,40.,25.,12.][level(5)]
	city.target = null
	managing = false
	if auto_save: checkpoint()
	hud.queue_redraw()

func radio_contact():
	if radio_id<0 or radio_id>=guards.size(): return null
	var g = guards[radio_id]
	return g if not g.joined and g.hp>0 and g.order!="retired" else null

func production(dt):
	radio_delay = maxf(0.,radio_delay-dt)
	if camp==HOME: return
	supply_time += dt*(1.+.04*rank_of(xp[4]))*(1.35 if inherited(5) else 1.)
	if supply_time<90: return
	supply_time -= 90
	if inherited(6): store_supply("Parts",1)
	skills.tick_base(self)
	store_supply("Food",output(1)+output(7))
	make_ammo(output(3))
	store_supply("Parts",output(4)+output(2))
	if level(0)>0: store_supply("Medkit",1+int(forts[camp].bonus==0))
	if forts[camp].levels.size()>0:
		notice = "เก็บผลผลิตเข้าคลังฐานแล้ว"
		notice_time = 2.0

func build_cost(k):
	return level(k)+2-int(forts[camp].bonus==k)

func improve(k):
	if k<0 or k>=FAC.size() or camp==HOME or player.distance_to(camp)>=2.2: return
	var f = forts[camp]
	if level(k)>=3 or build_parts()<build_cost(k) or space_full(f,k): return
	var rank = level(k)+1
	var site = anchor_at(camp,k)
	# Refuse occupied construction sites. Never bury the player or a vehicle.
	if rank==1 and (player.distance_to(site)<2.2 or inside_car(site,2.14)):
		notice = "ย้ายตัวละครหรือรถออกจากพื้นที่ก่อสร้างก่อน"
		notice_time = 3
		return
	parts -= build_cost(k)-withdraw("Parts",build_cost(k))
	skills.award(self,4,3)
	f.levels[k] = rank
	model(camp,k)
	if rank>1:
		# No changes to collision, paths, existing shifts or the old node.
		if auto_save: checkpoint()
		hud.queue_redraw()
		return
	for g in guards:
		if g.order=="retired" or g.p.distance_to(camp)>17: continue
		if not floor_clear(g.p) and not g.in_car:
			end_shift(g)
			g.p = open_spot(g.p,camp)
			g.body.position = pos(g.p)
		elif g.life.job in [6,7,8] or g.life.job==k: end_shift(g)
	reseat()
	if auto_save: checkpoint()
	hud.queue_redraw()

func model(site,k):
	var f = forts[site]
	var n = f.levels[k]
	if f.models.has(k) and is_instance_valid(f.models[k]):
		upgrade_model(f.models[k],k,n)
		return
	var root_node = Node3D.new()
	add_child(root_node)
	f.models[k] = root_node
	var anchor = anchor_at(site,k)
	root_node.position = pos(anchor,.055)
	if k>=6:
		for dx in [-.5,.5]:
			var cell = Vector2i(anchor+Vector2(dx,0))
			grid.set_point_solid(cell)
			if nav.region.has_point(cell): nav.set_point_solid(cell)
		blocked_paths.clear()
		for tier in range(1,n+1): plot_model(root_node,k,tier)
		return
	root_node.rotation.y = [.24,-.39,.53,-.33,.21,-.14][k]
	for x in range(-1,2):
		for y in range(-1,2):
			var cell = Vector2i(anchor)+Vector2i(x,y)
			grid.set_point_solid(cell)
			if nav.region.has_point(cell): nav.set_point_solid(cell)
	blocked_paths.clear()
	var t = root_node
	var iron = "454944"
	var wood = "836041"
	match k:
		0:
			for x in [-1,1]:
				var canvas = block(t,Vector3(x*.81,1.99,0),Vector3(1.99,.11,3.54),"bdba98")
				canvas.rotation.z = -x*.54
				canvas.set_meta("cover",true)
				block(t,Vector3(x*1.54,.78,0),Vector3(.07,1.56,3.34),"8e967a")
				for z in [-1,1]:
					block(t,Vector3(x*1.52,.8,z*1.7),Vector3(.085,1.6,.085),iron)
			block(t,Vector3(0,1.1,-1.62),Vector3(3.1,2.2,.09),"979676")
			for span in [Vector3(.28,.055,1.38),Vector3(1.32,.05,.27)]:
				block(t,Vector3(.81,2.09,0),span,"b33429").rotation.z = -.54
			block(t,Vector3(0,1.87,1.71),Vector3(.81,.74,.06),"dfdbc0")
			for span in [Vector3(.15,.6,.06),Vector3(.58,.15,.06)]: block(t,Vector3(0,1.87,1.75),span,"b52f2b")
		1:
			for j in 3:
				var bed = Node3D.new()
				t.add_child(bed)
				bed.position = Vector3(j*1.05-1,.12,0)
				bed.rotation.y = (j-1)*.13
				block(bed,Vector3.ZERO,Vector3(.85,.24,3.1),"523626")
				for x in [-1,1]: block(bed,Vector3(x*.43,.07,0),Vector3(.07,.28,3.14),wood)
				for m in 6:
					for l in 5:
						var leaf = oval(bed,Vector3(cos(l*1.26)*.14,.36,m*.49-1.24+sin(l*1.26)*.12),Vector3(.22,.39,.21),"64823f" if l%2 else "96a953")
						leaf.rotation = Vector3(.64,l*1.26,0)
			drum(t,Vector3(1.29,.57,-1.4),.4,1.14,"386164")
		2:
			for x in [-1,1]:
				for z in [-1,1]: block(t,Vector3(1.54*x,1.04,z*1.24),Vector3(.15,2.08+z*.42,.15),iron)
			for j in 15:
				block(t,Vector3(-1.75+j*.25,2.19,0),Vector3(.26,.09+(j%2)*.05,3.18),"9a573b" if j%4 else "86533a").rotation.x = -.17
			block(t,Vector3(0,.85,-.66),Vector3(2.98,.2,.89),wood)
			block(t,Vector3(0,.42,-.66),Vector3(2.52,.84,.7),iron)
			for j in 6: block(t,Vector3(-1.28+j*.33,1.1,-.66),Vector3(.23,.29,.24),"c88444")
			for j in 3: drum(t,Vector3(-1,.13+j*.26,.82),.51,.24,"292d2b")
			drum(t,Vector3(1.12,.55,.83),.38,1.1,"91513b")
		3:
			for j in 16:
				var a = (j+.5)*PI/16
				block(t,Vector3(1.62*cos(a),.3+1.62*sin(a),0),Vector3(.335,.13,3.48),"465b50" if j%4 else "737e6b").rotation.z = a-PI/2
			for j in 4:
				block(t,Vector3(-.97+j*.47,.48,.09),Vector3(.15,1.43,.15),wood).rotation.x = .27
			for j in 11:
				var a = j*.31
				oval(t,Vector3(cos(a)*1.44,.23,sin(a)*.67+1.04),Vector3(.74,.48,.55),"a99469")
		4:
			for j in 7:
				var a = j*2.33
				drum(t,Vector3(cos(a)*1.12,.53,sin(a)*1.12),.39,1.06,"566860" if j%2 else "8b4f38")
				drum(t,Vector3(cos(a)*1.12,1.07,sin(a)*1.12),.35,.03,iron)
			for j in 6: block(t,Vector3(0,.32+j*.24,0),Vector3(.37,.19,2.74),iron).rotation.y = j*.87
		5:
			var h = 4.3
			for j in 3:
				var a = j*TAU/3
				block(t,Vector3(cos(a)*.34,h*.5,sin(a)*.34),Vector3(.081,h,.081),"b45132")
				for m in 6:
					block(t,Vector3(cos(a)*.17,(m+.5)*h/6,sin(a)*.17),Vector3(.068,h/5,.068),iron).rotation = Vector3(.61,-a,0)
			drum(t,Vector3(0,h,0),.19,.23,"eb6429")
			drum(t,Vector3(0,h*.69,.43),.18,.44,"ede6cf",.86).rotation.x = 1.03
			block(t,Vector3(-1,.6,.76),Vector3(.82,1.2,.81),"496158")
			for j in 3: block(t,Vector3(-1,.59+j*.14,1.19),Vector3(.66,.06,.034),iron)
	if k==0:
		add_cot(t,1)
		for child in t.get_children():
			if child.position.y>1.75: child.set_meta("cover",true)
	for rank in range(2,n+1): upgrade_model(t,k,rank)

func add_cot(t,n):
	var x = [0.,-.93,.93][n-1]
	block(t,Vector3(x,.44,.15),Vector3(.8,.23,2.11),"d3e1d9")
	block(t,Vector3(x,.62,-.55),Vector3(.68,.14,.46),"ffffff")
	block(t,Vector3(x,.58,.59),Vector3(.81,.1,1.21),"5a9e98")
	for side in [-1,1]:
		block(t,Vector3(x,.2,.15+side*.86),Vector3(.72,.4,.07),"4b6362")

func plot_model(t,k,n):
	t.set_meta("tier",n)
	var h = (n-1)*.78
	match k:
		6:
			for x in [-.89,.89]:
				for z in [-.39,.39]: block(t,Vector3(x,h+.39,z),Vector3(.08,.78,.08),"754928")
			block(t,Vector3(0,h+.24,0),Vector3(1.84,.14,.83),"ab7842")
			block(t,Vector3(0,h+.38,0),Vector3(1.77,.16,.8),"dfd7bf")
			block(t,Vector3(-.62,h+.5,0),Vector3(.41,.14,.69),"fff1da")
			block(t,Vector3(.31,h+.47,0),Vector3(1.21,.1,.82),"456a79")
		7:
			if n==1:
				block(t,Vector3(0,.42,0),Vector3(1.89,.84,.83),"8d542d")
				block(t,Vector3(0,.87,0),Vector3(1.95,.09,.92),"ccc4a5")
			drum(t,Vector3((n-2)*.61,1.12,0),.27,.4,"47565c")
			drum(t,Vector3((n-2)*.61,1.33,0),.25,.04,"c8934a")
		8:
			for x in [-.8,.8]:
				for z in [-.37,.37]: block(t,Vector3(x,1.22*n-.61,z),Vector3(.12,1.22,.12),"876948")
			block(t,Vector3(0,1.22*n,0),Vector3(1.96,.13,.96),"445c52")
			drum(t,Vector3(.72,1.22*n+.16,0),.12,.22,"ffc560")

func upgrade_model(t,k,n):
	if t.get_meta("tier",1)>=n: return
	if k>=6:
		plot_model(t,k,n)
		return
	if k==0: add_cot(t,n)
	t.set_meta("tier",n)
	if n==2:
		var lamp_post = Vector3(-1.49,0,1.33)
		drum(t,lamp_post+Vector3.UP*1.21,.045,2.42,"454944")
		drum(t,lamp_post+Vector3.UP*2.47,.16,.26,"ffdf87")
	if n==3:
		var panel = block(t,Vector3(1.35,1.68,1.3),Vector3(1.45,.1,.98),"273e4e")
		panel.rotation.x = .5
		drum(t,Vector3(1.35,.82,1.3),.058,1.64,"454944")
		for j in 6: block(panel,Vector3(-.68+j*.27,.054,0),Vector3(.023,.02,1.05),"b3bfbb")
	var side = -1 if n==2 else 1
	match k:
		0:
			drum(t,Vector3(side*.52,1.08,-.86),.022,2.16,"babdbf")
			block(t,Vector3(side*.52,1.78,-.83),Vector3(.16,.28,.1),"a9c7c3")
		1:
			drum(t,Vector3(side*.52,.55,0),.042,3.0,"475552").rotation.x = PI/2
			for i in 5: drum(t,Vector3(side*.52,.63,-1.21+i*.6),.055,.19,"849799")
		2:
			block(t,Vector3(side*.88,1.39,-.88),Vector3(.42,.69,.34),"395653")
			drum(t,Vector3(side*.88,1.41,-.64),.22,.15,"afb3a7").rotation.x = PI/2
		3:
			for h in 3: block(t,Vector3(side*.87,.18+.3*h,-.73),Vector3(.74,.28,.69),"6f774b")
		4:
			oval(t,Vector3(side*.62,1.56,.2),Vector3(.76,.33,.83),"384142")
		5:
			var height = 4.3+(n-2)*.82
			drum(t,Vector3(0,height+.41,0),.053,.91,"bec0b4")
			for j in 3: block(t,Vector3(0,height+j*.26,0),Vector3(1.61-j*.31,.053,.055),"d2d2bb")
			drum(t,Vector3(0,height+.86,0),.092,.15,"f64931")

func fort_save():
	var data = {}
	for p in forts: data[p] = [forts[p].fixed,forts[p].levels]
	return data

func load_forts(data):
	for p in data:
		if data[p][0]: repair(p,true)
		forts[p].levels = data[p][1]
		for k in forts[p].levels: model(p,k)

func fort_rect(i):
	var p = hud.size/2
	if i==11: return Rect2(p+Vector2(-505,137),Vector2(400,55))
	if i>=9: return Rect2(p+Vector2(-412+(i-9)*423,225),Vector2(402,62))
	return Rect2(p+Vector2(-90,-271+i*54),Vector2(622,54))

func fort_input(e):
	var i = -1
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_1 and e.keycode<=KEY_9: i = e.keycode-KEY_1
		if e.keycode==KEY_R: i = 9
		if e.keycode==KEY_F: i = 11
		if e.keycode in [KEY_ESCAPE,KEY_E]: i = 10
	if (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed:
		for j in 12:
			if fort_rect(j).has_point(e.position): i = j
	if i<0: return
	if i==11: scan_radio()
	elif i<9: improve(i)
	elif i==10: managing = false
	elif available_job(6):
		energy = skills.max_energy(self)
		managing = false
		if auto_save: checkpoint()
	hud.queue_redraw()

func draw_fort():
	var f = forts[camp]
	var p = hud.size/2
	var mint = Color("93dbb8")
	var gold = Color("f0c47c")
	hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("070d1399"))
	hud.draw_rect(Rect2(p-Vector2(555,310),Vector2(1110,620)),Color("111e23fa"))
	label_at(p+Vector2(-516,-260),shelters[camp]+"  /  "+f.size+" • วันที่ %d"%survival.day,25,gold)
	label_at(p+Vector2(-516,-224),"ห้อง %d/%d   •   พื้นที่ %d/%d   •   อะไหล่ %d"%[built(f,false).size(),f.slots,built(f,true).size(),f.plots,build_parts()],20,mint)
	label_at(p+Vector2(-516,-191),"นอน %d/%d   •   รักษา %d/%d   •   ยา %d"%[used(6),level(6),used(0),level(0),stash.get("Medkit",0)],18,mint)
	var scale_map = 107.0/f.r
	var mid = p+Vector2(-308,-51)
	var outline = PackedVector2Array()
	for q in f.outline: outline.append(mid+q*scale_map)
	hud.draw_colored_polygon(outline,Color("294239"))
	hud.draw_polyline(outline,Color("bbac87"),4,true)
	for segment in f.dividers:
		hud.draw_rect(Rect2(mid+(segment-camp)*scale_map-Vector2.ONE*scale_map*.29,Vector2.ONE*scale_map*.58),Color("a09272"))
	for door in f.doors:
		hud.draw_circle(mid+(door-camp)*scale_map,3.5,mint)
	hud.draw_circle(mid,5,gold)
	for k in FAC.size():
		var rect = fort_rect(k)
		var v = rect.position+Vector2(8,22)
		var n = level(k)
		var full = space_full(f,k)
		var cost = build_cost(k)
		if n:
			var at = mid+(anchor_at(camp,k)-camp)*scale_map
			hud.draw_circle(at,13,Color("102329"))
			hud.draw_arc(at,13,0,TAU,32,mint,1.6,true)
			label_at(at+Vector2(-5,6),str(k+1),16,mint)
		hud.draw_line(rect.position,rect.position+Vector2(rect.size.x,0),Color("394941"))
		var detail = "ห้อง" if k<6 else "พื้นที่"
		if n: detail = "%d เตียง"%n if k in [0,6] else "ระดับ %d"%n
		label_at(v,"%d   %s  •  %s"%[k+1,FAC[k],detail],19,mint if n else Color.WHITE)
		label_at(v+Vector2(28,22),EFFECT[k]+("   /   โบนัส" if f.bonus==k else ""),16,Color("adc4ba"))
		var action = "เต็มระดับ" if n==3 else ("ห้องเต็ม" if k<6 else "พื้นที่เต็ม") if full else ("เพิ่มเตียง" if n and k in [0,6] else "อัปเกรด" if n else "สร้าง")+" / %d อะไหล่"%cost
		label_at(v+Vector2(398,11),action,18,gold if n<3 and build_parts()>=cost and not full else Color("acb4b4"))
	label_at(p+Vector2(-511,93),"เสบียงรอบถัดไปใน %d วินาที"%ceili(90-supply_time),17,mint)
	if level(5)>0:
		chip(fort_rect(11),"[F]  ค้นหาผู้รอดชีวิต   %d ม."%int(scan_radius()) if radio_delay<=0 else "รอสัญญาณ   %d วินาที"%ceili(radio_delay))
		if radio_message!="": label_at(p+Vector2(-506,121),radio_message,17,mint)
	if notice_time>0 and notice.begins_with("ย้าย"): label_at(p+Vector2(-512,211),notice,16,gold)
	chip(fort_rect(9),"[R]   นอนและบันทึก" if available_job(6) else "เตียงเต็ม" if level(6) else "สร้างเตียงนอนก่อน")
	chip(fort_rect(10),"[E]   ปิด")

func patina(color,leaf=false,yard=false):
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://patina.gdshader")
	mat.set_shader_parameter("tint",Color(color))
	mat.set_shader_parameter("leaf",leaf)
	mat.set_shader_parameter("yard",yard)
	return mat

func meadow(site):
	var rng = RandomNumberGenerator.new()
	rng.seed = int(50000+site.x*80+site.y)
	var r = forts[site].r
	var mesh = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 960:
		var a = rng.randf_range(-r-5,r+5)
		var b = rng.randf_range(-r-5,r+5)
		if Geometry2D.is_point_in_polygon(Vector2(a,b),forts[site].outline) or (abs(a)<1.35 and b>0): continue
		var local = Vector2(a,b)
		if i%38==0:
			for j in 6:
				var p = site+local+Vector2.from_angle(j)*.57
				prop(pos(p,.54),Vector3(1.3,1.48,1.3),"385539" if j%2 else "677736",Vector3(.3,j,.21),true)
		for j in 12:
			var at = pos(local+Vector2.from_angle(j*2.4)*rng.randf_range(.02,.52))
			var side = Vector3(cos(j),0,sin(j))*.038
			var tip = at+Vector3(-sin(j)*.13,rng.randf_range(.12,.57),cos(j)*.13)
			mesh.set_normal(Vector3.UP)
			mesh.set_color(Color("3a4026"))
			mesh.add_vertex(at-side)
			mesh.add_vertex(at+side)
			mesh.set_color(Color("b4a254" if i%3 else "8c9a59"))
			mesh.add_vertex(tip)
	var node = MeshInstance3D.new()
	add_child(node)
	node.position = pos(site)
	node.mesh = mesh.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat

const TH = {"RELAY":"สถานีสื่อสาร","MOVE":"เดิน","FIRE":"ยิง","PLAY AGAIN":"เริ่มใหม่","CANCEL SEARCH":"หยุดค้นหา","EXIT TRUCK":"ลงรถ","RESCUE":"ช่วยหมอ","CLEAR GATE FIRST":"กำจัดซอมบี้หน้าประตู","CLEAR AREA FIRST":"กำจัดซอมบี้ในพื้นที่","CLAIM BASE":"ยึดฐาน","MANAGE BASE":"จัดการฐาน","BUILD CLINIC":"สร้างห้องพยาบาล","DRIVE":"ขับรถ","FRIDGE":"ตู้เย็น","DRAWERS":"ลิ้นชัก","MEDICINE":"ตู้ยา","TOOLBOX":"กล่องเครื่องมือ","GUN LOCKER":"ตู้ปืน","AMMO":"ตู้กระสุน","Pistol":"ปืนพก","Helmet":"หมวกนิรภัย","Vest":"เสื้อเกราะ","Parts":"อะไหล่","Food":"อาหาร","Medkit":"ชุดปฐมพยาบาล","Pistol rounds":"กระสุนปืนพก","Rifle rounds":"กระสุนไรเฟิล","Rifle":"ปืนไรเฟิล","MEDIC":"หมอ","HELP":"ช่วยด้วย","NOK":"นก","KAI":"ไก่","MIN":"มิน","DOC":"หมอ","DEFEND":"ป้องกัน","RETREAT":"ถอย","REST":"พัก","RETURN":"กลับฐาน","SEARCH":"ค้นหา","SCOUT":"สำรวจ","TRUCK":"รถกระบะ","DRIVING":"กำลังขับรถ","MELEE":"ประชิด","RELOADING":"เติมกระสุน","RIFLE  [2]":"ไรเฟิล  [2]","PISTOL  [1]":"ปืนพก  [1]","PACK  [TAB]":"กระเป๋า [Tab]","CLOSE":"ปิด","SAVE":"บันทึก","SAVED":"บันทึกแล้ว","SAVE FAILED":"บันทึกไม่สำเร็จ","PATROL":"ลาดตระเวน","IDLE":"รอ"}
func thai(txt):
	if txt in stock.names: return stock.names[txt]
	if txt in CLOSE: return CLOSE[txt][5]
	if TH.has(txt): return TH[txt]
	if txt.begins_with("[E]  "): return "[E]  "+thai(txt.substr(5))
	if txt.begins_with("REPAIR GATE / "): return "ซ่อมประตู  /  อะไหล่ "+txt.split(" ")[3]+" ชิ้น"
	if txt.begins_with("NEED "): return "ต้องใช้อะไหล่ "+txt.split(" ")[1]+" ชิ้น"
	if txt.begins_with("SEARCH "): return "ค้น"+thai(txt.substr(7))
	if txt.begins_with("OPEN "): return "เปิด"+thai(txt.substr(5))
	return txt.replace("  NIGHT","  กลางคืน").replace("  DAY","  กลางวัน")

var gear = {"Helmet":0,"Vest":0}
var worn = []
var pockets = ["Pistol","Rifle","Medkit","Food","Pistol rounds","Rifle rounds","Parts","","Helmet","Vest","","Knife","Bat","Crowbar","Axe",""]
var stash = {}
var selection = -1
var held_slot = -1
var pointer = Vector2.ZERO
var last_tap = 0
var armor_models = {}
const BAG_KEYS = ["Medkit","Food","Parts","Pistol rounds","Rifle rounds","Helmet","Vest"]
const INFO = {"Knife":"แทงเร็ว • ใช้แรงน้อย","Bat":"ฟาดกว้าง • ผลักศัตรูถอย","Crowbar":"ตีหนัก • ทำให้ชะงัก","Axe":"ผ่าแรง • ใช้แรงมาก","Pistol":"อาวุธหลัก • ใช้กระสุนปืนพก","Rifle":"อาวุธระยะไกล • ใช้กระสุนไรเฟิล","Medkit":"รักษาการติดเชื้อและฟื้นชีวิต 40","Food":"อาหาร +45  กำลัง +20","Parts":"ใช้ซ่อมประตูและก่อสร้าง","Helmet":"ลดความเสียหายจากซอมบี้ 10%","Vest":"ลดความเสียหายจากซอมบี้ 20%","Pistol rounds":"กระสุนสำรองสำหรับปืนพก","Rifle rounds":"กระสุนสำรองสำหรับไรเฟิล"}

func page_button():
	return Rect2(hud.size/2+Vector2(-212,188),Vector2(134,52))

func turn_page():
	stock.page = 1-stock.page
	reset_bag()
	hud.queue_redraw()

func reset_bag():
	selection = -1
	held_slot = -1
	last_tap = 0

func protection():
	return int("Helmet" in worn)+2*int("Vest" in worn)

func show_armor():
	if armor_models.is_empty():
		armor_models.Helmet = oval(hero.get_node("Head"),Vector3(0,.092,.012),Vector3(.272,.176,.305),"797850")
		armor_models.Vest = oval(hero,Vector3(0,1.25,0),Vector3(.565,.55,.41),"4b503d")
	for key in armor_models: armor_models[key].visible = key in worn

func near_store():
	return not driving and camp!=HOME and player.distance_to(camp)<2.2

func container_items():
	if opened!=null: return caches[opened].items
	return stash if near_store() else {}

func carried():
	var inventory = {"Knife":int("Knife" in owned),"Bat":int("Bat" in owned),"Crowbar":int("Crowbar" in owned),"Axe":int("Axe" in owned),"Pistol":int("Pistol" in owned),"Rifle":int(unlocked),"Medkit":kits,"Food":meals,"Parts":parts,"Pistol rounds":reserve[0],"Rifle rounds":reserve[1],"Helmet":gear.Helmet,"Vest":gear.Vest}

	inventory.merge(stock.counts)
	for key in stock.EXTRA:
		if key in CLOSE or key in stock.GUNS: inventory[key] = int(key in owned)
	return inventory

func deposit(k):
	if not k in BAG_KEYS+stock.STACK or (opened==null and not near_store()): return
	var count = carried()[k]-int(k in worn)
	if count<=0: return
	var items = container_items()
	items[k] = items.get(k,0)+count
	match k:
		"Medkit": kits -= count
		"Food": meals -= count
		"Parts": parts -= count
		"Pistol rounds": reserve[0] -= count
		"Rifle rounds": reserve[1] -= count
		_ when k in stock.STACK: stock.counts[k] -= count
		_: gear[k] -= count

func bag_rect(i):
	var p = hud.size/2
	if i>=32: return Rect2(p+Vector2(-557+(i-32)*82,-128),Vector2(68,68))
	if i>=16: return Rect2(p+Vector2(227+(i-16)%4*78,-180+(i-16)/4*77),Vector2(70,70))
	if i<4: return Rect2(p+Vector2(-208+i*84,-180),Vector2(70,70))
	return Rect2(p+Vector2(-208+(i-4)%4*84,-55+(i-4)/4*77),Vector2(70,70))

func loot_rect(i):
	if i<0: return bag_button(4 if i==-1 else 7)
	return bag_rect(i+16)

func bag_button(i):
	var p = hud.size/2
	if i==7: return Rect2(p+Vector2(466,-305),Vector2(103,52))
	if i==6: return Rect2(p+Vector2(-65,188),Vector2(175,52))
	if i>=4: return Rect2(p+Vector2(223+(i-4)*158,149),Vector2(150,64))
	return Rect2(p+Vector2(-560+i*283,250),Vector2(270,56))

func slot_key(i):
	if i<0: return ""
	if i>=32:
		var name_key = ["Helmet","Vest",selected if selected!="Fists" else ""][i-32]
		return name_key if i==34 or name_key in worn else ""
	if i>=16:
		var keys = container_items().keys()
		return keys[i-16] if i-16<keys.size() else ""
	var k = pockets[stock.slot(i)]
	return k if carried().get(k,0)>int(k in worn) else ""

func activate_slot(i):
	var k = slot_key(i)
	if k=="": return
	if i>=16 and i<32:
		take(i-16)
	elif k=="Shells": reload_gun()
	elif k in stock.STACK: stock.use(self,k)
	elif k in gear:
		if k in worn: worn.erase(k)
		else: worn.append(k)
		show_armor()
	elif k in owned: choose_weapon("Fists" if i==34 else k)
	elif k=="Food": eat()
	elif k=="Medkit": use_kit()
	elif k in ["Pistol rounds","Rifle rounds"]: reload_gun()

func drop_slot(a,b):
	if a<0 or b<0 or a==b: return
	var k = slot_key(a)
	if k=="": return
	if a<16 and b<16:
		pockets[stock.slot(a)] = pockets[stock.slot(b)]
		pockets[stock.slot(b)] = k
	elif a<16 and b<32: deposit(k)
	elif a>=16 and a<32 and b<16:
		var page_before = stock.page
		take(a-16)
		stock.page = page_before
		var j = pockets.find(k)
		if j>=0:
			pockets[j] = pockets[stock.slot(b)]
			pockets[stock.slot(b)] = k
	elif a>=32 and a<34 and b<16: activate_slot(a)
	elif b==32 and k=="Helmet" or b==33 and k=="Vest" or b==34 and k in owned:
		if a<16: activate_slot(a)
	reset_bag()

func bag_action(i):
	match i:
		0: use_kit()
		1: eat()
		2: assign_medic()
		3:
			if auto_save: checkpoint()
		4: take(-1)
		5:
			for k in BAG_KEYS+stock.STACK: deposit(k)
		6:
			var counts = carried()
			var sorted = pockets.slice(4)
			sorted.sort_custom(func(a,b):return counts.get(a,0)>counts.get(b,0))
			pockets = pockets.slice(0,4)+sorted
			stock.page = 0
		7:
			opened = null
			pack = false
	reset_bag()
	hud.queue_redraw()

func bag_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		var keys = [KEY_H,KEY_F,KEY_B,KEY_NONE,KEY_E,KEY_P,KEY_T,KEY_ESCAPE]
		if e.keycode==KEY_V: turn_page()
		elif e.keycode==KEY_TAB: bag_action(7)
		elif e.keycode in keys: bag_action(keys.find(e.keycode))
		elif e.keycode>=KEY_1 and e.keycode<=KEY_9:
			var i = e.keycode-KEY_1
			if opened!=null: take(i)
			else: activate_slot(i)
		hud.queue_redraw()
		return
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		pointer = e.position
		if held_slot>=0: hud.queue_redraw()
		return
	if not (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT)): return
	pointer = e.position
	var idx = -1
	for i in 35:
		if bag_rect(i).has_point(pointer): idx = i
	if e.pressed:
		if page_button().has_point(pointer):
			turn_page()
			return
		for i in 8:
			if bag_button(i).has_point(pointer):
				bag_action(i)
				return
		held_slot = idx
		if idx>=0 and slot_key(idx)!="" and idx==selection and Time.get_ticks_msec()-last_tap<520:
			activate_slot(idx)
			reset_bag()
		else:
			selection = idx
			last_tap = Time.get_ticks_msec()
	else:
		drop_slot(held_slot,idx)
		held_slot = -1
	hud.queue_redraw()

func inspect_key():
	var key = slot_key(selection) if selection>=0 else selected
	return key if key in hand_models or key in stock.GUNS else ""

func draw_bag():
	var p = hud.size/2
	var gold = Color("f2c174")
	var mint = Color("95dbc4")
	var plain = Color("ebece2")
	hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("050b10a8"))
	var panel = Rect2(p-Vector2(590,323),Vector2(1180,646))
	hud.draw_rect(panel,Color("121d22f3"))
	hud.draw_rect(panel,Color("78847d"),false,1)
	for x in [-249,178]:
		hud.draw_line(p+Vector2(x,-230),p+Vector2(x,224),Color("435350"),1)
	label_at(p+Vector2(-555,-266),"สัมภาระ",31,gold)
	label_at(p+Vector2(-218,-267),"แตะดูข้อมูล • แตะซ้ำเพื่อใช้หรือหยิบ • ลากเพื่อย้าย",20,mint)
	label_at(p+Vector2(-555,-203),"อุปกรณ์ที่สวม",23,plain)
	label_at(p+Vector2(-209,-201),"ช่องด่วน   1–4",22,gold)
	label_at(p+Vector2(-209,-71),"กระเป๋าเป้",22,plain)
	var remote = opened!=null or near_store()
	var preview = "" if remote else inspect_key()
	label_at(p+Vector2(226,-201),thai(caches[opened].kind) if opened!=null else "คลังฐาน" if remote else "ตรวจอาวุธ" if preview!="" else "คลังอยู่ที่ธงกลางฐาน",22,gold)
	var items = container_items()
	var counts = carried()
	for i in 35:
		var rect = bag_rect(i)
		var k = slot_key(i)
		hud.draw_rect(rect,Color("213037" if i<16 else "302e29" if remote else "1b2528"))
		if k!="":
			item_art(rect.get_center(),k)
			var n = items[k] if i>=16 and i<32 else counts[k]-int(k in worn) if i<16 else 1
			if n>1: label_at(rect.end-Vector2(29,5),str(n),18,plain)
		if i>=32: label_at(rect.position-Vector2(0,10),["ศีรษะ","ลำตัว","อาวุธ"][i-32],16,mint)
		hud.draw_rect(rect,gold if i==selection else Color("536765"),false,3 if i==selection else 1)
	if opened!=null and items.is_empty(): label_at(p+Vector2(240,90),"ว่างเปล่า • ถูกค้นไปแล้ว",18,gold)
	if preview!="": armory.panel(self,p+Vector2(218,-182),preview)
	for j in 4:
		var q = p+Vector2(-555,-7+j*43)
		var value = [hp,energy,food,protection()*10][j]
		label_at(q,["ชีวิต","กำลัง","อาหาร","เกราะ"][j],19,plain)
		hud.draw_rect(Rect2(q+Vector2(70,-14),Vector2(131,11)),Color("33403f"))
		hud.draw_rect(Rect2(q+Vector2(70,-14),Vector2(131.*value/[skills.max_hp(self),skills.max_energy(self),100,100][j],11)),[Color("d26958"),mint,gold,Color("87b2dd")][j])
		label_at(q+Vector2(211,0),str(int(value)),18,plain)
	chip(page_button(),"หน้า %d/2 [V]"%(1+stock.page))
	var chosen = slot_key(selection)
	if chosen!="":
		label_at(p+Vector2(-555,176),thai(chosen),20,gold)
		label_at(p+Vector2(-555,211),INFO.get(chosen,stock.NOTES.get(chosen,"")),18,plain)
	elif remote: label_at(p+Vector2(-555,193),"ลากของข้ามฝั่งเพื่อเก็บหรือฝาก",18,mint)
	else: label_at(p+Vector2(-555,193),"แตะอาวุธเพื่อดูภาพขยาย",18,mint)
	for i in 8:
		if not remote and i in [4,5]: continue
		chip(bag_button(i),["ใช้ยา [H]","กินอาหาร [F]",("ให้หมอตาม" if stationed else "ให้หมอรอ") if recruited and not guards[3].in_car and player.distance_to(camp)<=2.5 and guards[3].p.distance_to(player)<=4 and not driving else "ไปที่ฐานพร้อมหมอ",thai(save_status),"เก็บหมด [E]","ฝากหมด [P]","จัดเรียง [T]","ปิด"][i])
	if held_slot>=0 and slot_key(held_slot)!="" and pointer.distance_to(bag_rect(held_slot).get_center())>36:
		item_art(pointer,slot_key(held_slot))

# Community routines and saved experience
var skills = preload("res://skills.gd").new()
var xp = [0,0,0.0,0,0]
var team_open = false
const DUTY = ["รักษาแผล","พรวนดิน","ตีชิ้นส่วน","จัดกระสุน","คัดเศษโลหะ","ติดต่อทางวิทยุ","พักผ่อน","กินข้าว","เฝ้าประตู"]
const ROLES = ["ลาดตระเวน","คุ้มกัน","สำรวจ","แพทย์","เกษตรกร","ช่าง","สื่อสาร"]

func rank_of(value):
	return mini(7,int(value/8.0))

func init_member(g,id):
	g.life = {"energy":float([85,75,90,89,78,17,72][id]),"food":80.0,"mood":70.0,"work":0,"shots":0,"job":-1,"time":0.0,"target":Vector2.ZERO,"focus":Vector2.ZERO,"cursor":[2,3,4,0,1,2,5][id],"preference":-1}
	g.id = id
	g.joined = false
	g.order = "free"
	g.need = ["","","food","","","med",""][id]
	g.watch = g.p
	g.event_time = 0.0
	g.encounter = false
	g.in_car = false
	if g.need=="med": g.hp = 48
	if g.need=="food": g.life.food = 14
	g.bio = people[id+1]
	g.life.shots = g.bio.shots
	g.life.work = g.bio.work
	skills.seed_member(g)
	if g.hp==100: g.hp = skills.max_hp(self,g)
	g.life.mood = g.bio.mood
	g.active = false
	g.route = PackedVector2Array()
	g.step = 0
	g.fixture = null
	g.tool = Node3D.new()
	g.body.add_child(g.tool)
	g.prop_root = Node3D.new()
	add_child(g.prop_root)
	g.arms = []
	for node in g.body.get_children():
		if node.has_meta("arm"):
			g.arms.append(node)
			node.set_meta("original",node.transform)

func talk_button():
	if squad.present(self): return Rect2(hud.size.x*.5-162,hud.size.y-214,324,58)
	return Rect2(hud.size/2+Vector2(-162,160),Vector2(324,66))

func near_people():
	var list = (guards+townsfolk.people).filter(func(g):return g.hp>0 and g not in townsfolk.hostile and g.body.visible and g.p.distance_to(player)<2.65 and clear_line(player,g.p))
	list.sort_custom(func(a,b):return a.p.distance_squared_to(player)<b.p.distance_squared_to(player))
	return list

func members():
	return guards.filter(func(g):return g.joined)

func give_order(g,order):
	if g.life.has("trip"): return
	if g.id==radio_id:
		radio_message = ""
		radio_id = -1
	end_shift(g)
	if not g.joined: skills.award(self,4,4)
	g.joined = true
	g.order = order
	g.watch = g.p
	g.goal = camp if order=="base" else null
	g.visited.clear()
	g.wait = 0
	g.next = g.p
	g.repath = 0
	g.task = {"wait":"รอที่นี่","follow":"ติดตาม","scout":"หาเสบียง","base":"กลับฐาน"}[order]
	if g.body==medic:
		recruited = true
		stationed = order in ["wait","base"]
	notice = g.title+" • "+g.task
	notice_time = 2.5
	if auto_save: checkpoint()

func go_to(g,goal,dt,speed,stop):
	if g.p.distance_to(goal)<=stop and clear_line(g.p,goal):
		stride(g.body,0,0)
		return true
	g.repath -= dt
	if g.repath<=0 or g.p.distance_to(g.next)<.12:
		g.next = goal if g.p.distance_to(goal)<5 and clear_line(g.p,goal) else next_step(g.p,goal)
		g.repath = .24
	var direction = g.p.direction_to(g.next)
	move_member(g,direction*minf(speed*dt*pace(g),g.p.distance_to(g.next)))
	g.body.position = pos(g.p)
	if direction.length_squared()>.01: g.body.rotation.y = atan2(-direction.x,-direction.y)
	stride(g.body,dt,minf(1,speed*.28))
	return false

func orders(g,dt):
	if not g.joined:
		if g.need=="med":
			g.task = "บาดเจ็บ • ต้องการยา"
			g.body.get_node("Head").rotation.x = -.37
			bend_arm(g.body,0,Vector3(-.314,1.046,-.091),Vector3(.05,1.053,-.241))
			return
		if g.id==1 and not g.encounter and g.p.distance_to(player)<9 and room_at(g.p)==null and room_at(player)==null and clear_line(player,g.p):
			g.encounter = true
			var created = 0
			for angle in [.0,.86,-.86,1.31,-1.31]:
				var p = g.p+player.direction_to(g.p).rotated(angle)*3.55
				if p.distance_to(player)<4 or not clear_at(p) or inside_car(p) or not clear_line(g.p,p): continue
				spawn(p)
				created += 1
				if created==2: break
			if created>0:
				notice = g.title+" • พวกมันตามมา!"
				notice_time = 3
				g.task = "หนีฝูงซอมบี้"
				return
		if g.p.distance_to(player)<2.32 and clear_line(player,g.p):
			g.task = "หิว • ต้องการอาหาร" if g.need=="food" else "คุยได้"
			g.body.rotation.y = atan2(g.p.x-player.x,g.p.y-player.y)
			return
		g.event_time += dt
		if g.id==1 and g.event_time<1.0:
			g.task = "ฟังเสียงปืน"
			return
		if g.id==3 and not g.encounter and g.p.distance_to(player)<15:
			g.encounter = true
			g.event_time = 0.0
			notice = g.title+" • ได้ยินไหม? ฉันอยู่ทางนี้!"
			notice_time = 3
		if g.id==3 and g.encounter and g.event_time<9:
			g.task = "ส่งสัญญาณขอความช่วยเหลือ"
			bend_arm(g.body,1,Vector3(.37,1.52,-.04),Vector3(.35+.1*sin(breath*7),1.81,-.15))
			return
		survive(g,dt)
		if g.task=="SCOUT":
			g.task = ["สำรวจถนน","วิ่งหาที่หลบ","ตามหาอาหาร","ค้นหายา","หาเมล็ดพันธุ์","หาเครื่องมือ","ตามหาวิทยุ"][g.id]
		return
	match g.order:
		"follow":
			g.task = "ติดตาม"
			var target = city.surface(player) if city.upstairs(player) and not city.upstairs(g.p) else player
			var d = g.p.distance_to(target)
			if driving:
				g.task = "ตามไปที่รถ"
				if d<3 and room_at(g.p)==null and can_board(g.p):
					g.in_car = true
					g.body.visible = false
					return
				target = safe_tile(outside_car(player+Vector2(1,0)))
			var followers = guards.filter(func(a):return a.order=="follow" and not a.in_car)
			var index = followers.find(g)
			if followers.size()>1 and d<5 and not driving:
				var place = player+Vector2.from_angle(index*2.4)*1.58
				if clear_at(place) and clear_line(player,place): target = place
			go_to(g,target,dt,6.7 if d>3.4 else 4.2,.35 if target!=player else 1.39)
		"wait":
			g.task = "รอที่นี่"
			go_to(g,g.watch,dt,3.45,.33)
		"scout":
			survive(g,dt)
		"base":
			if camp!=HOME:
				if not routine(g,dt): survive(g,dt)
			else: go_to(g,g.watch,dt,3.2,.35)

func open_spot(origin,look):
	var best = camp
	var score = INF
	for x in range(-4,5):
		for y in range(-4,5):
			var p = origin.round()+Vector2(x,y)
			if not floor_clear(p) or occupied_by_actor(p,null) or not Geometry2D.is_point_in_polygon(p-camp,forts[camp].outline): continue
			var cost = p.distance_squared_to(origin)+p.distance_to(look)*.08
			for g in guards:
				if g.life.job>=0 and g.life.target.distance_to(p)<1.3: cost += 40
			if cost<score:
				score = cost
				best = p
	return best

func canopy(on):
	if level(0)==0: return
	var tent = forts[camp].models.get(0)
	if not is_instance_valid(tent): return
	for part in tent.get_children():
		if part.has_meta("cover"): part.visible = on

func end_shift(g):
	if g.active:
		if g.life.job==0 and used(0)<=1: canopy(true)
		for limb in g.arms: limb.transform = limb.get_meta("original")
		combat_pose(g.body,false,0)
		g.body.rotation.x = 0
		g.body.rotation.z = 0
		g.body.position = pos(g.p)
		stride(g.body,0,0)
		for parent in [g.tool,g.prop_root]:
			for part in parent.get_children():
				part.queue_free()
		g.fixture = null
	g.active = false
	g.life.fed = false
	g.life.job = -1
	g.life.time = 0.0
	g.route = PackedVector2Array()
	g.step = 0
	g.repath = 0
	g.goal = null

func used(k):
	var count = 0
	for g in guards:
		if g.life.job==k and g.hp>0: count += 1
	return count

func available_job(k):
	if k in [0,6]: return used(k)<level(k)
	return level(k)>0 and used(k)==0

func needs_care(g):
	return g.life.get("infected",false) or g.hp<84

func can_treat(g):
	return available_job(0) and (not g.life.get("infected",false) or g.life.get("dosed",false) or stash.get("Medkit",0)>0)

func choose_job(g):
	var s = g.life
	if needs_care(g) and can_treat(g): return 0
	if s.energy<28 and available_job(6): return 6
	if s.food<34 and stash.get("Food",0)>0: return 7
	if s.preference==8 or (s.preference==7 and s.food<95 and stash.get("Food",0)>0) or (s.preference in range(1,7) and available_job(s.preference)): return s.preference
	if s.preference==0 and g.hp<skills.max_hp(self,g) and can_treat(g): return 0
	for offset in 5:
		var k = 1+posmod(s.cursor-1+offset,5)
		if available_job(k): return k
	return 8

func begin_shift(g,k):
	var s = g.life
	if k in [0,6]:
		var taken = []
		for other in guards:
			if other!=g and other.life.job==k: taken.append(other.life.get("bed",0))
		for i in level(k):
			if i not in taken:
				s.bed = i
				break
	var origin = camp
	var focus = camp
	if k<=6:
		focus = anchor_at(camp,k)
		origin = focus+Vector2.DOWN*2
		if k in [1,2,3,4,5]: s.cursor = k%5+1
	elif k==8:
		origin = gate(camp)+Vector2(1 if g.id%2 else -1,-2)
		focus = gate(camp)
	else:
		origin = camp+Vector2(1 if g.id%2==0 else -1,-2 if k==6 else 1)
	s.target = open_spot(origin,focus)
	s.focus = focus
	s.job = k
	s.time = 0.0
	g.step = 0
	g.route = PackedVector2Array()
	g.repath = 0.0

func shift_length(g):
	return [13.0,17.0,16.0,15.0,15.0,14.0,12.0,7.0,11.0][g.life.job]

func walk_to_duty(g,dt):
	var s = g.life
	if g.p.distance_to(s.target)<.14: return floor_clear(s.target) and not occupied_by_actor(s.target,g.body)
	g.task = "ไป"+DUTY[s.job] if g.p.distance_to(camp)<16 else "กลับฐาน"
	g.repath -= dt
	if g.route.is_empty() or g.repath<=0:
		var start = safe_tile(g.p)
		g.route = route_around(start,s.target)
		g.step = 0
		g.repath = 5.0
		if g.route.is_empty():
			end_shift(g)
			return false
	while g.step<g.route.size()-1 and g.p.distance_to(g.route[g.step])<.11: g.step += 1
	var next = g.route[g.step]
	var d = g.p.direction_to(next)
	var before = g.p
	move_member(g,d*minf(g.p.distance_to(next),dt*(2.65 if s.energy>20 else 2.06)*pace(g)))
	if before==g.p or occupied_by_actor(next,g.body): g.repath = 0
	g.body.position = pos(g.p)
	g.body.rotation.y = atan2(-d.x,-d.y)
	stride(g.body,dt,.8)
	return false

func routine(g,dt):
	var s = g.life
	if s.job>0 and needs_care(g) and can_treat(g) and survival.inside(self,g.p):
		end_shift(g)
	if s.job==0 and (level(0)==0 or (s.get("infected",false) and not s.get("dosed",false) and stash.get("Medkit",0)==0)): end_shift(g)
	if s.job==6 and level(6)==0: end_shift(g)
	if s.job<0:
		if g.p.distance_to(camp)>17 and (g.id>=4 or g.goal==camp or s.preference>=0 or g.hp<84 or s.energy<=30):
			begin_shift(g,8)
		elif g.id<3 and g.goal!=camp and not needs_care(g) and s.energy>30 and g.ammo>3 and s.preference<0:
			s.energy = maxf(0,s.energy-dt*.75*(.55 if g.bio.perk==3 else 1.0)*(1.-.1*skills.effect(2,1,g)))
			s.food = maxf(0,s.food-dt*.28)
			return false
		else: begin_shift(g,choose_job(g))
	if s.job==8 and g.p.distance_to(camp)<14 and s.time==0 and not g.active and s.preference!=8:
		var k = choose_job(g)
		if k!=8: begin_shift(g,k)
	if not clear_at(s.target) or inside_car(s.target):
		end_shift(g)
		return true
	if not g.active:
		if not walk_to_duty(g,dt): return true
		if s.job==0 and s.get("infected",false) and not s.get("dosed",false):
			if withdraw("Medkit",1)==0:
				end_shift(g)
				return true
			s.dosed = true
		if s.job==7 and not s.get("fed",false):
			if withdraw("Food",1)==0:
				end_shift(g)
				return true
			s.fed = true
		g.active = true
		g.p = s.target
		g.body.position = pos(g.p)
		rearm(g)
		g.stock = 0
		prepare_pose(g)
	var k = s.job
	g.task = DUTY[k]
	if k==0 and s.get("infected",false): g.task = "รักษาการติดเชื้อ"
	s.food = maxf(0,s.food-dt*.52)
	var resting = k in [0,6,7]
	var gain = (6.7 if k==6 else 1.1)*(1.+.1*skills.effect(2,2,g))
	var drain = 1.43*(.55 if g.bio.perk==3 else 1.)*(1.-.1*skills.effect(2,1,g))
	s.energy = clampf(s.energy+dt*(gain if resting else -drain),0,skills.max_energy(self,g))
	s.mood = clampf(s.mood+dt*(-1.6 if g.hp<45 or s.food<25 else 1.25 if resting else -.18),0,100)
	if k==0: g.hp = minf(skills.max_hp(self,g),g.hp+dt*6.*(1.6 if g.bio.perk==7 else 1.0))
	if k==6 and not s.get("infected",false): g.hp = minf(skills.max_hp(self,g),g.hp+dt*1.8)
	if g.bio.perk==7 and k==6: s.energy = minf(skills.max_energy(self,g),s.energy+dt*3.5)
	if k==7: s.food = minf(100,s.food+dt*11.0)
	s.time += dt*(1.0 if resting else (.78+s.mood*.003+rank_of(s.work)*.065)*(1.35 if g.bio.perk==5 else 1.0))
	animate_duty(g)
	if s.time>=shift_length(g):
		if k in [1,2,3,4,5]:
			skills.award(self,4,4 if k==skills.JOB_OUTPUT[g.bio.job] else 2,g)
			var amount = 1+int(rank_of(s.work)>=3)+int(g.bio.perk==6)
			match k:
				1: store_supply("Food",amount)
				2: store_supply("Parts",amount)
				3: make_ammo(amount)
				4: store_supply("Parts",amount)
				5: radio_delay = maxf(0.,radio_delay-amount*6.)
			if k!=5 and player.distance_to(camp)<16:
				notice = thai(g.title)+" • "+EFFECT[k]+" +"+str(amount*(15 if k==3 else 1))
				notice_time = 1.8
		elif k==0:
			s.infected = false
			s.dosed = false
		if k==7: s.fed = false
		if k==s.preference and k in [6,7,8]: s.preference = -1
		end_shift(g)
	return true

func prepare_pose(g):
	var k = g.life.job
	var d = g.p.direction_to(g.life.focus)
	g.body.rotation.y = atan2(-d.x,-d.y)
	stride(g.body,0,0)
	combat_pose(g.body,false,0)
	if k<6:
		var light = OmniLight3D.new()
		g.prop_root.add_child(light)
		light.position = Vector3(-.8,2.26,-.72)
		light.light_color = Color("ffbe71" if k!=0 else "c9ebff")
		light.omni_range = 4.7
		light.light_energy = 1.35
		g.fixture = light
		drum(g.prop_root,Vector3(-.8,1.16,-.72),.025,2.32,"393e3a")
		drum(g.prop_root,Vector3(-.8,2.37,-.72),.19,.15,"4c493c",.08)
		var bulb = oval(g.prop_root,Vector3(-.8,2.22,-.72),Vector3(.17,.22,.17),"fff1c6")
		var glow = StandardMaterial3D.new()
		glow.emission_enabled = true
		glow.emission = light.light_color
		bulb.material_override = glow
	g.prop_root.position = pos(g.p,.06)
	g.prop_root.rotation.y = g.body.rotation.y
	var t = g.tool
	t.transform = Transform3D.IDENTITY
	match k:
		0:
			canopy(false)
			block(g.prop_root,Vector3(0,.4,.045),Vector3(.8,.19,.77),"c2bea3")
			for x in [-.32,.32]:
				for z in [-.27,.27]: drum(g.prop_root,Vector3(x,.16,z),.037,.32,"4c594e")
			block(t,Vector3.ZERO,Vector3(.3,.19,.14),"a33e31")
			for dim in [Vector3(.045,.15,.02),Vector3(.15,.045,.02)]: block(t,Vector3(0,0,.074),dim,"f2efe3")
			drum(g.prop_root,Vector3(.52,.9,-.19),.019,1.8,"c8c8b9")
			block(g.prop_root,Vector3(.47,1.62,-.19),Vector3(.17,.29,.1),"a6cdc6")
		1,2:
			block(t,Vector3(0,-.21,0),Vector3(.055,.91 if k==1 else .54,.055),"b18a55")
			block(t,Vector3(0,-.64 if k==1 else -.45,0),Vector3(.28,.11,.18),"afbfbc")
			if k==1:
				for j in 5:
					oval(g.prop_root,Vector3(.09*j-.21,.12,-.72+j*.06),Vector3(.19,.12,.22),"563722")
			if k==2: block(g.prop_root,Vector3(0,.34,-.52),Vector3(.99,.68,.43),"6e523a")
		3,4:
			block(t,Vector3.ZERO,Vector3(.39,.24,.29),"6a774d" if k==3 else "905e43")
			for i in 3: block(t,Vector3(i*.11-.11,.13,0),Vector3(.05,.03,.22),"e9b463")
		5:
			block(t,Vector3.ZERO,Vector3(.11,.26,.09),"1e282b")
			block(t,Vector3(.036,.22,0),Vector3(.018,.22,.018),"353f3a")
			block(t,Vector3(0,.06,.055),Vector3(.065,.046,.017),"8dc474")
		7:
			drum(t,Vector3.ZERO,.122,.17,"b15132")
			drum(t,Vector3(0,.09,0),.124,.03,"cdad66")

func animate_duty(g):
	var k = g.life.job
	var phase = g.life.time*3.6
	var swing = sin(phase)
	var body = g.body
	if k==6:
		var base = forts[camp].models[6].position
		body.rotation = Vector3(0,0,PI*.5)
		body.position = base+Vector3(.83,.68+.78*g.life.get("bed",0)+.012*sin(phase),0)
		return
	if k==8:
		combat_pose(body,false,0)
		body.rotation.y = PI+swing*.42
		return
	var pitch = [.18,.58,.17,.24,.33,0.0,.08,0.0][k]
	body.rotation.x = -pitch-(.095*swing if k in [1,2,3,4] else .02*swing)
	if k<6 and is_instance_valid(g.fixture): g.fixture.light_energy = (2.7 if night() else .45)+(.65 if k==2 and swing<-.85 else 0.0)
	var sit = k in [0,6]
	body.position.y = -.34 if sit else .035 if k==1 else .06
	for j in 2:
		var hip = body.get_child(j)
		hip.rotation.x = 1.47 if sit else pitch+.16+(j-.5)*.35
		hip.get_child(1).rotation.x = -1.55 if sit else -.35
	var hand = Vector3(0,1.16,-.55)
	match k:
		0: hand = Vector3(.09*swing,1.13,-.38)
		1: hand = Vector3(0,1.26+.14*swing,-.51)
		2: hand = Vector3(0,1.46+.28*swing,-.57)
		3,4: hand = Vector3(.24*swing,1.13+.09*cos(phase),-.5)
		5: hand = Vector3(.18,1.57,-.3)
		6: hand = Vector3(0,1.04,-.39)
		7: hand = Vector3(0,1.32+.16*swing,-.43+.12*swing)
	g.tool.position = hand
	g.tool.rotation.x = .94+.18*swing if k==1 else .23*swing if k==2 else 0.0
	for side in 2:
		var sign_x = -1 if side==0 else 1
		var shoulder = Vector3(.216*sign_x*body.get_meta("shape")[1],1.39,-.01)
		var wrist = hand+Vector3(.11*sign_x,.045*sign_x,0)
		if k==5 and side==0: wrist = Vector3(-.18,1.02,-.25)
		var elbow = shoulder.lerp(wrist,.5)+Vector3(.084*sign_x,-.13,.044)
		bend_arm(body,side,elbow,wrist)

func team_button():
	return Rect2(hud.size.x-495,22,177,64)

func member_row(i):
	return Rect2(hud.size/2+Vector2(-550,-112+i*56),Vector2(1100,54))

func team_input(e):
	if pack or map_open or managing or opened!=null: return false
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if team_open and expedition.selected!=null: return expedition.input(self,e,key,tap)
	if key==KEY_C or (not team_open and tap and team_button().has_point(e.position)) or (team_open and (key==KEY_ESCAPE or tap and Rect2(hud.size/2+Vector2(400,-308),Vector2(150,55)).has_point(e.position))):
		team_open = not team_open
		skills.shown = false
		fitting.clear()
		fingers.clear()
		shooting = false
		hud.queue_redraw()
		return true
	if not team_open: return false
	if skills.handle(self,e,key,tap): return true
	var roster = members()
	for i in roster.size():
		var g = roster[i]
		if not g.in_car and (key==KEY_F1+i or tap and Rect2(member_row(i).position+Vector2(906,0),Vector2(194,54)).has_point(e.position)):
			expedition.open(self,g)
			return true
		if g.order!="base" or camp==HOME: continue
		if key==KEY_1+i or (tap and member_row(i).has_point(e.position)):
			var options = [-1]+built(forts[camp],false)+([6] if level(6) else [])+[7,8]
			var next = options[(options.find(g.life.preference)+1)%options.size()]
			end_shift(g)
			g.life.preference = next
			g.goal = camp
			g.task = "รอเริ่มงาน"
			hud.queue_redraw()
			break
	return true

func draw_team():
	var p = hud.size/2
	var gold = Color("f5c374")
	var mint = Color("8fdec1")
	var pale = Color("b2c6c5")
	hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("060d12b7"))
	hud.draw_rect(Rect2(p-Vector2(576,328),Vector2(1152,656)),Color("102026fa"))
	chip(Rect2(p+Vector2(400,-308),Vector2(150,55)),"ปิด [C]")
	chip(skills.toggle_rect(self),"ชุมชน [K]" if skills.shown else "ดูทักษะ [K]")
	if skills.shown:
		skills.draw(self)
		return
	label_at(p+Vector2(-545,-270),"ชุมชน   /   "+shelters.get(camp,"สถานีสื่อสาร"),26,gold)
	var gift = TRAITS[people[0].perk].split(" • ") if people[0].has("origin_id") else HERO_TALENTS[people[0].perk]
	label_at(p+Vector2(-541,-224),people[0].name+"   •   "+gift[0]+"   /   "+gift[1],20,mint)
	for i in 5:
		var left = p+Vector2(-543+skills.ORDER.find(i)*219,-185)
		var rank = rank_of(skills.mastery[i] if skills.branches[i] else xp[i])
		label_at(left,skills.title_of(people[0],i,skills.branches[i])+"   %d / 7"%rank,18,Color.WHITE)
		for j in 7:
			hud.draw_rect(Rect2(left+Vector2(j*27,10),Vector2(24,5)),gold if j<rank else Color("3c5157"))
	var coords = [12,266,339,412,485,564,624,695,917]
	for j in coords.size():
		label_at(p+Vector2(-550+coords[j],-132),["สมาชิก","ชีวิต","กำลัง","อิ่ม","ขวัญ","ยิง","งาน","กิจกรรม","มอบหมาย"][j],18,pale)
	var roster = members()
	if not succession.memorial.is_empty():
		label_at(p+Vector2(88,-266),"เสียชีวิต %d คน   •   ล่าสุด %s"%[succession.memorial.size(),succession.memorial.back()],17,Color("ffc3a4"))
	if roster.is_empty():
		label_at(p+Vector2(-316,0),"คุณยังเดินทางคนเดียว  •  ไปหาจุดสีม่วงบนแผนที่",24,mint)
		label_at(p+Vector2(-316,48),"เข้าใกล้แล้วแตะคุย หรือกด T เพื่อชวนเข้าทีม",20,pale)
	for i in roster.size():
		var g = roster[i]
		var row = member_row(i)
		var a = row.position+Vector2(0,34)
		var s = g.life
		hud.draw_rect(row,Color("1b3135" if g.id%2==0 else "16292f"))
		tailor.cast.picture(hud,g.bio.face,Rect2(a+Vector2(2,-31),Vector2(48,48)))
		label_at(a+Vector2(54,-10),str(i+1)+"  "+g.title+"   •   "+ROLES[g.id],17,Color.WHITE)
		label_at(a+Vector2(54,12),("ติดเชื้อ • "+("กำลังรักษา" if g.life.get("dosed",false) else "รอเตียง" if stash.get("Medkit",0)>0 else "ขาดยา")) if s.get("infected",false) else TRAITS[g.bio.perk].split(" • ")[0],15,Color.SALMON if s.get("infected",false) else gold)
		for j in 4:
			var val = [g.hp,s.energy,s.food,s.mood][j]
			var pt = a+Vector2(coords[1+j],-5)
			var color = Color("eb8162") if val<30 else mint
			label_at(pt,str(int(val)),16,color)
			hud.draw_rect(Rect2(pt+Vector2(0,6),Vector2(59,4)),Color("35474a"))
			hud.draw_rect(Rect2(pt+Vector2(0,6),Vector2(59.*val/[skills.max_hp(self,g),skills.max_energy(self,g),100,100][j],4)),color)
		label_at(a+Vector2(560,0),str(rank_of(s.shots)),19,Color.WHITE)
		label_at(a+Vector2(627,0),str(rank_of(s.work)),19,Color.WHITE)
		label_at(a+Vector2(695,-5),thai(g.task),16,mint if g.active else pale)
		var label = "อัตโนมัติ" if s.preference<0 else DUTY[s.preference]
		if g.order!="base": label = {"follow":"ติดตาม","wait":"รอที่นี่","scout":"หาเสบียง"}.get(g.order,"อิสระ")
		if g.in_car: label_at(a+Vector2(917,0),"กำลังเดินทาง",17,gold)
		else: chip(Rect2(row.position+Vector2(906,3),Vector2(194,48)),"หาเสบียง [F%d]"%(i+1))
		if g.order=="follow": label = squad.TITLES[squad.stance]
		if g.order in ["base","follow","wait"]: label_at(a+Vector2(695,16),label+" • %d นัด"%g.ammo,14,gold)
	label_at(p+Vector2(-540,308),"คลังทีม   •   กระสุน %d   •   ยา %d   •   อาหาร %d   •   อะไหล่ %d"%[stored_ammo(),stash.get("Medkit",0),stash.get("Food",0),stash.get("Parts",0)],17,mint)
	label_at(p+Vector2(106,308),"แตะแถวเพื่อเปลี่ยนงาน  •  แตะหาเสบียงเพื่อส่งทีม",16,pale)
	if expedition.selected!=null: expedition.draw(self)

# Reach, damage, cycle in seconds, stamina, sweep half-angle, display name, knockback.
const CLOSE = {
	"Fists":[1.12,1,.46,3,.79,"หมัด",.15],
	"Knife":[1.39,1,.28,3,.64,"มีด",.08],
	"Bat":[2.02,1,.63,8,1.22,"ไม้เบสบอล",.72],
	"Crowbar":[1.73,2,.71,10,.95,"ชะแลง",.39],
	"Spade":[2.17,2,1.04,17,1.36,"พลั่ว",.83],
	"Pipe":[1.92,1,.56,7,1.1,"ท่อเหล็ก",.64],
	"Machete":[1.66,2,.48,7,1.06,"มีดพร้า",.19],
	"Hammer":[1.44,2,.53,9,.88,"ค้อน",.34],
	"Axe":[1.84,3,.92,15,.76,"ขวาน",.47]}
var selected = "Fists"
var preferred = "Fists"
var owned = []
var aim_time = 0.0
var view_mode = 0
var zoom = 1.0
var swing_time = 0.0
var swing_dir = Vector2.UP
var swing_key = "Fists"
var landed = false
var hand_models = {}
var dust_hits = []
var shadows

var breath = 0.0

func view_button():
	return Rect2(hud.size.x-270,278,124,54)

func change_view():
	set_zoom([1.,.53,1.70][(view_mode+1)%3])

func choose_weapon(k):
	if k!="Fists" and not k in owned: return
	if loading>0 or swing_time>0: return
	for tool in hand_models.values(): tool.visible = false
	ready_time = 2.6 if k in hand_models else 0.
	if k!=selected: motion.reset()
	selected = k
	if k in CLOSE and k!="Fists": preferred = k
	rifle = k in ["Rifle","Shotgun"]
	var weapon = hero.get_node("Gun")
	for kind in stock.GUNS: weapon.get_node(kind).visible = k==kind
	weapon.set_meta("kick",0.)
	aim_time = 0
	combat_pose(hero,false,0)
	if holding_tool(): loadout.ready_pose(self)
	hud.queue_redraw()

func backup():
	if preferred in owned: return preferred
	for k in owned:
		if k in CLOSE: return k
	return "Fists"

func cycle_weapon():
	if owned.is_empty():
		notice = "ค้นลิ้นชักในบ้านเพื่อหาอาวุธ"
		notice_time = 2.5
		return
	var choices = ["Fists"]+owned
	choose_weapon(choices[(choices.find(selected)+1)%choices.size()])

func begin_swing(direction,kind):
	var stats = CLOSE[kind]
	if energy<swing_cost(stats) and kind!="Fists":
		notice = "เหนื่อย • ใช้หมัดแทน"
		notice_time = 1.0
		kind = "Fists"
		stats = CLOSE[kind]
	if direction==Vector2.ZERO:
		var nearest = stats[0]+.3
		for e in targets_in_reach():
			var d = player.distance_to(e.p)
			if d<nearest and clear_line(player,e.p):
				direction = player.direction_to(e.p)
				nearest = d
	if direction==Vector2.ZERO: return
	senses.noise(self,player,2.3 if kind in ["Fists","Knife"] else 5.6)
	for tool in hand_models.values(): tool.visible = false
	ready_time = 2.6
	motion.begin(kind,stats[2])
	swing_key = kind
	swing_dir = direction.normalized()
	energy = maxf(0,energy-swing_cost(stats))
	aim_time = 0.0
	landed = false
	cooldown = stats[2]
	swing_time = stats[2]
	hero.rotation.y = atan2(-swing_dir.x,-swing_dir.y)
	hero.get_node("Gun").visible = false
	sling_weapon()
	strike_pose(0.)
	sounds[2].pitch_scale = 1.32 if kind in ["Fists","Knife"] else .84
	sounds[2].play()

func resolve_swing():
	var stats = CLOSE[swing_key]
	var targets = []
	for enemy in targets_in_reach():
		var offset = enemy.p-player
		if offset.length()>stats[0] or (offset.length()>.1 and swing_dir.dot(offset.normalized())<cos(stats[4])): continue
		if clear_line(player,enemy.p): targets.append(enemy)
	targets.sort_custom(func(a,b):return player.distance_squared_to(a.p)<player.distance_squared_to(b.p))
	for i in mini(targets.size(),3 if swing_key in ["Bat","Spade"] else 2 if swing_key in ["Crowbar","Pipe","Machete"] else 1):
		var e = targets[i]
		var push = player.direction_to(e.p)
		skills.award(self,3,1)
		skills.follow_through(self,null,e,player,false)
		e.hp -= stats[1]+skills.hit_bonus(3)
		e.stagger = maxf(e.get("stagger",0.),(.56 if swing_key=="Hammer" else .34 if swing_key in ["Crowbar","Bat"] else .14)+.075*skills.effect(3,2))
		dust_hits.append([pos(e.p,1.28),.22])
		if e.hp<=0:
			defeated(e,push)
		else:
			for step in 6: e.p = move_actor(e.p,push*stats[6]*motion.bonus_push()/6,e.body)
			e.body.position = pos(e.p)
			e.delay = 0
		kick = .046 if swing_key in ["Fists","Knife"] else .095
	if not targets.is_empty():
		sounds[3].pitch_scale = 1.25 if swing_key=="Knife" else .91
		sounds[3].play()

var holsters = {}
var last_slung = ""

var ready_time = 0.
func holding_tool():
	return ready_time>0 and selected in hand_models and searching==null and not driving

func sling_weapon():
	if holsters.is_empty(): return
	var key = selected if swing_time<=0 and not holding_tool() and not hero.get_node("Gun").visible and not driving else ""
	if key==last_slung: return
	if holsters.has(last_slung): holsters[last_slung].visible = false
	last_slung = key
	if holsters.has(key): holsters[key].visible = true

func rummage():
	var dir = player.direction_to(searching)
	hero.rotation.y = atan2(-dir.x,-dir.y)
	var crouch = .68 if caches[searching].kind in ["GUN LOCKER","FRIDGE"] else 1.0
	crouch *= smoothstep(0,.26,elapsed)
	hero.position.y = -.263*crouch
	hero.get_node("Head").rotation.x = -.426*crouch
	for j in 2:
		var leg = hero.get_child(j)
		leg.rotation.x = (.846 if j==0 else .69)*crouch
		leg.get_child(1).rotation.x = -1.61*crouch
		var s = j*2-1
		var h = sin(elapsed*9.7+j*PI)
		bend_arm(hero,j,Vector3(s*.331,1.136,-.222),Vector3(s*.148,1.167+.097*h,-.629-.085*h))

func setup_blades():
	for k in CLOSE:
		if k=="Fists": continue
		var t = Node3D.new()
		hero.add_child(t)
		t.visible = false
		hand_models[k] = t
		var length = {"Knife":.31,"Bat":.94,"Crowbar":.73,"Axe":.84,"Machete":.58,"Spade":1.09,"Hammer":.42,"Pipe":.87}[k]
		if k not in ["Machete","Knife"]:
			var shaft = armory.tube(self,t,Vector3(0,0,-length*.44),.026 if k!="Bat" else .051,length+.14,"606b70" if k=="Pipe" else "895034" if k!="Crowbar" else "a33e28")
			shaft.mesh.bottom_radius = .028
		for j in 6:
			drum(t,Vector3(0,0,.096-j*.041),.041,.037,"2b2926" if j%2 else "423d37").rotation.x = PI/2
		match k:
			"Pipe":
				for j in 3: drum(t,Vector3(0,0,-.81+j*.041),.06,.03,"5c625e").rotation.x = PI/2
			"Spade","Hammer","Machete","Knife","Axe":
				armory.blade(self,t,k)
			"Crowbar":
				block(t,Vector3(-.064,0,-.79),Vector3(.194,.067,.063),"965245").rotation.y = .57
				block(t,Vector3(-.16,0,-.79),Vector3(.054,.058,.135),"c8ccbf").rotation.y = -.39
			"Bat":
				for j in 3: drum(t,Vector3(0,0,-.7-j*.053),.067,.026,"473a2a").rotation.x = PI/2
				oval(t,Vector3(0,0,-.93),Vector3(.13,.13,.1),"b88f63")

		var rack = t.duplicate()
		hero.add_child(rack)
		holsters[k] = rack
		loadout.mount(self,rack,k)
	for k in stock.GUNS:
		var rack = hero.get_node("Gun").get_node(k).duplicate()
		hero.add_child(rack)
		holsters[k] = rack
		rack.visible = false
		loadout.mount(self,rack,k)

func dress_actor(body,ally):
	if shadows==null:
		shadows = ShaderMaterial.new()
		var shader = Shader.new()
		shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
 float d=length((UV-.5)*2.);
 ALBEDO=vec3(.012,.015,.013);
 if(d>=.99) discard;
 ALPHA=.34*pow(max(0.,1.-d*d),2.);
}"""
		shadows.shader = shader
	var shade = MeshInstance3D.new()
	body.add_child(shade)
	shade.name = "Contact"
	shade.mesh = PlaneMesh.new()
	shade.mesh.size = Vector2(.93,.72)
	shade.position.y = .074
	shade.material_override = shadows
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var limbs = []
	for node in body.get_children():
		if node.has_meta("arm"):
			limbs.append(node)

	body.set_meta("limbs",limbs)
	if ally:

		combat_pose(body,false,0)
	else:
		shade.rotation.x = .23
		shamble(body,0.0,false)

func bend_arm(body,side,elbow,hand):
	var limbs = body.get_meta("limbs")
	var shape = body.get_meta("shape")
	var shoulder = shoulder_at(body,side)
	for j in 2:
		var a = shoulder if j==0 else elbow
		var b = elbow if j==0 else hand
		var part = limbs[side*3+j]
		part.position = (a+b)/2
		part.basis = Basis(Quaternion(Vector3.BACK,a.direction_to(b)))*Basis.from_scale(Vector3((.117 if j==0 else .104)*shape[5],(.121 if j==0 else .109)*shape[5],a.distance_to(b)+.094))
	limbs[side*3+2].position = hand
	limbs[side*3+2].rotation = Vector3.ZERO

func combat_pose(body,raised,dt):
	var gun = body.get_node("Gun")
	gun.visible = raised
	if body.has_node("Slung"): body.get_node("Slung").visible = not raised
	var offset = body.get_meta("offset")
	var head = body.get_node("Head")
	head.rotation = Vector3(.084+.039*sin(breath*2+offset),.21*sin(breath*1.29+offset),0) if not raised else Vector3(-.08,-.05,.094)
	if body==hero: sling_weapon()
	if raised:
		loadout.hands(self,body)
		return
	var walk_amount = sin(body.get_meta("gait",0.0))*body.get_meta("moving",0.0)
	for i in 2:
		var side = i*2-1
		var sway = side*walk_amount*(.234 if body==hero and senses.quiet else .381)
		var h = .017*sin(breath*2.65+side*.5)+(.088 if body==hero and senses.quiet else .0)
		bend_arm(body,i,Vector3(side*.27*body.get_meta("shape")[1],1.104+h,.063+sway*.54),Vector3(side*.245*body.get_meta("shape")[3],.868+h+abs(sway)*.34+body.get_meta("moving",0.0)*.18,-.105+sway))

func animate_player(dt,speed):
	breath += dt
	motion.window = maxf(0.,motion.window-dt)
	for impact in dust_hits.duplicate():
		impact[1] -= dt
		if impact[1]<=0: dust_hits.erase(impact)
	if swing_time<=0 or driving:
		ready_time = maxf(0.,ready_time-dt)
		if selected in hand_models:
			if searching==null and not driving and targets_in_reach().any(func(e):return e.p.distance_squared_to(player)<12. and clear_line(player,e.p)): ready_time = .8
			hand_models[selected].visible = holding_tool()
		if driving:
			if swing_time>0: strike_pose(1.)
			swing_time = 0
			for node in hand_models.values(): node.visible = false
		combat_pose(hero,not driving and searching==null and selected not in CLOSE and (aim_time>0 or loading>0),dt)
		if holding_tool(): loadout.ready_pose(self)
		elif searching!=null and not driving: rummage()
		elif hp<35 and not driving and not hero.get_node("Gun").visible:
			hero.get_node("Head").rotation.x = -.24
			bend_arm(hero,0,Vector3(-.292,1.085,-.152),Vector3(.007,1.06,-.228))
		return
	swing_time = maxf(0,swing_time-dt)
	var progress = 1.0-swing_time/CLOSE[swing_key][2]
	strike_pose(progress)
	if progress>=contact_phase() and not landed:
		landed = true
		resolve_swing()
	if swing_time<=0:
		stride(hero,0.,hero.get_meta("moving",0.))
		combat_pose(hero,false,0)
		if holding_tool(): loadout.ready_pose(self)

func shoulder_at(body,side):
	return body.get_node("Coat").transform*Vector3((side*2-1)*.216*body.get_meta("shape")[1],1.39,-.01)

func contact_phase():
	if swing_key in ["Knife","Fists"]: return .38
	if swing_key in ["Axe","Spade"]: return .49
	return .45

# Keep the hands on the same rigid handle. The chest leads the blade,
# the planted leg flexes under load, then the arms trail the recovery.
func strike_pose(t):
	var thrust = swing_key in ["Fists","Knife"]
	var overhead = swing_key in ["Axe","Hammer"]
	var grip = loadout.GRIPS[swing_key]
	var long_grip = grip[2]>0.
	var hit = contact_phase()
	var load_t = hit*(.42 if thrust else .51)
	var end_t = hit+(.10 if thrust else .215)
	var lift = smoothstep(0.,load_t,t)
	var relax = smoothstep(end_t,1.,t)
	var weight = lift*(1.-relax)
	var turn = smoothstep(load_t*.72,hit+.07,t)
	var push = smoothstep(load_t,hit,t)*(1.-smoothstep(hit+.025,end_t+.08,t))
	var pan = smoothstep(load_t,hit+(hit-load_t)*.88,t)
	var twist = lerpf(-.49,.55,turn)*weight*(.61 if overhead else 1.)
	var reverse = motion.chain==1
	if reverse: twist *= -.88
	if motion.chain==2: twist *= 1.17
	var lean = (.024*weight+.059*push) if thrust else (.046*weight+.089*turn*weight)
	var coat = hero.get_node("Coat")
	if motion.chain==2: lean += .069*push
	coat.rotation = Vector3(-lean,twist,(.054 if reverse else -.04)*weight)
	# Rotate the jacket around the pelvis, not the feet.
	var pivot = Vector3(0,.93,0)
	coat.position = pivot-coat.basis*pivot
	var head = hero.get_node("Head")
	head.position = coat.transform*Vector3(0,1.624,-.052)
	head.rotation = Vector3(.06-lean,.20*twist,-.04*weight)
	var brace = (.19*weight+.15*push)*(.72 if thrust else 1.)
	hero.position.y = -.053*weight-.023*push
	for i in 2:
		var leg = hero.get_child(i)
		leg.rotation.x = lerpf(leg.rotation.x,brace+(.16 if i==0 else -.16),weight)
		leg.get_child(1).rotation.x = lerpf(leg.get_child(1).rotation.x,-brace*1.76,weight)
	var rest = grip[0]
	var hand = Vector3(.35,1.37,-.235)
	var angle = Vector3(.17,-.36,.0)
	if thrust:
		hand = hand.lerp(Vector3(.067,1.36 if swing_key=="Fists" else 1.19,-.78),push)
		angle = Vector3(.19*(1.-push),-.34*(1.-push),-.23)
	elif swing_key=="Hammer":
		hand = Vector3(.317,1.58,-.19).lerp(Vector3(.095,1.06,-.51),smoothstep(load_t,end_t-.04,t))
		hand.z -= .222*push
		angle = Vector3(lerpf(1.19,-.76,smoothstep(load_t,hit+.116,t)),lerpf(-.32,.34,pan),1.47)
	elif overhead:
		hand = Vector3(.279,1.64,-.198).lerp(Vector3(-.086,.98,-.437),smoothstep(load_t,end_t-.05,t))
		hand.z -= .19*push
		angle = Vector3(lerpf(1.40,-.69,smoothstep(load_t,hit+.097,t)),lerpf(-.58,.45,pan),1.48)
	else:
		var yaw = lerpf(-grip[3],grip[3]*.92,pan)
		hand = Vector3(.067,lerpf(1.352,1.024,pan),-.12)+Vector3(0,0,-.356-.081*push).rotated(Vector3.UP,yaw*.79)
		angle = Vector3(lerpf(.89,-.27,smoothstep(load_t,hit+.08,t)),yaw,-.14 if swing_key=="Machete" else grip[1].z)
	if reverse:
		if thrust:
			hand.y -= .143*push
			hand.x -= .136*push
			angle.z += .69
		elif overhead:
			hand.x *= -.69
			angle.y = lerpf(.59,-.4,pan)
			angle.z -= .52
		else:
			hand.x = .092-hand.x
			hand.y = 2.38-hand.y
			angle.y *= -.92
			angle.x = -.24+.66*pan
	elif motion.chain==2:
		hand.y += .151*(1.-pan)-.078*pan
		hand.z -= .058*push
	hand = rest.lerp(hand,weight)
	hand = shoulder_at(hero,1)+(hand-shoulder_at(hero,1)).limit_length(.712)
	var assist = Vector3(-.26,.89,-.105).lerp(Vector3(-.21,1.37,-.27-.09*(1.-push)),weight)
	if swing_key in hand_models:
		var tool = hand_models[swing_key]
		tool.visible = swing_time>0
		tool.position = hand
		tool.rotation = grip[1].lerp(angle,weight)
		if long_grip:
			var offset = -grip[2]
			var support = tool.transform*Vector3(0,0,offset)
			var shoulder = shoulder_at(hero,0)
			var correction = shoulder+(support-shoulder).limit_length(.712)-support
			hand += correction
			tool.position = hand
			assist = tool.transform*Vector3(0,0,offset)
	if reverse and swing_key=="Fists":
		assist = Vector3(-.23,1.28,-.28).lerp(Vector3(-.076,1.27,-.71),push)
		hand = Vector3(.248,1.33,-.268)
	loadout.grip(self,hero,1,hand)
	loadout.grip(self,hero,0,assist)
	if swing_key in hand_models: loadout.align_hands(self,swing_key)

func swing_fx():
	if motion.window>0. and motion.chain>0 and not driving:
		label_at(hud.size/2+Vector2(43,-56),"ต่อเนื่อง ×%d"%(motion.chain+1),19,Color("ffd289"))
	for hit in dust_hits:
		var at = camera.unproject_position(hit[0])
		var fade = hit[1]/.22
		for j in 9:
			var v = Vector2.from_angle(j*2.4)*(.61+.19*(j%3))
			var q = at+v*(9+(1-fade)*32)
			hud.draw_line(q,q+v*10*fade,Color(.62,.075,.05,fade),2.8,true)

var botany = preload("res://backcountry.gd").new()

func overgrowth():
	var rng = RandomNumberGenerator.new()
	rng.seed = 2503
	for origin in roofs:
		var size = 16 if origin.length()>30 else 28
		for j in size:
			var side = 1 if j%2 else -1
			var p = origin+Vector2(side*rng.randf_range(3.28,3.63),rng.randf_range(-3.35,3.4))
			var h = rng.randf_range(.18,.77)
			prop(pos(p,h*.48),Vector3(.55,h,.62),"53633b" if j%3 else "839050",Vector3(0,j*.7,0),true)
			if j%3==0:
				for n in 4:
					prop(pos(p,h*.6),Vector3(.039,h*1.72,.045),"9a9259",Vector3(.26+n*.14,n*1.57,0))
		for j in range(15):
			var p = origin+Vector2(rng.randf_range(-2.98,2.98),rng.randf_range(3.22,4.22))
			if abs(p.x-origin.x)<.94: continue
			prop(pos(p,.042),Vector3(.125+rng.randf()*.16,.028,.113),"8a7753" if j%2 else "554d3b",Vector3(0,rng.randf()*PI,0))
	for x in [-11,0,11]:
		for z in [-11,0,11]:
			for side in [-1,1]:
				var p = Vector2(x+side*1.73,z+3.33)
				prop(pos(p,.032),Vector3(.48,.025,.86),"272c2b")
				for j in range(8):
					prop(pos(p+Vector2(0,j*.103-.36),.051),Vector3(.42,.02,.038),"615e4d")
				for j in 14:
					var q = p+Vector2(side*rng.randf_range(.28,.57),rng.randf_range(-.48,.7))
					prop(pos(q,.11),Vector3(.035,rng.randf_range(.14,.42),.054),"87874b",Vector3(.49,j*1.31,.23))

# Settlement art is fixed by region. Character generation uses an independent stream.
var district_art = preload("res://districts.gd").new()
var windmill
var district_ids = {}
var district_sites = []
var run_seed = 0
var start_region = 0
var people = []
var origins = []
const HERO_TALENTS = [
	["นักวิ่ง","เคลื่อนที่เร็วขึ้น 16%"],["ตาไว","ลดเวลาค้นของ 26%"],
	["นักสู้","โจมตีประชิดใช้แรงลดลง 30%"],["ใจแกร่ง","ลดความเสียหายจากซอมบี้ 2 หน่วย"],
	["มือไว","ลดเวลาเติมกระสุน 30%"],["ลมหายใจลึก","ฟื้นกำลังเร็วขึ้น 40%"]]
const TRAITS = [
	"ปืนไว • ลดช่วงรอยิง 28%","ฝีเท้าเบา • เดินเร็วขึ้น 22%","ทรหด • รับความเสียหายลดลง 5",
	"อึด • ใช้กำลังลดลง 45%","ตาเหยี่ยว • เห็นศัตรูไกล 9.6 ม.","ขยัน • ทำงานเร็วขึ้น 35%",
	"มือทอง • ผลผลิตเพิ่ม 1 ชุด","ฟื้นตัวไว • รักษาเร็วขึ้น 60%","ยิงจ่อ • ระยะใกล้แรงขึ้น 2 เท่า"]
const NICKNAMES = ["เลียม","โคล","ไอวี่","มีอา","อีธาน","โซอี้","โนอาห์","ลูคัส","สกาย","เคท","เจค","ฮาร์เปอร์","แจ็ค","มอร์แกน","เรย์","ลูซี่","ลีโอ","แอช","ไมลส์","โนรา","อีฟ","ซาราห์","เอวา","โลแกน","เวส","ไคล์","เอริค","คลารา","เคน","อเล็กซ์","ไมล่า","โอเวน","ดีแลน","ลิลลี่","เกรซ","เฮนรี"]
const COATS = ["495a50","755444","485662","836746","5b3e3a","3b4a47","494747","55553d","6a5a47","5d4939"]

func choose_unused(pool,rng):
	return pool.pop_at(rng.randi_range(0,pool.size()-1))

func roll_survivors():
	if run_seed<=0:
		var entropy = RandomNumberGenerator.new()
		entropy.randomize()
		run_seed = entropy.randi_range(1,2147483646)
	var rng = RandomNumberGenerator.new()
	rng.seed = run_seed
	var names = NICKNAMES.duplicate()
	var traits = range(TRAITS.size())
	var coats = COATS.duplicate()
	for id in 8:
		people.append({"name":choose_unused(names,rng),"perk":rng.randi_range(0,5) if id==0 else choose_unused(traits,rng),
			"coat":choose_unused(coats,rng),"look":rng.randi_range(0,3),"shots":rng.randi_range(0,18),
			"work":rng.randi_range(0,18),"mood":rng.randi_range(57,91),"height":rng.randf_range(.94,1.07)})
	tailor.cast.assign(people,run_seed)
	car_pos = Vector2(4,11)
	start_region = run_seed%7
	var hub = HOME if start_region==6 else TOWNS[start_region]
	if start_region!=6:
		car_pos = hub
		for offset in [Vector2(3,0),Vector2(-3,0),Vector2(0,-3),Vector2(0,3)]:
			if road_clear(hub+offset):
				car_pos = hub+offset
				break
	if not road_clear(car_pos):
		for j in range(1,201):
			var q = hub+(Vector2.from_angle(j*2.4)*sqrt(j)).round()
			if road_clear(q):
				car_pos = q
				break
	var available = []
	for x in range(-12,13):
		for y in range(-12,13):
			var pt = hub+Vector2(x,y)
			if not clear_at(pt) or room_at(pt)!=null or pt.distance_to(car_pos)<3.3: continue
			if start_region!=6 and not highway.has(Vector2i(pt)): continue
			if start_region==6 and pt.length()>19: continue
			if SITES.any(func(base):return pt.distance_to(base)<15): continue
			if not road_clear(pt) or not truck_clear(pt,0,false): continue
			available.append(pt)
	var choices = available.filter(func(pt):return pt.distance_to(hub)<=6)
	if choices.is_empty(): choices = available
	origins.append(choices[rng.randi_range(0,choices.size()-1)])
	var nearby = available.filter(func(pt):return pt.distance_to(origins[0])>=13)
	for i in 2:
		var spots = nearby.filter(func(pt):return not origins.any(func(q):return pt.distance_to(q)<7))
		if spots.is_empty():
			for dir in 32:
				var q = (origins[0]+Vector2.from_angle(dir*TAU/32)*16).round()
				if not clear_at(q) or room_at(q)!=null or origins.any(func(other):return q.distance_to(other)<7): continue
				if not SITES.any(func(site):return site.distance_to(q)<15): spots.append(q)
		if spots.is_empty(): break
		origins.append(spots[rng.randi_range(0,spots.size()-1)])
	var towns = range(7)
	towns.erase(start_region)
	if origins.size()<2: origins.append(roofs.keys().filter(func(pt):return pt.distance_to(origins[0])>25)[0]+Vector2(0,4))
	while origins.size()<8:
		var zone = choose_unused(towns,rng)
		var town = HOME if zone==6 else TOWNS[zone]
		var point = town
		for attempt in 60:
			var check = town+Vector2(rng.randi_range(-11,11),rng.randi_range(-11,11))
			if clear_at(check) and room_at(check)==null and not SITES.any(func(site):return site.distance_to(check)<15):
				point = check
				break
		origins.append(point)


func talent(id):
	if people.is_empty(): return false
	if people[0].has("origin_id"): return [1,-1,-1,2,-1,-1][id]==people[0].perk
	return people[0].perk==id

func inherited(id):
	return people[0].has("origin_id") and people[0].perk==id

func swing_cost(stats):
	return maxf(1.,stats[3]*(.7 if talent(2) else 1.0)*(1.-.06*rank_of(xp[3])))

func reload_seconds():
	return [1.1,1.6,1.85,2.1][gun_index()]*(.7 if talent(4) else 1.0)

func pace(g):
	return (1.22 if g.bio.perk==1 else 1.0)*(1.+.02*rank_of(g.life.run))*(1.+.02*skills.effect(2,0,g))

func draw_county():
	var name_text = "ย่านสถานีสื่อสาร" if player.length()<30 else "เส้นทางรอบเกาะ"
	var color = Color("ffda93")
	for i in 6:
		if player.distance_to(TOWNS[i])<23:
			name_text = NAMES[i]+"  /  "+district_art.ZONES[i]
			color = Color(district_art.SIGNS[i])
			break
	for n in 4:
		var a = (player-city.HUBS[n]).abs()
		if a.x<62 and a.y<35: name_text = city.NAMES[n]+" • "+city.avenues.THEMES[n]
	if current_room in city.levels:
		name_text = city.title(current_room)
		var level = city.levels[current_room]
		for dir in [-1,1]:
			var at = current_room+Vector2(dir*(level.x-1),level.z-2)
			if city.stairways.has(at):
				label_at(camera.unproject_position(pos(at,1.48))-Vector2(22,4),"ขึ้น" if dir>0 else "ลง",18,color)
	elif city.target!=null:
		name_text = "%s  •  %d ม."%[city.title(city.target).split("  •")[0],roundi(player.distance_to(city.target))]
	var box = Rect2(hud.size.x*.5-151,105,302,37)
	hud.draw_rect(box,Color("101e24d0"))
	hud.draw_rect(Rect2(box.position,Vector2(4,37)),color)
	hud.draw_string(ui_font,box.position+Vector2(0,25),name_text,HORIZONTAL_ALIGNMENT_CENTER,302,18,color)

# Weather follows the saved clock and run seed. The UI is drawn after the
# screen pass, so neither the rain nor the grade affects its readability.
var glass = StandardMaterial3D.new()
var asphalt
var road_surfaces = []
var atmosphere = ColorRect.new()
var grade = ShaderMaterial.new()
var torch = SpotLight3D.new()
var lamp_on = true
var quality = 1
var rain = 0.0
const DETAIL = ["ต่ำ","กลาง","สูง","สูงสุด"]
const OPTIONS = "user://visual.cfg"

func graphics_button():
	return Rect2(hud.size.x-199,343,104,54)

func torch_button():
	return Rect2(hud.size.x-138,278,114,54)

func setup_weather():
	glass.emission_enabled = true
	glass.emission = Color("ffad56")
	glass.albedo_color = Color("1a3132")
	glass.roughness = .18
	hero.add_child(torch)
	torch.position = Vector3(.17,1.438,-.32)
	torch.rotation.x = -.365
	torch.spot_range = 11
	torch.spot_angle = 30
	torch.spot_angle_attenuation = 1.1
	torch.light_color = Color("ffe6bf")
	grade.shader = preload("res://weather.gdshader")
	add_child(atmosphere)
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.material = grade
	var config = ConfigFile.new()
	if auto_save and config.load(OPTIONS)==OK:
		quality = clampi(int(config.get_value("display","detail",1)),0,3)
		lamp_on = config.get_value("display","lamp",true)==true
	apply_detail()

func apply_detail():
	var vp = get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][quality]
	vp.scaling_3d_scale = [.73,.92,1.0,1.0][quality]
	sun.shadow_enabled = quality>0
	sun.directional_shadow_max_distance = [36,41,48,55][quality]
	torch.shadow_enabled = quality==3
	atmosphere.visible = quality>0
	hud.queue_redraw()

func store_options():
	if not auto_save: return
	var cfg = ConfigFile.new()
	cfg.set_value("display","detail",quality)
	cfg.set_value("display","lamp",lamp_on)
	cfg.save(OPTIONS)

func cycle_detail():
	quality = (quality+1)%DETAIL.size()
	apply_detail()
	store_options()

func toggle_lamp():
	lamp_on = not lamp_on
	apply_light()
	store_options()
	hud.queue_redraw()

func update_weather(daylight):
	if not torch.is_inside_tree(): return
	var phase = fposmod(clock+float(run_seed%240),240.)
	rain = smoothstep(0.,10.,phase)*(1.-smoothstep(38.,54.,phase))
	var fog = maxf(rain*.26,.37*(1.-smoothstep(3.,23.,absf(clock-61.))))
	var flash = rain*maxf(0,1.-absf(phase-24.)*5.)
	sun.shadow_opacity *= 1.-rain*.48
	camera.environment.ambient_light_energy += .17*rain+.14*flash
	sun.light_energy *= 1.-rain*.63
	camera.environment.ambient_light_color = camera.environment.ambient_light_color.lerp(Color("97aabe"),rain*.66)
	glass.emission_energy_multiplier = .0 if daylight>.9 else .67*(1.-daylight)
	torch.visible = lamp_on and not driving
	torch.light_energy = .51+(1.-daylight)*5.7+rain*1.14
	var water = smoothstep(1.,13.,phase)*(1.-smoothstep(40.,80.,phase))
	var wet = water if quality>0 else 0.
	fleet.illuminate(self,maxf(1.-daylight,.53*rain),wet)
	var drops = rain if quality>=2 else 0.
	for mat in road_surfaces:
		mat.set_shader_parameter("rain",wet)
		mat.set_shader_parameter("drops",drops)
		mat.set_shader_parameter("beam",fleet.beam)
		mat.set_shader_parameter("headlights",fleet.strength)
	asphalt.set_shader_parameter("beam",fleet.beam)
	asphalt.set_shader_parameter("headlights",fleet.strength)
	asphalt.set_shader_parameter("drops",drops)
	asphalt.set_shader_parameter("rain",wet)
	if quality==0: return
	grade.set_shader_parameter("rain",rain)
	grade.set_shader_parameter("wind",sin(phase*.29)*.14+.13)
	grade.set_shader_parameter("flash",flash)
	grade.set_shader_parameter("mist",fog)
	grade.set_shader_parameter("shelter",1. if room_at(player)!=null else 0.)
	grade.set_shader_parameter("wound",1.-smoothstep(12.,40.,hp))
	grade.set_shader_parameter("dusk",1.-smoothstep(3.,26.,absf(clock-175.)))

# Each run is an interior partition between two rooms. The last value is
# the centre of a walkable doorway, measured along that wall.
const DIVIDERS = [
	[[-2,-5,-2,4,2],[1,-5,1,4,0],[2,1,5,1,5]],
	[[-3,-4,-3,2,1],[3,-4,3,4,0],[-2,-3,2,-3,0],[-2,2,2,2,0]],
	[[-4,-8,-4,2,-2],[1,-8,1,2,-1],[4,-1,9,-1,6],[-5,3,1,3,-2],[2,5,9,5,4]],
	[[-3,-8,-3,5,-2],[3,-8,3,5,-2],[-8,0,-4,0,-6],[4,0,7,0,5],[-5,5,6,5,0]],
	[[-2,-5,-2,5,3],[3,-4,3,5,5],[-1,-1,2,-1,1]],
	[[-4,-5,-4,5,2],[2,-5,2,5,0],[-3,-1,1,-1,-2],[3,1,8,1,5]]
]
var interior_walls = []

func partitions(i):
	var site = SITES[i]
	var f = forts[site]
	f.doors = []
	f.dividers = []
	var paint = ["635344","9ca99f","69645c","52605b","987446","516e79"][i]
	for run in DIVIDERS[i]:
		var start = Vector2(run[0],run[1])
		var end = Vector2(run[2],run[3])
		var axis = start.direction_to(end)
		var turn = Vector3(0,-axis.angle(),0)
		var top = Node3D.new()
		add_child(top)
		var door = Vector2(start.x,run[4]) if axis.x==0 else Vector2(run[4],start.y)
		f.doors.append(site+door)
		interior_walls.append([site+start,top,site+end])
		for j in int(start.distance_to(end))+1:
			var p = site+start+axis*j
			if p==site+door or not clear_at(p): continue
			grid.set_point_solid(Vector2i(p))
			f.dividers.append(p)
			prop(pos(p,.234),Vector3(1.01,.41,.26),"433f38",turn)
			var face = block(top,pos(p,1.176),Vector3(1.01,1.49,.181),paint)
			face.rotation = turn
			for h in [-.647,.698]:
				block(face,Vector3(0,h,0),Vector3(1.01,.078,.231),"383c37")
			if j%3==1:
				block(face,Vector3(0,.053,.101),Vector3(.72,.49,.036),"283e41")
				for h in [-.189,.31]:
					block(face,Vector3(0,h,.118),Vector3(.78,.044,.08),"bca77b")
			else:
				block(face,Vector3(-.488,0,0),Vector3(.069,1.47,.209),"635942")
		var lintel = block(top,pos(site+door,2.006),Vector3(1.248,.161,.29),"b08a57")
		lintel.rotation = turn
		for side in [-1,1]:
			block(lintel,Vector3(.542*side,-.981,0),Vector3(.092,1.996,.243),"846849")
			block(lintel,Vector3(.542*side,-.54,0),Vector3(.105,.129,.25),"e5ac55")
		prop(pos(site+door,.072),Vector3(1.01,.026,.479),"b9a16b",turn)
