extends Node3D

const YAW = 0.52
const HOME = Vector2(0,10)
const CELL_ROOMS = [Vector2(-6,6),Vector2(6,-6),Vector2(16,6)]
var journal
var legacy_cast = false
var places
var doors
var openings
var distress
var relief
var supply
var defense
var construction
var rescue
var townsfolk
var city
var succession
var velocity = Vector2.ZERO
var ram_cooldown = 0.
var player = HOME
var hero
var tracks
var activities
var upper_cover=[]
var solid_view=false
var rig
var shoulder=false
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

var armory
var loadout
var fieldwork
var motion
var tailor

var fitting

func actor(p,ally,id=-1,profile=null,parent=null):
	var n = Node3D.new()
	(self if parent==null else parent).add_child(n)
	n.position = pos(p)
	if ally and profile==null: profile = people[id]
	var jacket = profile.coat if ally else ["7e4031","493930","5b6548","815337"].pick_random()
	n.set_meta("jacket",jacket)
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

var crossings
var ops
var bonds
var outbreak
var daily=preload("res://daily.gd").new()
var field=preload("res://site_search72.gd").new()
var loft=preload("res://loft78.gd").new()
var traverse=preload("res://traverse74.gd").new()
var facilities=preload("res://facilities73.gd").new()
var patrol=preload("res://patrol.gd").new()

func spawn(p,kind=-1,mutation=-1,raider=false):
	if enemies.size()>=(128 if raider or not game_ready else 112): return
	p = free_place(p)
	if p==null or (game_ready and not raider and daily.buffer(self,p)): return
	enemies.append({"body":actor(p,false),"p":p,"hp":2,"delay":0.0,"target":p})
	if mutation<0: mutation=outbreak.roll(self,p)
	if kind<0: kind=0 if defense.day<=2 else randi_range(0,2)
	infected.assign(enemies.back(),kind)
	outbreak.assign(self,enemies.back(),mutation)
	enemies.back().hp+=mini(5,int((defense.day-1)/3))

var transfer
var journey

# Load components one at a time, so a failed optional script cannot
# interrupt construction of the HUD or leave half the fields unset.
var component_error=""
const COMPONENTS={
	"activities":"activities",
	"tracks":"tracks",
	"stock":"stock",
	"rig":"shoulder",
	"journal":"roadbook",
	"places":"places",
	"doors":"doorwatch",
	"openings":"openings",
	"distress":"distress",
	"relief":"relief",
	"supply":"quartermaster",
	"defense":"fortify",
	"construction":"construction",
	"rescue":"rescue",
	"townsfolk":"townsfolk",
	"city":"boroughs",
	"succession":"succession",
	"armory":"armory",
	"loadout":"loadout",
	"fieldwork":"fieldwork",
	"motion":"motion",
	"tailor":"tailor",
	"fitting":"fitting",
	"crossings":"crossings",
	"ops":"operations",
	"bonds":"bonds",
	"outbreak":"outbreak",
	"transfer":"transfer",
	"journey":"journey",
	"aftermath":"aftermath",
	"instincts":"instincts",
	"frontier":"frontier",
	"terrain":"terrain",
	"mixer":"soundscape",
	"infected":"infected",
	"senses":"senses",
	"fleet":"fleet",
	"homes":"homes",
	"scavenging":"scavenging",
	"tenure":"tenure",
	"personal":"personal",
	"recovery_team":"roster",
	"rooms":"rooms",
	"homestead":"homestead",
	"command":"baseboard",
	"skills":"skills",
	"botany":"backcountry",
	"district_art":"districts",
}
func bind_components():
	for id in COMPONENTS:
		if get(id)!=null: continue
		component_error=COMPONENTS[id]+".gd"
		var module=load("res://"+component_error)
		if module==null or not module.can_instantiate(): return false
		set(id,module.new())
		if get(id)==null: return false
	component_error=""
	pockets=personal.SLOTS.duplicate()
	return true

func _ready():
	if OS.has_feature("android"): Engine.max_fps=30
	sphere_geometry.radial_segments = 16
	sphere_geometry.rings = 8
	sphere_geometry.height = 1
	var overlay=CanvasLayer.new()
	overlay.layer=20
	add_child(overlay)
	overlay.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(sync_hud)
	sync_hud()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_font=ThemeDB.fallback_font
	var font_script=load("res://thai.gd")
	if font_script and font_script.can_instantiate(): ui_font=font_script.make()
	if not bind_components():
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		return
	hud.draw.connect(draw_hud)
	var resume = read_run() if auto_save and launch_mode!=1 else []
	if launch_mode==2:
		if resume.is_empty() or not transfer.valid(resume):
			component_error="อ่านช่องเซฟนี้ไม่ได้"
			return
		prepare_world(resume)
	elif not resume.is_empty(): journey.menu(self,resume)
	else: prepare_world([])

var coastlands=preload("res://coastlands.gd").new()
var outskirts=preload("res://outskirts.gd").new()

func prepare_world(resume):
	coastlands.enabled=resume.is_empty() or (resume[24].size()>23 and resume[24][23].get("coast64",{}).get("enabled",false))
	outskirts.expanded=resume.is_empty() or (resume[24].size()>23 and resume[24][23].get("district63",{}).get("expanded",false))
	city.regional = resume.is_empty() or (resume[24].size()>=24 and resume[24][23].get("regional",false)==true)
	legacy_cast = not resume.is_empty() and (resume[24].size()<24 or resume[24][23].get("legacy_cast",true))
	if not resume.is_empty():
		run_seed = resume[25]
		if resume[24].size()>9: journey.choice = resume[24][9]
	elif run_seed<=0:
		var entropy = RandomNumberGenerator.new()
		entropy.randomize()
		run_seed = entropy.randi_range(1,2147483646)
	if resume.is_empty():
		SITES = [Vector2(-108,-111),Vector2(5,-148),Vector2(144,-66),Vector2(116,115),Vector2(-68,146),Vector2(-150,43)]
	else:
		# Save the actual layout, including older islands with the original spacing.
		SITES = resume[22].keys()
	if SITES.size()==6: SITES.append_array(NEW_BASES)
	if resume.is_empty(): SITES.append_array(facilities.SITES)
	profile_rng=roll_profiles()
	journey.prepare(self)
	if resume.is_empty():
		# Keep the dedicated medic. New specialists have a community skill
		# distinct from the trade in their pre-outbreak story.
		for id in [0,2,4,6]:
			people[id+1].job=6+posmod(run_seed+int(id/2),4)
		journey.start(self)
	else:
		people[0] = journey.candidates[journey.choice]
		if resume[24].size()>19:
			people[0] = resume[24][19]
		elif resume[24].size()>15 and not resume[24][15].is_empty():
			var id = resume[24][15].back()
			people[0] = people[id+1].duplicate()
			people[0].origin_id = id
		request_game(resume)

var profile_rng
var boot_step=0
var load_data=[]
var launch_error=false
var game_ready=false
var menu_draws=0
var startup_drawn=false

func sync_hud():
	hud.size=get_viewport().get_visible_rect().size
	hud.queue_redraw()

func request_game(resume):
	if boot_step or game_ready: return
	fingers.clear()
	pinch.clear()
	shooting=false
	load_data=resume
	boot_step=1
	hud.queue_redraw()
	# Direct simulation harnesses can request a synchronous startup.
	if not auto_save:
		while boot_step>0 and not launch_error: load_next()

func load_next():
	hud.queue_redraw()
	if boot_step==1:
		boot_step=2
	elif boot_step==2:
		launch_error=true
		create_map()
		if coast.size()!=240 or city.buildings.is_empty(): return
		boot_step=3
		launch_error=false
	elif boot_step==3:
		launch_error=true
		finish_map()
		if origins.size()<8 or crossings.rooms.size()!=8: return
		boot_step=4
		launch_error=false
	elif boot_step==4:
		launch_error=true
		begin_world(load_data)
		if not game_ready: return
		var fresh=load_data.is_empty()
		load_data=[]
		boot_step=0
		launch_error=false
		if auto_save and fresh: checkpoint()
	hud.queue_redraw()

func create_map():
	grid.region = Rect2i(-370,-370,741,741)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-37,-47,0)
	sun.shadow_enabled = not OS.has_feature("android")
	sun.directional_shadow_max_distance = 55
	sun.shadow_bias = .045
	sun.shadow_normal_bias = .35
	sun.shadow_blur = 1.24
	# Allocate the mobile render target once. Preset changes only adjust existing passes.
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.
	sun.light_color = Color("ffe7c5")
	sun.light_energy = 1.35
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("293f3e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0e4ff")
	env.ambient_light_energy = .62
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.037
	env.adjustment_saturation = .93
	camera.environment = env
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	camera.far = 85.
	camera.rotation = Vector3(deg_to_rad(-46),YAW,0)
	var road = block(self,Vector3(0,-.11,0),Vector3(756,.22,756),"404442")
	asphalt = ShaderMaterial.new()
	asphalt.shader = preload("res://street.gdshader")
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road.material_override = asphalt
	camera.position=pos(HOME,.52)+camera.basis.z*28.
	camera.current=true
	seed(741)
	build_island()

func finish_map():
	for x in [-16,-6,6,16]:
		for z in [-6,6]:
			storefront(x,z)
	landscape()
	stock.ration(self)
	stock.distribute(self)
	coastlands.provision(self)
	journal.bind(self)
	crossings.build(self)
	stock.loose_supplies(self)
	outfit.supply(self)
	daily.snapshot(self)
	streets.flush(self)
	roll_locations(profile_rng)

func begin_world(resume):
	stock.expand(pockets)
	xp = skills.initial(people[0])
	hp = skills.max_hp(self)
	energy = skills.max_energy(self)
	player = origins[0]
	RESCUE = origins[4]
	hero = actor(player,true,0)
	setup_supplies()
	outskirts.newcomers(self)
	fleet.setup(self,resume[17][9] if not resume.is_empty() and resume[17].size()>9 else [])
	mark_medic()
	setup_district()
	for p in [Vector2(-11,2),Vector2(11,5)]:
		spawn(p)
	setup_weather()
	if resume.is_empty():
		for e in enemies.duplicate():
			if origins.any(func(pt):return pt.distance_to(e.p)<3.4):
				e.body.queue_free()
				enemies.erase(e)
		if start_region<6:
			for i in 2: spawn_local()
		notice = people[0].name+"  •  "+HERO_TALENTS[people[0].perk][0]
		notice_time = 4
	else:
		if resume[24].size()>23: rescue.restore(self,resume[24][23].get("rescues",[]))
		if resume[24].size()>23: recovery_team.restore(self,resume[24][23].get("avatars",{}))
		restore(resume)
	var expansion = resume[24][23] if not resume.is_empty() and resume[24].size()>23 else {}
	ops.restore(self,expansion.get("ops",[]))
	if expansion.has("social"): bonds.data=expansion.social.duplicate(true)
	outbreak.roaming.restore(self,expansion.get("groups66",[]))
	outbreak.elapsed=expansion.get("elapsed48",0.)
	outbreak.countdown=expansion.get("wave48",105.)
	personal.restore(expansion)
	construction.restore(self,expansion.get("works",[]))
	townsfolk.setup(self,expansion.get("groups",[]),expansion.get("portraits",[]),expansion.get("human_hp",false))
	aftermath.restore(self,expansion.get("remains",[]))
	scavenging.restore(self,expansion.get("search_progress",{}))
	relief.restore(expansion.get("relief",[]))
	homestead.surveyed = expansion.get("surveyed",[]).filter(func(pt):return forts.has(pt))
	if camp!=HOME and camp not in homestead.surveyed: homestead.surveyed.append(camp)
	tenure.setup(self,expansion.get("tenure",[]))
	traverse.build(self)
	openings.prepare(self,expansion.get("portals",[]),expansion.get("doors77",false)==true)
	doors.restore(self,expansion.get("latches",{}))
	coastlands.found=expansion.get("coast64",{}).get("found",[])
	if city.target in city.avenues.camps: city.target=null
	construction.upkeep.reserve=expansion.get("reserve84",-1)
	supply.automatic = expansion.get("auto_ammo",true) if expansion.has("orders53") else true
	patrol.stance=expansion.get("orders53",1)
	patrol.car_away=guards.any(func(g):return g.life.has("trip") and g.life.trip.car)
	patrol.restore_vehicle(self)
	daily.home_addons=expansion.get("yards53",{})
	command.restore(self,expansion.get("batches",{}))
	frontier.restore(self,expansion)
	tracks.restore(expansion.get("paths",null))
	crossings.restore(self,expansion.get("crossings",[]))
	defense.restore(self,expansion.get("defenses",[]),expansion.get("wire85",{}))
	for pt in frontier.panels: frontier.reinforce(self,pt)
	distress.restore(self,expansion.get("distress",[]))
	for i in expansion.get("climbs53",{}):
		if i<enemies.size() and camp!=HOME and homestead.near_wall(self,expansion.climbs53[i][0],3.): enemies[i].cross=expansion.climbs53[i]
	daily.refresh(self)
	skills.restore_profiles(self)
	outskirts.populate(self,expansion.get("district63",{}))
	daily.decorate(self)
	relay_online=true
	boxes.clear()
	reseat()
	setup_effects()
	mixer.setup(self)
	refresh_vehicle()
	apply_light()
	setup_blades()
	choose_weapon(selected)
	# Older saves use the passenger flag for every member on a trip.
	# Recreate actual occupancy and the parked mission vehicle before drawing.
	for member in guards:
		if member.life.has("trip") and member.life.trip.get("lead",-1)==member.id:
			patrol.tick(self,member,0.)
	follow()
	game_ready=true
	camera_hint()

func reseat():
	# A road or building introduced in a new version may overlap a saved vehicle.
	if not truck_clear(car_pos,truck.rotation.y,false):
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
	if not shoulder and camera.projection!=Camera3D.PROJECTION_ORTHOGONAL: rig.overhead(self)
	homestead.roofs(self)
	update_roofs()
	loft.light(self)
	if solid_view!=shoulder:
		solid_view=shoulder
		for node in upper_cover: node.visible=shoulder
		if shoulder:
			for row in interior_walls: row[1].visible=true
	if shoulder:
		rig.place(self)
		if not traverse.flight.is_empty(): camera.position+=hero.position-pos(player)
		return
	for row in interior_walls:
		var offset = player-Geometry2D.get_closest_point_to_segment(player,row[0],row[2])
		row[1].visible = (row.size()>3 and forts[row[3]].roof.visible) or not (offset.length_squared()<5.4 and offset.dot(Vector2(.49,.87))<.18)
	camera.position = pos(player,.85 if view_mode==1 else .52)+camera.basis.z*28+camera.basis.y*kick
	if not traverse.flight.is_empty(): camera.position+=hero.position-pos(player)

var aftermath
var instincts
var frontier
var terrain
var mixer
var infected
var senses

func clear_at(p):
	return abs(p.x)<370 and abs(p.y)<370 and not grid.is_point_solid(Vector2i(p.round())) and not terrain.hits(p,0.) and not homes.hits(p,0.)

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
		if g.body!=body and not g.in_car and g.hp>0 and not (g.active and g.get("tower",false)) and q.distance_squared_to(g.p)<SPACE2: return true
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
	if fleet.hp<=0 or ops.car[0]<=0.:
		if ops.car[0]<=0.:
			notice="น้ำมันหมด • เติมน้ำมันในเมนูรถ"
			notice_time=1.
		velocity = Vector2.ZERO
		return
	var engine=.45+.005*fleet.motor.state(ops.car)[6]
	var starting_point = player
	var yaw = truck.rotation.y
	# Integrate acceleration at the same small intervals used by vehicle sweeps.
	var count = maxi(1,ceili(dt*155))
	var tick = dt/count
	for i in count:
		ram_cooldown = maxf(0.,ram_cooldown-tick)
		var throttle=frontier.pedal if frontier.pedal else -axis.y if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_S) else 0.
		var speed=velocity.dot(Vector2.UP.rotated(-yaw))
		var target_speed=engine*throttle*fleet.SPEED[fleet.kind]*(.48 if ops.car[1] else 1.)*(.34 if throttle<0 else 1.)
		var accel=27. if speed*throttle<0 else 5.8 if throttle==0 else fleet.ACCEL[fleet.kind]*(1.+.1*people[0].get("driver",0))*(.53 if throttle<0 else 1.)
		speed=move_toward(speed,target_speed,accel*tick)
		if absf(speed)<.001:
			velocity=Vector2.ZERO
			continue
		var angle=yaw-axis.x*tick*fleet.TURN[fleet.kind]*clampf(speed/3.,-1.,1.)
		if truck_clear(player,angle): yaw=angle
		velocity=Vector2.UP.rotated(-yaw)*speed
		var target = player+velocity*tick
		if not truck_clear(target,yaw,true,false):
			if velocity.length()>4.5:
				if velocity.length()>9.5: ops.car[1]=true
				fleet.damage(self,roundi(velocity.length()*1.25),"impact")
				mixer.play(self,"slam",player,-3.,6.,.57)
			velocity = Vector2.ZERO
			break
		if not bump(target,yaw) or fleet.hp<=0:
			velocity = Vector2.ZERO
			break
		player = target
		car_pos = player
		truck.rotation.y = yaw
	truck.rotation.y = yaw
	ops.car[0]=maxf(0.,ops.car[0]-player.distance_to(starting_point)*fleet.FUEL[fleet.kind])
	fleet.turn_wheels(self,(player-starting_point).dot(Vector2.UP.rotated(-yaw)))

func bump(at,yaw):
	for e in enemies.duplicate():
		if vehicle_gap(e.p,at,yaw)>=RADIUS: continue
		var local = (e.p-player).rotated(yaw)
		var outward = (local-local.clamp(-TRUCK_HALF,TRUCK_HALF)).normalized().rotated(-yaw)
		var speed = maxf(0.,velocity.dot(outward))
		if speed<1.6 or e.get("ram_lock",0.)>0: return false
		var damage = clampi(floori(speed/2.6),1,4)
		distress.hit(e)
		e.hp -= damage
		fleet.damage(self,damage,"impact")
		kick = minf(.22,.018*speed)
		if ram_cooldown<=0:
			sounds[3].pitch_scale = .68+speed*.035
			sounds[3].play()
			senses.noise(self,at,6.+speed)
			ram_cooldown = .18
		dust_hits.append([pos(e.p,.91),.24])
		velocity *= .82
		if e.hp<=0:
			tenure.earn(5)
			collapse(e.body,outward)
			enemies.erase(e)
		else:
			e.ram_lock = .6
			e.stagger = .35+speed*.073
			e.p = move_actor(e.p,outward*(.23+speed*.14),e.body)
			e.body.position = pos(e.p)
			if vehicle_gap(e.p,at,yaw)<RADIUS: return false
	return true

func door_point(body,seat=0):
	if seat>0:
		var rear=1.34 if fleet.motor.SHAPE[fleet.kind]==0 else .61
		var local=Vector2(1.43 if seat==2 else -1.43,-.22 if seat==1 else rear)
		var preferred=car_pos+local.rotated(-truck.rotation.y)
		if floor_clear(preferred) and not occupied_by_actor(preferred,body): return preferred
	for y in [0.,.68,-.68,1.36,-1.36]:
		for x in [1.34,-1.34]:
			var q = car_pos+Vector2(x,y).rotated(-truck.rotation.y)
			if floor_clear(q) and not occupied_by_actor(q,body): return q
	for y in [2.,-2.]:
		var q = car_pos+Vector2(0,y).rotated(-truck.rotation.y)
		if floor_clear(q) and not occupied_by_actor(q,body): return q
	if seat>0:
		for radius in [2.3,3.,3.7,4.4]:
			for i in 24:
				var dest=car_pos+Vector2.RIGHT.rotated(i*TAU/24.)*radius
				if not floor_clear(dest) or occupied_by_actor(dest,body): continue
				var clear=true
				for j in range(1,21):
					var sample=car_pos.lerp(dest,j*.05)
					if car_distance(sample)>.01 and not clear_at(sample):
						clear=false
						break
				if clear: return dest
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
	if activities!=null: activities.stop(self)
	if rig!=null: rig.finger=-1
	frontier.release()
	fingers.clear()
	pinch.clear()
	shooting = false
	if hero==null or result!="": return
	if auto_save: checkpoint()
	waiting = true
	mixer.suspend(self,true)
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
	if not shoulder and e is InputEventScreenTouch and e.pressed:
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
	if component_error!="" or (not game_ready and not boot_step and not journey.choosing): return
	if boot_step:
		if launch_error and ((e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed or e.is_action_pressed("ui_accept")):
			get_tree().reload_current_scene()
		return
	if (e is InputEventScreenTouch and e.index==frontier.finger and not e.pressed) or (e is InputEventMouseButton and frontier.finger==-2 and not e.pressed): frontier.release()
	if e is InputEventScreenDrag and e.index==frontier.finger and not frontier.control(self,int(frontier.pedal>0)).grow(25).has_point(e.position): frontier.release()
	if e is InputEventScreenTouch and not e.pressed:
		pinch.erase(e.index)
		if rig.finger==e.index: rig.finger=-1
		fingers.erase(e.index)
	if fitting.stage:
		fitting.action(self,e)
		return
	if waiting and mixer.handle(self,e): return
	if waiting or (journey.choosing and not journey.confirm):
		if transfer.handle(self,e): return
		if journey.choosing and not journey.replace_save and (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and journey.back_rect(self).has_point(e.position):
			get_tree().reload_current_scene()
			return
	if waiting:
		var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
		if tap and graphics_button().has_point(e.position):
			cycle_detail()
			hud.queue_redraw()
			return
		if (tap and pause_rect(0).has_point(e.position)) or e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel"):
			waiting = false
			mixer.suspend(self,false)
			hud.queue_redraw()
		elif tap and pause_rect(1).has_point(e.position) and save_status=="SAVED":
			get_tree().reload_current_scene()
		return
	if result=="" and tenure.handle(self,e): return
	if not waiting and result=="" and (journal.shown or map_open) and journal.input(self,e): return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_P and hero!=null:
		pause_game()
		return
	if journey.choosing and not journey.confirm and e.is_action_pressed("ui_cancel"):
		get_tree().reload_current_scene()
		return
	if journey.input(self,e): return
	if result != "":
		if e.is_action_pressed("ui_accept") or ((e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and restart_rect().has_point(e.position)):
			get_tree().reload_current_scene()
		return
	if team_input(e): return
	if patrol.controls(self,e): return
	if managing:
		fort_input(e)
		return
	if opened!=null or pack:
		bag_input(e)
		return
	if not traverse.flight.is_empty() or not openings.vault.is_empty() or traverse.burst>0.: return
	if not traverse.route.is_empty():
		if (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_E) or ((e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and action_button().has_point(e.position)): traverse.route.clear()
		return
	if not map_open and traverse.handle(self,e): return
	if not map_open and activities.handle(self,e): return
	if not map_open and frontier.input(self,e): return
	if not map_open and scavenging.handle(self,e): return
	if frontier.climb>=0: return
	if not map_open and openings.use(self,e): return
	if not map_open and zoom_input(e): return
	if handle_ui(e): return
	if shoulder and rig.handle(self,e): return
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
	if OS.has_feature("android"): Engine.max_fps=30
	if options_delay>0.: store_options()
	# Before a campaign starts these nodes have no parent yet. Loading
	# a portable checkpoint also reloads this scene from the picker.
	for resource in [camera,lamp,truck,flash_light,flag,atmosphere,torch,fleet.headlight if fleet!=null else null]:
		if is_instance_valid(resource) and resource.get_parent()==null: resource.free()

func _notification(what):
	if not is_node_ready() or component_error!="": return
	if boot_step:
		if what==NOTIFICATION_WM_GO_BACK_REQUEST: get_tree().reload_current_scene()
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST]:
		if options_delay>0.: store_options()
		pause_game()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if not transfer.pending.is_empty():
			transfer.pending = []
			hud.queue_redraw()
		elif mixer.shown: mixer.close(self)
		elif waiting:
			mixer.suspend(self,false)
			waiting = false
			hud.queue_redraw()
		elif tenure.panel!=null: tenure.close(self)
		elif team_open: hub.back(self)
		elif map_open: toggle_map()
		elif pack or opened!=null: bag_action(7)
		elif managing:
			managing=false
			hud.queue_redraw()
		elif hero!=null: pause_game()
		elif journey.confirm:
			journey.confirm = false
			hud.queue_redraw()
		elif journey.choosing: get_tree().reload_current_scene()
		else: get_tree().quit()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if rig!=null: rig.finger=-1
		if auto_save and result=="" and not waiting: checkpoint()
		fingers.clear()
		pinch.clear()
		shooting = false

func aim_world(v):
	if shoulder: return Vector2.UP.rotated(-rig.yaw)
	return Vector2(v.x,v.y/0.71934).normalized().rotated(-YAW)

func gun_index():
	return maxi(0,stock.GUNS.find(selected))

func mag():
	var i = gun_index()
	return rounds[i] if i<2 else stock.cylinders[i-2]

func ammo():
	return stock.counts.Shells if selected=="Shotgun" else reserve[int(selected in ["Rifle","DMR"])]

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
	tenure.earn(5)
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
	var distance = [10.,14.,12.,7.,9.,21.][gun_index()]+.75*skills.effect(0,0)+(2.8 if inherited(4) else 0.)
	var victim = null
	for enemy in targets_in_reach():
		var delta_p = enemy.p-player
		var length_p = delta_p.length()
		if length_p>=distance:
			continue
		if direction!=Vector2.ZERO and (direction.dot(delta_p)<0 or abs(direction.cross(delta_p))>(1.35 if selected=="Shotgun" else .61)):
			continue
		var visible=daily.shot(self,player,enemy.p)
		if visible:
			victim = enemy
			distance = length_p
	var nest=tenure.target(self,direction,distance,.64)
	if nest!=null:
		var point=tenure.nests[nest].at
		distance=player.distance_to(point)
		direction=player.direction_to(point)
		victim=null
	elif victim:
		skills.shot(self,distance,selected)
		direction = player.direction_to(victim.p)
		victim.stagger = .13+.06*skills.effect(0,2)
		skills.follow_through(self,null,victim,player,true)
		distress.hit(victim)
		victim.hp -= instincts.shot(self,gun_index(),distance,null,victim.has("faction"))
		if selected=="Shotgun":
			for other in enemies.duplicate():
				if other==victim or player.distance_to(other.p)>7. or player.direction_to(other.p).dot(direction)<.95 or not clear_line(player,other.p): continue
				other.stagger = .48
				distress.hit(other)
				other.hp -= 2 if player.distance_to(other.p)<3.5 else 1
				if other.hp<=0:
					tenure.earn(5)
					collapse(other.body,player.direction_to(other.p))
					enemies.erase(other)
		if victim.hp<=0:
			defeated(victim,direction)
	elif direction==Vector2.ZERO:
		return
	else:
		for i in range(1,int(distance*6)+1):
			if not clear_at(player+direction*i/6.0) or inside_car(player+direction*i/6.0,.01):
				distance = i/6.0
				break
	hero.rotation.y = atan2(-direction.x,-direction.y)
	trace = player+direction*distance
	charge(-1)
	beam = .075
	ops.plan.wear[gun_index()]=mini(100,ops.plan.wear[gun_index()]+1)
	cooldown = (1.+.004*ops.plan.wear[gun_index()])*[.29,.16,.51,.94,.095,1.08][gun_index()]*(1.0-.045*rank_of(xp[0]))*(1.-.04*skills.effect(0,1))*(.72 if inherited(0) else 1.)*instincts.cadence(people[0])
	aim_time = .72
	combat_pose(hero,true,0)
	blast(hero,trace,victim!=null or nest!=null,rifle)
	if nest!=null: tenure.hit(self,nest,4 if selected in ["Shotgun","DMR"] else 3 if rifle else 2)
	kick = .105 if rifle else .075
	dry_switch()

func _process(dt):
	if boot_step:
		if not launch_error: load_next()
		return
	if options_delay>0.:
		options_delay -= dt
		if options_delay<=0.: store_options()
	if waiting:
		if mixer.shown: mixer.preview_tick(dt)
		return
	if mixer.ready:
		mixer.suspend(self,result!="")
		var stop_motion = tenure.panel!=null or team_open or managing or pack or map_open or opened!=null or journey.talking!=null
		if not mixer.suspended:
			for k in ["engine","tires"]:
				var n=mixer.loops[k]
				if n.stream_paused!=stop_motion: n.stream_paused=stop_motion
			if mixer.delivery!=null and mixer.delivery.stream_paused!=stop_motion: mixer.delivery.stream_paused=stop_motion
	if fitting.stage:
		fitting.tick(self,dt)
		return
	if pack and opened==null and not near_store():
		var k = inspect_key()
		if k!="": armory.inspect(self,k)
	if journey.talking!=null: journey.animate(dt)

func _physics_process(dt):
	if not game_ready: return
	field.close_trunk(self,dt)
	if waiting or journey.choosing or journey.talking!=null: return
	if tenure.panel!=null or team_open or managing or pack or map_open or opened!=null: return
	if result!="":
		return
	if not fleet.cabin.approach.is_empty():
		fleet.cabin.walk_in(self,dt)
		follow()
		hud.queue_redraw()
		return
	if fleet.cabin.remaining>0:
		fleet.cabin.tick(self,dt)
		follow()
		hud.queue_redraw()
		return
	frontier.push_delay=maxf(0.,frontier.push_delay-dt)
	traverse.rest=maxf(0.,traverse.rest-dt)
	var on_steps=not traverse.route.is_empty()
	var leaping=traverse.burst>0.
	var climbing = not traverse.flight.is_empty() or not openings.vault.is_empty() or frontier.climb>=0 or on_steps or leaping
	openings.tick(self,dt)
	update_fx(dt)
	mixer.tick(self,dt)
	stock.tick(self,dt)
	if windmill:
		var angle=windmill.rotation.z
		windmill.rotation.z+=dt*.42
		if floori(angle*2./PI)!=floori((angle+dt*.42)*2./PI) and angle<PI-.04:
			var mill_at=Vector2(windmill.global_position.x,windmill.global_position.z)
			mixer.play(self,"hinge",mill_at,-16.,15.,.51,1)
	aim_time = maxf(0,aim_time-dt)
	production(dt)
	clock = fmod(clock+dt*CLOCK_SPEED,240.)
	if Engine.get_physics_frames()%(2 if driving else 4 if quality<2 else 3)==0: apply_light()
	cooldown -= dt
	grace -= dt
	beam -= dt
	wave -= dt
	if shoulder: rig.step(self,dt)
	var walk = stick(true)+Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if not driving:
		frontier.release()
		walk = walk.rotated(-rig.yaw if shoulder else -YAW)
	activities.tick(self,dt,walk.length()>.05,shooting or Input.is_key_pressed(KEY_SPACE) or fingers.values().any(func(f):return not f.left))
	tenure.tick(self,dt,walk.length()>.12 or Input.is_key_pressed(KEY_SPACE) or fingers.values().any(func(f):return not f.left))
	if searching!=null:
		var attack = shooting or Input.is_key_pressed(KEY_SPACE) or fingers.values().any(func(f):return not f.left)
		if walk.length()>.12 or attack: searching = null
		else:
			advance_search(dt)
			if opened!=null: return
	if not traverse.flight.is_empty(): traverse.stair_tick(self,dt)
	elif on_steps: traverse.advance(self,dt)
	elif leaping: traverse.move(self,dt)
	elif not climbing:
		travel(walk.limit_length(),dt)
		hero.position = pos(player,hero.position.y if not driving else 0.)
	fleet.cabin.tick(self,dt)
	tracks.record(self)
	motion.soil(hero,hp,skills.max_hp(self))
	recovery_team.hero_tick(self,dt,walk.length()>.05)
	follow()
	var right = stick(false)
	if climbing: pass
	elif swing_time>0:
		hero.rotation.y = atan2(-swing_dir.x,-swing_dir.y)
	elif not driving and (shooting or right.length()>.2 or (shoulder and (aim_time>0. or walk.length()<.1))):
		var manual = aim_world(hud.get_local_mouse_position()-hud.size/2 if shooting else right)
		hero.rotation.y = atan2(-manual.x,-manual.y)
	elif walk.length()>.1 and cooldown<0 and aim_time<=0:
		hero.rotation.y = atan2(-walk.x,-walk.y)
	notice_time -= dt
	if frontier.climb>=0: frontier.climbing(self,dt,walk)
	elif not climbing: animate_player(dt,walk.length())
	crossings.tick(self)
	ops.tick(self,dt)
	facilities.update(self)
	bonds.tick(self,dt)
	outbreak.tick(self,dt,walk.length()<.1 and not climbing and not shooting)
	aftermath.tick(self,dt)
	doors.tick(self,dt)
	defend(dt)
	townsfolk.tick(self,dt)
	rescue.tick(self)
	construction.tick(self,dt)
	defense.tick(self,dt)
	distress.tick(self,dt)
	if not driving and not relay_online and boxes.is_empty() and player.distance_to(HOME)<1.5:
		relay_online = true
		notice = "เปิดแผนที่กลางเกาะแล้ว • อะไหล่ +3"
		parts += 3
		notice_time = 4
	region_tick(dt)
	if cooldown<=0 and not climbing:
		if shooting:
			fire(aim_world(hud.get_local_mouse_position()-hud.size/2))
		elif Input.is_key_pressed(KEY_SPACE):
			fire(aim_world(Vector2.ZERO) if shoulder else Vector2.ZERO)
		else:
			for f in fingers.values():
				if not f.left and Time.get_ticks_msec()>=f.get("ready",0):
					var axis = stick(false)
					fire(aim_world(axis) if shoulder or axis.length()>.2 else Vector2.ZERO)
					break
	if wave<=0 and enemies.filter(func(e):return e.p.distance_squared_to(player)<2500.).size()<mini(28,4+2*(defense.day-1)):
		wave = maxf(3.,12.-defense.day)*(.8 if night() else 1.)
		spawn_local()
	for e in enemies:
		if e.get("wire_slow",0.)>0: e.wire_slow-=dt
		if e.get("ram_lock",0.)>0: e.ram_lock -= dt
		if e.get("stagger",0)>0:
			e.stagger -= dt
			e.body.rotation.x = .335*smoothstep(0.,.22,e.stagger)
			e.body.get_node("Contact").rotation.x = -e.body.rotation.x
			continue
		# Stagger distant idle checks. Noise and active searches wake immediately.
		var sense_dt = dt+e.get("sleep_time",0.)
		if e.get("mode","idle")=="idle" and not e.has("over") and not e.has("heard") and player.distance_squared_to(e.p)>900. and sense_dt<.24+float(e.body.get_instance_id()%8)*.014:
			e.sleep_time = sense_dt
			continue
		e.sleep_time = 0.
		if daily.attack(self,e,dt): continue
		var contact = senses.perceive(self,e,sense_dt)
		outbreak.react(self,e,contact,sense_dt)
		mixer.enemy(self,e,sense_dt,contact!=null and contact[2])
		if outbreak.vault(self,e,contact,dt): continue
		if crossings.attack(self,e,dt): continue
		if frontier.assault(self,e,dt,contact): continue
		if doors.attack(self,e,contact,dt): continue
		if contact==null:
			frontier.roam(self,e,sense_dt)
			continue
		var focus = contact[0]
		var prey = contact[1]
		e.delay -= dt
		if e.delay<=0 or e.p.distance_to(e.target)<.12:
			e.target = next_step(e.p,focus)
			e.delay = .32
		var axis = e.p.direction_to(e.target)
		if not contact[2] or (not (driving and prey==null and car_distance(e.p)<.48) and e.p.distance_to(focus)>.82):
			var before = e.p
			e.p = move_actor(e.p,axis*minf(e.p.distance_to(e.target),dt*infected.speed(e,contact[2],dt)*outbreak.speed(self,e)),e.body)
			e.body.position = pos(e.p)
			if not axis.is_zero_approx(): e.body.rotation.y = atan2(-axis.x,-axis.y)
			infected.advance(self,e,dt,before.distance_to(e.p),false)
		else:
			infected.advance(self,e,dt,0.,true)
			e.body.rotation.y = atan2(e.p.x-focus.x,e.p.y-focus.y)
			if prey==null:
				if grace<=0 and result=="":
					searching = null
					mixer.play(self,"hurt",e.p,-4.,6.,.86)
					if driving: fleet.damage(self,4)
					else:
						var injury=instincts.bite(self)+mini(8,int((defense.day-1)/2))+(6 if e.get("variant",0)==5 else 0)
						hp-=injury
						recovery_team.wound(self,null,injury,e.get("strain",0))
					grace = .75
					if hp<=0:
						if succession.pass_on(self): return
						result = "SIGNAL LOST"
				continue
			if prey.hit<=0:
				harm_survivor(prey,instincts.bite(self,prey)+mini(8,int((defense.day-1)/2))+(6 if e.get("variant",0)==5 else 0),e.get("strain",0))

	hud.queue_redraw()

	if auto_save:
		save_timer -= dt
		if result!="":
			if FileAccess.file_exists(slot): DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
			auto_save = false
		elif save_timer<=0: checkpoint()

var ui_font

func label_at(p,txt,size,color):
	txt = thai(txt)
	hud.draw_string_outline(ui_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color("101918ab"))
	hud.draw_string(ui_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_hud():
	if boot_step:
		var mid=hud.size*.5
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("102326"))
		label_at(mid+Vector2(-264,-76),"LAST FRONTIER    /    0.86.0",25,Color("ffcb7c"))
		var message=["","กำลังเริ่มเกม","กำลังสร้างเกาะและถนน","กำลังจัดอาคารและเสบียง","กำลังเตรียมผู้รอดชีวิต"][boot_step]
		if launch_error: message="โหลดไม่สำเร็จ ขั้นที่ %d • แตะเพื่อกลับหน้าแรก"%boot_step
		label_at(mid+Vector2(-264,-6),message,23,Color.WHITE)
		hud.draw_rect(Rect2(mid+Vector2(-264,40),Vector2(528,8)),Color("344a4c"))
		hud.draw_rect(Rect2(mid+Vector2(-264,40),Vector2(120*boot_step,8)),Color("82debe"))
		return
	if waiting:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("09161bee"))
		if mixer.shown:
			mixer.draw(self)
			return
		chip(mixer.button(self),"ตั้งค่าเสียง  [S]")
		chip(graphics_button(),"กราฟิก • "+DETAIL[quality]+("  %d FPS"%FPS_LIMITS[quality] if OS.has_feature("android") else "")+"  ›")
		hud.draw_string(ui_font,hud.size/2-Vector2(320,89),"พักเกม / ตั้งค่า",HORIZONTAL_ALIGNMENT_CENTER,640,38,Color.WHITE)
		var ok = save_status=="SAVED"
		hud.draw_string(ui_font,hud.size/2-Vector2(320,31),"บันทึกเกมแล้ว • ช่อง %02d"%(slot_id+1) if ok else "ยังบันทึกไม่สำเร็จ",HORIZONTAL_ALIGNMENT_CENTER,640,21,Color("96e4ca"))
		chip(pause_rect(0),"เล่นต่อ")
		if ok: chip(pause_rect(1),"กลับหน้าแรก")
		transfer.draw(self)
		return
	if fitting.stage:
		fitting.draw_stage(self,journey.candidates[0])
		return
	if tenure.panel!=null:
		tenure.draw(self)
		return
	if journal.shown:
		journal.draw(self)
		return
	if journey.choosing or journey.talking!=null:
		menu_draws+=1
		journey.draw(self)
		if journey.choosing and not journey.confirm: transfer.draw(self)
		if journey.choosing and not journey.replace_save and transfer.pending.is_empty(): chip(journey.back_rect(self),"กลับหน้าหลัก")
		startup_drawn=true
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
	var target = camp if relay_online else HOME
	for p in boxes:
		if target==HOME or player.distance_to(p)<player.distance_to(target):
			target = p
		if current_room==null and player.distance_to(p)<16 and not camera.is_position_behind(pos(boxes[p]+Vector2(0,3),2.6)):
			label_at(camera.unproject_position(pos(boxes[p]+Vector2(0,3),2.6))-Vector2(40,0),"POWER",18,gold)
	draw_camp_hint()
	for i in 2:
		var c=crossings.ISLES[i]
		if player.distance_to(c)<22. and current_room==null:
			var note="ส่งยาเข้าฐาน" if i==0 else "ส่งอะไหล่เข้าฐาน"
			journey.chat.fit(self,hud.size*.5+Vector2(-225,-176),crossings.NAMES[i]+" • "+(note if i in crossings.claimed else "เคลียร์รัศมี 15 ม. แล้วเดินไปกลางสี่แยก"),480,17,mint)
	if current_room==null and player.distance_to(HOME)<15 and not camera.is_position_behind(pos(HOME,1.9)): label_at(camera.unproject_position(pos(HOME,1.9))-Vector2(125,0),"สถานี • เปิดแผนที่แล้ว" if relay_online else "สถานี • ใส่แบตเตอรี่ 3 ก้อนเพื่อเปิดแผนที่",18,mint)
	if relay_online and camp==HOME: target=player
	if boxes.has(target) and current_room!=boxes[target]: target = boxes[target]+Vector2(0,3.3)
	var contact = radio_contact()
	if contact!=null and city.target==null:
		target = city.surface(contact.p)
		var dist = city.surface(player).distance_to(target)
		if dist<3.5 and room_at(player)==room_at(contact.p): radio_id = -1
		else: label_at(Vector2(29,406),"วิทยุ • "+contact.title+"  %d ม."%roundi(dist),18,Color("d3c0ff"))
	if city.target!=null: target = city.target+Vector2(0,city.buildings[city.target].z+.4)
	var mission = rescue.active()
	if mission!=null and city.target==rescue.goal(self,mission):
		var friend = rescue.survivor(self)
		if mission[1]=="escort":
			target = rescue.gate(self,mission[0])
			if not friend.in_car and (player.distance_to(friend.p)>7. or rescue.arrived(self,friend)): target = friend.p
		elif room_at(player)==city.target: target = friend.p
	if tenure.focus!=null and city.target==null: target = tenure.next_point(self,tenure.focus)
	if distress.active() and townsfolk.groups[distress.faction].base in outskirts.discovered: target = distress.gate(self)
	if city.upstairs(player):
		var level = city.levels[current_room]
		target = current_room+Vector2(1-level.x,level.z-2)
	var v = (target-player).rotated(rig.yaw).normalized() if shoulder else (camera.unproject_position(pos(target))-center).normalized()
	var tip = center+v*(144 if shoulder else 102)
	var tint = mint if boxes.is_empty() else gold
	if city.target!=null or tenure.focus!=null or contact!=null or distress.active() or city.upstairs(player): hud.draw_colored_polygon(PackedVector2Array([tip,tip-v*23+v.orthogonal()*11,tip-v*23-v.orthogonal()*11]),tint)
	draw_shots()
	stock.indicators(self)
	hud.draw_rect(Rect2(24,22,265,80),ink)
	label_at(Vector2(34,57),people[0].name+"   •   ชีวิต %d"%hp,20,Color.WHITE)
	hud.draw_rect(Rect2(42,73,226,10),Color("354448"))
	hud.draw_rect(Rect2(42,73,226.*maxf(0,hp)/skills.max_hp(self),10),mint if grace<.5 else Color.SALMON)
	hud.draw_rect(Rect2(hud.size.x-302,22,278,64),ink)
	label_at(Vector2(hud.size.x-289,48),"วันที่ %d  •  %s"%[defense.day,["ทั่วไป","เสี่ยง","เสี่ยงสูง"][outbreak.risk(self,player)]],19,tint)
	var sky=climate.title+(" • กลางคืน" if night() else "")
	if climate.storm>.35: sky+=" • เสียงเบาลง"
	journey.chat.fit(self,Vector2(hud.size.x-289,74),sky,252,17,Color("b5dbea"))
	for left in [true,false]:
		if driving and not left: continue
		var anchor = Vector2(146 if left else hud.size.x-146,hud.size.y-145)
		for f in fingers.values():
			if f.left==left:
				anchor = f.start
				break
		if driving:
			fleet.cabin.wheel(self,anchor)
			continue
		hud.draw_circle(anchor,83,Color("10212a55"))
		hud.draw_arc(anchor,83,0,TAU,64,Color("ffffff99"),3,true)
		hud.draw_circle(anchor+stick(left)*65,33,Color("ffffff45"))
		label_at(anchor+Vector2(-30,7),("เลี้ยว" if driving else ["เดิน","วิ่ง","ย่อ"][frontier.stance]) if left else "โจมตี" if selected in CLOSE or mag()+ammo()==0 else "FIRE",19,Color.WHITE)
	if result=="":
		draw_supplies()
		draw_extras()
		frontier.draw(self)
		construction.draw(self)
		activities.draw(self)
		defense.draw(self)
		relief.draw(self)
		distress.draw(self)
		draw_search()
		if not map_open:
			townsfolk.warning(self)
			tenure.hud(self)
			mixer.draw_caption(self)
			patrol.controls(self)
	if result!="":
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),ink)
		hud.draw_string(ui_font,center-Vector2(300,24),"ขาดการติดต่อ",HORIZONTAL_ALIGNMENT_CENTER,600,48,tint)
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
	var flight=city.stairs(player)
	if flight!=null and flight.dir<0: return ""
	if flight!=null and flight.has("exit"): return "ขึ้นห้องนอนชั้น 2"
	if flight!=null: return "ไปชั้น %d ด้วยบันได"%(city.levels[flight.to].storey+1)
	var step=traverse.label(self)
	if step!="": return step
	if tenure.near_nest(self)!=null: return "ทุบรังเชื้อ"
	
	if p!=null and caches[p].get("loose",false): return "หยิบ "+thai(caches[p].kind)
	if p!=null: return ("OPEN " if caches[p].seen else "SEARCH ")+caches[p].kind

	for site in forts:
		var f = forts[site]
		if f.fixed and homestead.at_table(self,site):
			if camp==site: return "MANAGE BASE"
			return "CLAIM BASE"
	if camp==HOME and not clinic and player.distance_to(camp)<2 and parts>=2:
		return "BUILD CLINIC"
	if field.trunk(self)!=-2: return "ค้นท้ายรถ"
	if fleet.nearest(self)!=-2: return "DRIVE"
	var people_here = near_people()
	if not people_here.is_empty(): return "คุยกับ "+people_here[0].title
	return ""

func interact():
	if fleet.cabin.remaining>0 or not fleet.cabin.approach.is_empty(): return
	activities.stop(self)
	if opened!=null or swing_time>0: return
	aim_time = 0.0
	if searching!=null:
		searching = null
		return
	if tenure.near_nest(self)!=null:
		tenure.smash(self)
		return
	var flight = city.stairs(player)
	if not driving and flight!=null:
		city.climb(self,flight)
		if city.room(player)==flight.to or flight.to in forts: defense.landing=flight.to
		return
	if traverse.label(self)!="":
		traverse.start(self)
		return
	var nearby = nearest_loot()
	if not driving and nearby!=null:
		begin_search(nearby)
		return
	match nearby_action():
		"CLAIM BASE":
			claim(closest_shelter())
		"MANAGE BASE":
			command.open(self)
			managing = true
			shooting = false
			fingers.clear()
			hud.queue_redraw()
		var action when action.begins_with("REPAIR GATE"):
			repair(closest_shelter())
		"ค้นท้ายรถ": field.open_trunk(self)
		"DRIVE","EXIT TRUCK":
			var prior=player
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
				if not fleet.cabin.approach_car(self): return
				player = car_pos
				if fleet.hp<=0:
					notice = "รถเสีย • ใช้อะไหล่ซ่อมก่อน"
					notice_time = 3.
			velocity = Vector2.ZERO
			driving = not driving
			sync_car()
			fleet.cabin.start(self,prior if driving else player)
			if driving and fleet.hp>0:
				notice=fleet.TRAIT[fleet.kind]
				notice_time=3.
		var action when action.begins_with("คุยกับ "):
			journey.open(self,near_people()[0])
		"BUILD CLINIC":
			construction.start(self,8,HOME,HOME+Vector2(1.4,1),2,120)

func install_clinic():
	clinic = true
	var signpost = block(self,pos(HOME+Vector2(1.4,1),2.45),Vector3(1,.95,.2),"12634c")
	block(signpost,Vector3.ZERO,Vector3(.72,.21,.24),"ffffff")
	block(signpost,Vector3.ZERO,Vector3(.21,.72,.24),"ffffff")
	clinic_sign = signpost
	position_camp()

func use_kit():
	if kits>0 and hp<recovery_team.cap(self):
		hp = min(recovery_team.cap(self),hp+(64 if inherited(7) else 40)+(20 if fleet.kind==2 and not patrol.away() and fleet.hp>0 and player.distance_to(car_pos)<3.6 else 0))
		kits -= 1
		if people[0].job==2: skills.work(self,0,1)

func toggle_pack():
	activities.stop(self)
	reset_bag()
	pack = not pack
	personal.weapons_page=false
	personal.feedback=""
	save_status = "SAVE"
	shooting = false
	fingers.clear()
	hud.queue_redraw()

func pack_button():
	return Rect2(308,22,175,76)

func use_button():
	return bag_button(0)

func action_button():
	return Rect2(Vector2(hud.size.x/2-200,hud.size.y-112),Vector2(400,82))

func inspection_button():
	return Rect2(action_button().position+Vector2(212,0),Vector2(188,82))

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
			KEY_G: pause_game()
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
		if not map_open and torch_button().has_point(e.position):
			toggle_lamp()
			return true
		if shoulder and not driving and side_button().has_point(e.position):
			rig.side=-rig.side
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
		if not pack and inspection_button().has_point(e.position) and nearby_action()=="DRIVE" and ops.local_car(self)!=-2:
			team_open=true
			ops.shown=true
			ops.section=0
			ops.reply=""
			ops.yard=false
			ops.choosing=false
			shooting=false
			fingers.clear()
			hud.queue_redraw()
			return true
		if not pack and nearby_action()!="" and action_button().has_point(e.position):
			interact()
			return true
	return pack

func chip(rect,txt):
	txt=thai(txt)
	if OS.has_feature("mobile") and txt.ends_with("]") and txt.contains(" ["):
		txt=txt.left(txt.rfind(" [")).strip_edges()
	UI.keycap(hud,ui_font,rect,txt)

func draw_supplies():
	var mint = Color("9affdf")
	draw_people()
	if not map_open: openings.draw(self)
	if not driving and searching==null and not map_open:
		var nearby = near_people()
		if not nearby.is_empty() and not nearby_action().begins_with("คุยกับ "):
			chip(talk_button(),"คุยกับ "+nearby[0].title+"  [T]")
	if not map_open and not scavenging.draw(self):
		var action = nearby_action()
		if action=="DRIVE" and ops.local_car(self)!=-2:
			chip(Rect2(action_button().position,Vector2(200,82)),"ขับรถ [E]")
			chip(inspection_button(),"ตรวจรถ")
		elif action!="": chip(action_button(),"[E]  "+action)
	var hour = int(clock*MINUTES_PER_TICK/60.)
	label_at(Vector2(510,65),"%02d:%02d   ตั้งค่า"%[hour,int(clock*MINUTES_PER_TICK)%60],21,Color.WHITE)
	if not map_open and recovery_team.remaining(people[0])>0:
		var b=people[0]
		var hint="ไปที่ห้องพยาบาลแล้วกดรักษา" if recovery_team.has_ward(self) else "ยังไม่มีห้องพยาบาล • ใช้ชุดยาได้"
		if activities.active==6: hint="รักษาอยู่"
		elif recovery_team.needs_dose(b) and not recovery_team.medicine(self,true): hint="ต้องมียาก่อนรักษา"
		elif recovery_team.has_ward(self) and not recovery_team.can_admit(self,null): hint="เตียงรักษาเต็ม"
		elif camp==HOME and clinic: hint="ไปรักษาที่คลินิกสถานี"
		if recovery_team.infected(b) and stock.counts.Cure>0: hint="มียาแก้เชื้อในกระเป๋า"
		var left=recovery_team.remaining(b)/recovery_team.speed(self)
		var illness="ติดเชื้อ" if recovery_team.infected(b) else "บาดเจ็บ • รับเชื้อ %d%%"%b.get("exposure",0)
		var band=Rect2(232,101,485,43)
		hud.draw_rect(band,Color("221514e6"))
		journey.chat.fit(self,band.position+Vector2(10,29),illness+(" / "+construction.duration_text(left) if recovery_team.has_ward(self) else "")+" • "+hint,464,18,Color("ffba91"))
	if pack: chip(save_button(),save_status)
	if driving: fleet.draw(self)
	else: chip(weapon_button(),thai(selected)+"    [Q]")
	chip(view_button(),"มุมสูง [Z]" if shoulder else "ข้ามไหล่ [Z]")
	if shoulder and not driving: chip(side_button(),"ไหล่ขวา" if rig.side>0 else "ไหล่ซ้าย")
	chip(zoom_rect(0),"-")
	chip(zoom_rect(1),"+")
	
	chip(torch_button(),"ไฟ "+("ปิด" if not lamp_on else "เปิด")+" [L]")
	chip(pack_button(),"กระเป๋า [Tab]")
	chip(team_button(),"SOS • ชุมชน" if patrol.emergency(self) else "ชุมชน [C]")

const ARMORY = Vector2(-14,4)
var unlocked = false
var rifle = false
var sun
var lamp = OmniLight3D.new()
# Save time in legacy units (240 ticks per day). Drive all daylight systems
# with that same phase, regardless of the speed of the simulation.
const GAME_MINUTES_PER_SECOND = 1.25
const MINUTES_PER_TICK = 6.0
const CLOCK_SPEED = GAME_MINUTES_PER_SECOND/MINUTES_PER_TICK
var clock = 160.0
var auto_save = true
var launch_mode=0
var slot_id=0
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
	camera.environment.background_color=Color("101c31").lerp(Color("b4cbd2"),daylight) if shoulder else Color("293f3e")
	camera.environment.fog_enabled=shoulder and quality>0
	camera.environment.fog_light_color=camera.environment.background_color
	camera.environment.fog_density=.014
	camera.environment.fog_sky_affect=0.
	sun.light_energy = lerpf(.055,1.34,daylight)
	sun.light_color = Color("adc9ff").lerp(Color("ffb274").lerp(Color("ffedcf"),dusk),daylight)
	# Quantize sun updates to avoid rebuilding shadow maps for tiny changes.
	var arc = floorf(clampf((clock-50.)/140.,0.,1.)*96.)/96.
	var pitch = lerpf(20.,57.,sin(arc*PI))
	sun.rotation_degrees = Vector3(-pitch,-87.+arc*152.,0) if daylight>.01 else Vector3(-43,-61,0)
	sun.shadow_opacity = lerpf(.32,.84,daylight)*[0.,.65,.9,1.][quality]
	camera.environment.ambient_light_energy = lerpf(.095,.65,daylight)
	camera.environment.ambient_light_color = Color("98b7e7").lerp(Color("afc5e1"),daylight)
	lamp.light_energy = (1.0-daylight)*.48
	update_weather(daylight)
	frontier.illuminate(self,daylight)

func setup_district():
	hero.add_child(lamp)
	lamp.position.y = 2.85
	lamp.omni_attenuation = .74
	lamp.omni_range = 4.2
	lamp.light_color = Color("ffe8bc")


func checkpoint():
	if not game_ready or journey.choosing or hero==null or result!="": return
	var foes = []
	var climbs={}
	for e in enemies:
		if e.has("cross"): climbs[foes.size()]=e.cross
		foes.append([e.p,e.hp])
	var state = [13,player,hp,kits,parts,clinic,recruited,medic.position,trail,
		clock,unlocked,rifle,boxes.keys(),caches.keys(),foes,wave,heal_timer,
		[rounds,reserve,car_pos,driving,truck.rotation.y,food,energy,meals,stationed,fleet.save()],guards.map(func(g):return [g.p,g.hp,g.down,g.stock,g.ammo,g.visited,g.life,g.home,g.joined,g.order,g.need,g.watch,g.goal,g.wait,g.event_time,g.in_car or g.life.has("trip"),g.encounter]),loot_save(),camp,relay_online,fort_save(),supply_time,[gear,worn,pockets,stash,xp,owned,selected,preferred,view_mode,journey.choice,skills.branches,skills.mastery,stock.counts,stock.cylinders,stock.timers,succession.retired,succession.memorial,city.visited,city.target,people[0],zoom,radio_id,radio_delay,{"coast64":{"enabled":coastlands.enabled,"found":coastlands.found},"district63":outskirts.save(),"orders53":patrol.stance,"climbs53":climbs,"yards53":daily.home_addons,"strains":enemies.map(func(e):return e.get("strain",0)),"groups":townsfolk.save(),"doors77":true,"portals":openings.changed.keys().filter(func(pt):return openings.entries[pt].get("wood",1)>0),"latches":doors.save(),"search_progress":scavenging.save(self),"rescues":rescue.records,"works":construction.save(),"defenses":defense.save(self),"wire85":defense.wire.save(self),"regional":city.regional,"legacy_cast":legacy_cast,"portraits":townsfolk.portraits,"distress":distress.save(self),"relief":relief.save(),"reserve84":construction.upkeep.reserve,"auto_ammo":supply.automatic,"packs":personal.packs,"locker":personal.locker,"avatars":recovery_team.save(self),"layouts":rooms.save(self),"batches":command.batches,"tenure":tenure.save(),"crossings":crossings.save(),"ops":ops.save(self),"social":bonds.data,"elapsed48":outbreak.elapsed,"groups66":outbreak.roaming.save(self),"wave48":outbreak.countdown,"variants":enemies.map(func(e):return e.get("variant",0)),"remains":aftermath.rows,"human_hp":true,"walls":frontier.damage,"paths":tracks.bits,"masts":frontier.surveyed,"surveyed":homestead.surveyed}],run_seed]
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
	for p in boxes.keys():
		if p not in state[12]:
			boxes.erase(p)
	var legacy = state[24].size()<13
	for p in caches.keys():
		var key = homes.old_keys.get(p,p) if legacy else p
		if state[24].size()<24 and caches[p].room in city.avenues.additions: continue
		if state[24].size()<16 and caches[p].room in city.levels: continue
		if legacy and caches[p].kind in ["PANTRY","ENDTABLE"]: continue
		if caches[p].room in crossings.rooms and (state[24].size()<24 or not state[24][23].has("crossings")): continue
		if caches[p].get("loose",false) and key not in state[13]: continue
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
	var kinds=state[24][23].get("strains",[]) if state.size()==26 and state[24].size()>23 else []
	var variants=state[24][23].get("variants",[]) if state.size()==26 and state[24].size()>23 else []
	for i in state[14].size():
		var foe=state[14][i]
		var before = enemies.size()
		spawn(foe[0],kinds[i] if i<kinds.size() else -1,variants[i] if i<variants.size() else 0)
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

		relay_online = state[21]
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
			if g.life.job in [0,2,8,9] or g.life.job>=0 and camp!=HOME and (g.life.job>=6 or g.life.get("focus")!=pad_at(camp,g.life.job)):
				g.life.job=-1
				g.life.time=0.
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
var fleet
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
		mixer.play(self,"reload",player,-7.,4.,clampf(.86/loading,.63,1.2))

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
		if not driving and g.in_car and not g.life.has("trip"):
			var exit_point = door_point(g.body,g.get("seat75",1))
			if exit_point==null: continue
			g.in_car = false
			g.p = exit_point
			g.body.visible = g.hp>0
			g.body.position = pos(g.p)
	hero.position = pos(player)

func stride(body,dt,speed):
	if body.has_node("Gun"):
		motion.walk(self,body,dt,speed)
	else:
		infected.pose(self,body,dt,0.,false)

var winded=false
var walking = Vector2.ZERO

func move_member(g,d):
	if d.length_squared()>.000001: openings.passage(self,g.p,g.p+d)
	var old = g.p
	g.p = move_actor(old,d,g.body)
	# A wall slide can look like progress while two people are actually
	# blocking each other. Measure progress along the intended path.
	if d.length_squared()>.00001 and (g.p-old).dot(d)<d.length_squared()*.22:
		var forward = d.normalized()
		for other in guards+townsfolk.people:
			if other.body==g.body or other.hp<=0 or other.in_car or other.active or other in townsfolk.hostile: continue
			var offset = other.p-old
			if offset.length_squared()>.81 or offset.dot(forward)<=.02 or absf(offset.cross(forward))>.61: continue
			if other.get("sidestep",0.)<=0.:
				other.request_way = forward
				other.request_from = g.body
			break
	g.steps = g.get("steps",0.)+old.distance_to(g.p)
	if g.steps>.95:
		g.steps = 0.
		senses.noise(self,g.p,3.7*instincts.steps(g.bio))
		mixer.step(self,g.p,-16.,.94)
	if not g.has("faction"): skills.on_foot(self,old.distance_to(g.p),false,g.order=="follow",g)

func pause_yield(g,dt):
	if g.get("sidestep",0.)<=0.: return false
	g.sidestep -= dt
	stride(g.body,0.,0.)
	combat_pose(g.body,false,0.)
	return true

func make_way(g,dt):
	var to = g.p-player
	var dir = walking.normalized()
	var hero_first = not driving and walking.length_squared()>.01 and to.length_squared()<=5.29 and to.dot(dir)>=-.06 and absf(dir.cross(to))<.88 and clear_line(g.p,player)
	var request = g.get("request_way",Vector2.ZERO)
	if request!=Vector2.ZERO: g.request_way = Vector2.ZERO
	if not hero_first:
		if request==Vector2.ZERO or g.active or g.get("sidestep",0.)>0.: return false
		if not is_instance_valid(g.request_from): return false
		to = g.p-Vector2(g.request_from.position.x,g.request_from.position.z)
		if to.length_squared()>1.15 or to.dot(request)<0.: return false
		dir = request
	var side = dir.orthogonal()
	if to.dot(side)<0: side = -side
	# Try a lateral escape on every step. Once out of the door a person
	# should turn aside, not keep backing down the centre of the hall.
	var vectors = [side,(dir+side).normalized(),dir,(dir-side).normalized(),-side]
	if absf(to.dot(side))<.07: vectors = [side,-side,(dir+side).normalized(),(dir-side).normalized(),dir]
	var span = minf(.43,dt*6.6) if hero_first else minf(.26,dt*3.85)
	for v in vectors:
		var safe = true
		var lateral = v.dot(side)
		var reach = maxf(span,.18)
		if lateral>.99: reach = maxf(span,.807-absf(to.dot(side)))
		if lateral<-.99: reach = .807+absf(to.dot(side))
		var steps = ceili(reach/.103)
		for i in range(1,steps+1):
			var pt = g.p+v*(reach*i/steps)
			if not floor_clear(pt) or occupied_by_actor(pt,g.body):
				safe = false
				break
		if not safe: continue
		if g.active or g.life.job>=0: end_shift(g)
		var old = g.p
		g.p = move_actor(old,v*span,g.body)
		if g.p==old: continue
		g.body.position = pos(g.p)
		g.body.rotation.y = atan2(-v.x,-v.y)
		g.repath = 0
		g.task = "หลบทาง"
		g.sidestep = .14 if hero_first else .07
		if g.get("order","")=="wait": g.watch = g.p
		stride(g.body,dt,.82)
		combat_pose(g.body,false,dt)
		return true
	# Let the front of a queue respond before the next approach.
	for other in guards+townsfolk.people:
		if other.body==g.body or other.hp<=0 or other.in_car or other.active or other in townsfolk.hostile: continue
		var offset=other.p-g.p
		if offset.length_squared()<.99 and offset.dot(dir)>.26 and absf(offset.cross(dir))<.61:
			other.request_way=dir
			other.request_from=g.body
			break
	return false

func travel(axis,dt):
	walking = axis
	fleet.cabin.steering=axis.x if driving else 0.
	senses.quiet = not driving and (Input.is_key_pressed(KEY_SHIFT) or (searching!=null and scavenging.mode==scavenging.QUIET) or frontier.stance==2)
	if loading>0:
		loading -= dt
		if loading<=0:
			var amount = mini(ammo(),stock.CAP[gun_index()]-mag())
			charge(amount)
			if selected=="Shotgun": stock.counts.Shells -= amount
			else: reserve[int(selected in ["Rifle","DMR"])] -= amount
	food = maxf(0,food-dt*.045)
	if driving:
		if axis.length()>.1 or frontier.pedal!=0 or not velocity.is_zero_approx():
			var car_before=player
			drive_step(axis,dt)
			skills.travel_extra(self,0,player.distance_to(car_before))
			senses.engine -= dt
			if senses.engine<=0:
				senses.noise(self,player,climate.engine(self))
				senses.engine = .42
		car_pos = player
		refresh_vehicle()
		truck.position = pos(player)
		for g in guards:
			if g.in_car and not g.life.has("trip"): g.p = player
	else:
		if axis.length()<=.1 and swing_time<=0:
			energy = minf(skills.max_energy(self),energy+dt*(15 if player.distance_to(camp)<3 else 7)*(1.4 if talent(5) else 1.0)*(1.+.1*skills.effect(2,2))*(1.25 if instincts.temperament(people[0])==4 else 1.))
		if energy<=10.: winded=true
		elif energy>=34.: winded=false
		var speed = (5.5 if not winded and food>0 else 3.35)*(1.22 if inherited(1) else 1.16 if talent(0) else 1.0)
		if frontier.stance==0: speed=3.65
		if senses.quiet: speed = 2.05
		speed *= (1.+.02*skills.effect(2,0))*instincts.pace(people[0])
		var strain=field.strain(self) if axis.length()>.1 else 0.
		if not senses.quiet and frontier.stance!=0: speed*=1.-.32*strain
		if swing_time>0: speed *= .40 if swing_key in ["Spade","Axe","Bat"] else .64
		var before = player
		player = move_actor(player,axis*dt*speed)
		var meters = before.distance_to(player)
		hero.set_meta("travel_delta",player-before)
		defense.stairs(self,axis)
		if meters>.001:
			mixer.foot(self,meters)
			senses.steps += meters
			if senses.steps>=.87:
				senses.steps = 0.
				senses.noise(self,player,(1.1 if senses.quiet else 2.7 if frontier.stance==0 else 5.8)*(1.-.12*people[0].get("stealth",0))*instincts.steps(people[0]))
			skills.on_foot(self,meters,senses.quiet,frontier.stance==1 and not senses.quiet and speed>=4.)
			if senses.quiet or frontier.stance==0 or winded or food<=0: energy=minf(skills.max_energy(self),energy+dt*4.5)
			else: energy = maxf(0,energy-(.55 if inherited(3) else 1.)*(1.-.1*skills.effect(2,1))*dt*(12. if food<25 else 8.5)*(1.0-.07*rank_of(xp[2]))*instincts.stamina(people[0])*(1.+strain*1.6))
		stride(hero,dt,axis.length()*(.48 if swing_time>0 else 1.) if meters>.001 else 0.)

func road_clear(point):
	return room_at(point)==null and truck_clear(point,-PI/2,false)

func eat():
	if meals>0 and food<100:
		meals -= 1
		food = minf(100,food+45)
		energy = minf(skills.max_energy(self),energy+20)

func assign_medic():
	if not recruited or driving or player.distance_to(camp)>2.5 or guards[3].p.distance_to(player)>4: return
	give_order(guards[3],"follow" if stationed else "base" if camp!=HOME else "wait")

func radar_rect():
	return Rect2(24,118,186,186)

func reload_rect():
	return Rect2(hud.size.x-270,194,246,72)

func duty_rect():
	return bag_button(2)

func toggle_map():
	frontier.release()
	map_open = not map_open
	frontier.details=false
	fingers.clear()
	shooting = false
	hud.queue_redraw()

func extra_input(e):
	var tap = (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT)) and e.pressed
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if distress.state==distress.OFFER and (key==KEY_J or (tap and distress.visible(self) and distress.card(self).has_point(e.position))):
		distress.accept(self)
		if map_open: toggle_map()
		hud.queue_redraw()
		return true
	if relief.alert(self) and (key==KEY_Y or (tap and relief.button(self).has_point(e.position))):
		relief.radio(self)
		if map_open: toggle_map()
		hud.queue_redraw()
		return true
	if map_open:
		if tap and frontier.more(self).has_point(e.position):
			frontier.details=not frontier.details
			hud.queue_redraw()
			return true
		if tap: tenure.focus=null
		if tap and not (frontier.details and (rescue.mark(self,e.position) or townsfolk.select_marker(self,e.position))): city.mark(self,e.position)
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
			if not patrol.away() and not camera.is_position_behind(pos(car_pos,2.13)): label_at(camera.unproject_position(pos(car_pos,2.13))-Vector2(36,0),fleet.NAMES[fleet.kind],19,mint)
			for c in fleet.parked:
				if c.node.visible and c.p.distance_squared_to(player)<620 and not camera.is_position_behind(pos(c.p,2.13)):
					label_at(camera.unproject_position(pos(c.p,2.13))-Vector2(36,0),fleet.NAMES[c.kind],19,mint)
	else:
		label_at(hud.size/2+Vector2(-68,85),"%d กม./ชม."%roundi(velocity.length()*3.6),22,mint)
		fleet.cabin.seating(self)
	hud.draw_rect(Rect2(24,309,186,64),ink)
	label_at(Vector2(34,334),"อาหาร     %d"%food,19,mint if food>25 else Color.SALMON)
	label_at(Vector2(34,359),("เหนื่อย  %d" if winded else "กำลัง  %d")%energy,19,Color.SALMON if winded or energy<=10 else mint)
	draw_island_map()
	if not map_open: draw_county()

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
	flush_scenery()

func flush_scenery():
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
	if shoulder:
		for node in cutaways: node.visible=true
		cutaways.clear()
		if current_room in roofs: roofs[current_room].visible=true
		if current_room in city.buildings: city.buildings[current_room].roof.visible=true
		last_focus=Vector2.INF
		return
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
		if entered in roofs: roofs[entered].visible = shoulder
		if entered in city.buildings: city.buildings[entered].roof.visible = shoulder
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
	roof.scale.y=1.36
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
	prop(origin+Vector3(0,1.7,-3),Vector3(6.34,3.4,.42),paint)
	prop(origin+Vector3(-3,1.7,0),Vector3(.42,3.4,6.14),paint)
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
		var supply_type="TOOLS"
		if district==1 or site==Vector2(16,6): supply_type="CLINIC"
		elif district==4 or district in [0,3] and district_sites[district].find(site)==(3 if district==0 else 1): supply_type="GROCERY"
		elif site==Vector2(-16,6): supply_type="SECURITY"
		var fixtures={
			"CLINIC":["MEDICINE","DRAWERS","MEDICINE","VANITY","MEDICINE"],
			"GROCERY":["FRIDGE","DRAWERS","PANTRY","PANTRY","FRIDGE"],
			"TOOLS":["TOOLBOX","DRAWERS","TOOLBOX","TOOLBOX","DRAWERS"],
			"SECURITY":["MEDICINE","DRAWERS","GUN LOCKER","AMMO","AMMO"]}[supply_type]
		furnish(site,Vector2(-2,-1 if style==0 else -2),fixtures[0])
		furnish(site,Vector2(0,-2),"POWER BANK" if site in CELL_ROOMS else fixtures[1])
		furnish(site,Vector2(2,-2),fixtures[2])
		furnish(site,Vector2(-2,2 if style else 1),fixtures[3])
		furnish(site,Vector2(2,1 if site==Vector2(16,6) or style==0 else 2),fixtures[4])
		city.desk(self,site+Vector2(1 if style==1 else -1,1 if style==0 else 0),style!=2)
		for j in 3:
			prop(pos(site+Vector2(-1.91,0),.26+j*.44),Vector3(.77,.063,.61),"77533b")
		grid.set_point_solid(Vector2i(site+Vector2(-2,0)))

var stock
var homes

func furnish(site,offset,kind):
	var p = site+offset
	grid.set_point_solid(Vector2i(p))
	var tall = kind in ["FRIDGE","GUN LOCKER","MEDICINE","ตู้เสื้อผ้า"]
	var h = 1.68 if tall else .49 if kind in ["NIGHTSTAND","ENDTABLE"] else .80 if kind=="VANITY" else .86
	var frame = "845337" if kind=="ตู้เสื้อผ้า" else "d2cdb6" if kind in ["FRIDGE","MEDICINE"] else "845337" if kind in ["DRAWERS","NIGHTSTAND","ENDTABLE","PANTRY"] else "69837b" if kind=="VANITY" else "394949"
	var base = pos(p,.06)
	var small = kind in ["NIGHTSTAND","ENDTABLE","DRAWERS"]
	var bottom = .17 if small else .035
	if small: rig.low[Vector2i(p)]=1.22
	prop(base+Vector3(0,(h+bottom)/2,0),Vector3(.89,h-bottom,.784),frame)
	prop(base+Vector3(0,h+.02,0),Vector3(.965,.065,.848),"a98258" if small else "d8d6bb" if kind=="FRIDGE" else "65675b")
	var unit = Node3D.new()
	add_child(unit)
	unit.position = base
	if site in city.landmarks or kind in ["FRIDGE","PANTRY","VANITY"]: unit.rotation.y = -signf(offset.x)*PI*.5
	elif residential(site) and offset.y>0: unit.rotation.y = PI
	homes.detailing(self,unit,kind,h,frame)
	var face = block(unit,Vector3(0,(h+bottom)*.5,.415),Vector3(.86,h-bottom-.053,.062),frame)
	var count = 3 if kind=="DRAWERS" else 0 if kind in ["FRIDGE","ตู้เสื้อผ้า"] else 1
	for i in count:
		var y = (i+.5)*h/count-h*.5
		block(face,Vector3(0,y,.05),Vector3(.39,.045,.079),"2a3233")
		block(face,Vector3(0,y-h/count*.44,.04),Vector3(.86,.022,.018),"393531")
	if kind=="ตู้เสื้อผ้า":
		block(face,Vector3(0,0,.039),Vector3(.023,1.55,.02),"372b24")
		for side in [-1,1]:
			block(face,Vector3(side*.19,.24,.042),Vector3(.32,.81,.018),"ae784d")
			block(face,Vector3(side*.058,-.14,.08),Vector3(.032,.18,.05),"dfbc74")
			block(unit,Vector3(side*.22,.85,0),Vector3(.32,1.41,.29),"536676" if side==1 else "a89a72")
	if kind=="MEDICINE":
		block(face,Vector3(0,.4,.06),Vector3(.36,.098,.031),"ae3b2e")
		block(face,Vector3(0,.4,.06),Vector3(.098,.36,.031),"ae3b2e")
	if kind=="POWER BANK":
		boxes[p] = site
		for i in range(4):
			block(face,Vector3(i*.14-.21,.24,.06),Vector3(.082,.084,.05),"ffce43")
	if not cache_rooms.has(site): cache_rooms[site] = []
	cache_rooms[site].append(p)
	caches[p] = {"kind":kind,"room":site,"face":face,"height":h,"seen":false,"items":contents(kind)}
	if kind=="AMMO": caches[p].items["Helmet"] = 1
	if district_ids.has(site) and offset==Vector2(0,-2) and kind=="DRAWERS":
		var bonus = ["Bat","Medkit","Parts","Food","Food","Crowbar"][district_ids[site]]
		caches[p].items[bonus] = caches[p].items.get(bonus,0)+[1,2,3,2,4,1][district_ids[site]]
	if kind=="TOOLBOX":
		caches[p].items["Axe" if site.x>0 else "Crowbar"] = 1
	if kind=="NIGHTSTAND":
		caches[p].items["Alarm" if site.x>0 else "Bandage"] = 1
	if kind=="AMMO" and offset.x>0 and site.x>0: caches[p].items["Pistol"] = 1
	stock.fill(self,site,p,kind)

func marker_visible(p):
	if not caches.has(p) or caches[p].seen or player.distance_to(p)>1.71: return false
	var site = caches[p].room
	return room_at(player)==site and homes.unobstructed(site,player,p) and (not city.levels.has(site) or clear_line(player,p.move_toward(player,.6)))

func nearest_loot():
	var here = room_at(player)
	var found = null
	var distance = 1.83
	if here==null: return null
	for p in cache_rooms.get(here,[]):
		if not caches.has(p) or (caches[p].seen and caches[p].items.is_empty()): continue
		if player.distance_to(p)>=distance and not (caches[p].get("loose",false) and player.distance_to(p)<=1.48): continue
		if here in city.levels and not clear_line(player,p.move_toward(player,.6)): continue
		if homes.unobstructed(here,player,p):
			if caches[p].get("loose",false) and player.distance_to(p)<=1.48: return p
			found = p
			distance = player.distance_to(p)
	return found

func open_drawer(p):
	scavenging.progress.erase(p)
	scavenging.pull(caches[p],1.)

func clear_line(a,b):
	var steps = ceili(a.distance_to(b)*8)
	for i in range(1,steps):
		if not clear_at(a.lerp(b,float(i)/steps)) or inside_car(a.lerp(b,float(i)/steps),.01): return false
	return true

func add_guard(point,title,existing=null):
	var body = existing if existing else actor(point,true,guards.size()+1)
	guards.append({"body":body,"p":point,"title":title,"hp":100,"down":0.0,"hit":0.0,"fire":.48,"beam":0.0,"aim":point,"home":point,"wait":0.0,"task":"SCOUT","stock":0,"ammo":12,"visited":[],"goal":null,"next":point,"repath":0.0})

	init_member(guards.back(),guards.size()-1)

func defend(dt):
	homestead.tick(self,dt)
	if not driving and guards.any(func(g):return g.in_car and not g.life.has("trip")): sync_car()
	for g in guards:
		if g.order=="retired": continue
		if g.life.has("trip"):
			patrol.tick(self,g,dt)
			continue
		if recovery_team.coma(g):
			recovery_team.critical(self,g,dt)
			continue
		if rescue.special(g) and g.hp<=0:
			if g.order!="post": rescue.tick(self)
			if g.order=="retired": continue
		if loft.escort(self,g,dt): continue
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
			g.hp = 24 if g.joined else skills.max_hp(self,g)
			if g.joined:
				recovery_team.wound(self,g,24)
				if camp!=HOME: g.order="base"
			g.body.visible = true
			var recovery = free_place(camp if g.order=="base" and camp!=HOME else g.watch if g.joined else g.home,g.body)
			if recovery==null:
				g.hp = 0
				g.body.visible = false
				continue
			g.p = recovery
			g.body.position = pos(g.p)
			g.goal = null
			if not g.joined and g.id%4==0: g.ammo = 12

		supply.prepare(self,g,dt)
		var mobilized = homestead.called(self,g)
		if g.has("ramp83") and not homestead.posts.has(g.id):
			g.erase("ramp83")
			g.body.position=pos(g.p)
		if mobilized and g.life.job>=0 and not g.get("tower",false): end_shift(g)
		if not mobilized and recovery_team.resting(g) and recovery_team.has_ward(self) and not homestead.alarm and not danger(g.p):
			if make_way(g,dt) or pause_yield(g,dt): continue
			if recovery_team.care(self,g,dt): continue
		if construction.watch(self,g,dt): continue
		if g.joined and not patrol.can_shoot(g) and not patrol.melee(g) and supply.automatic and supply.on_site(self,g):
			if supply.issue(self,g)>0: g.fire=maxf(g.fire,.85)
		if not g.body.has_node("Sidearm77"):
			var blade=Node3D.new()
			blade.name="Sidearm77"
			g.body.add_child(blade)
			var key=["Hammer","Machete","Knife"][g.id%3]
			armory.tube(self,blade,Vector3(0,0,-.16 if key=="Hammer" else -.035),.031,.54 if key=="Hammer" else .31,"824a2a")
			armory.blade(self,blade,key)
			loadout.mount(self,blade,key)
			blade.set_meta("belt",blade.transform)
		var tool=g.body.get_node("Sidearm77")
		tool.visible=not patrol.can_shoot(g) and not g.active
		tool.transform=tool.get_meta("belt")
		var foe = null
		var reach = 9.6 if g.bio.perk==4 else 6.8
		if mobilized and patrol.can_shoot(g): reach = 14.+.4*rank_of(g.life.shots)
		if mobilized and 2 in daily.addons(self): reach+=4.
		if patrol.following(g) and patrol.stance==0: reach=14.
		reach+=.75*skills.effect(0,0,g)
		var on_watch=mobilized and homestead.position_guard(self,g,dt)
		foe=instincts.target(self,g,mobilized,reach)
		if on_watch and foe==null: continue
		if not mobilized and patrol.move_first(self,g,dt,foe): continue
		if not mobilized and patrol.following(g) and patrol.stance==1 and foe!=null and foe.p.distance_to(player)>6. and foe.p.distance_to(g.p)>3.: foe=null
		if foe!=null: reach=g.p.distance_to(foe.p)
		if foe==null and not mobilized and (make_way(g,dt) or pause_yield(g,dt)): continue
		if foe==null and mobilized and homestead.respond(self,g,dt): continue
		if foe!=null and g.life.job>=0: end_shift(g)
		if foe!=null and not g.joined and g.id==1 and g.encounter and reach<4.8 and g.p.distance_to(player)>2.1 and clear_line(g.p,player):
			g.task = "วิ่งหนีซอมบี้"
			combat_pose(g.body,false,0)
			go_to(g,player,dt,4.8,1.95)
			continue
		if not g.active and not on_watch: stride(g.body,0,0)
		if not g.active or g.life.job==8:
			var draw_gun = patrol.can_shoot(g) and (foe!=null or g.beam>-.46 and g.fire>0 and g.aim!=g.home)
			combat_pose(g.body,draw_gun,dt)
			if not patrol.can_shoot(g) and g.body.has_node("Slung"): g.body.get_node("Slung").hide()
		if foe!=null and not patrol.can_shoot(g) and reach<1.13:
			g.task = "สู้ประชิด • "+["ค้อน","มีดพร้า","มีด"][g.id%3]
			g.body.rotation.y = atan2(g.p.x-foe.p.x,g.p.y-foe.p.y)
			if g.fire<=0:
				g.fire = .85*(1.-.05*rank_of(g.life.fight))
				skills.award(self,3,1,g,1 if mobilized else 3)
				g.punch = .22
				skills.follow_through(self,g,foe,g.p,false)
				distress.hit(foe)
				foe.hp -= instincts.punch(self,1,g,foe.has("faction"))
				foe.stagger = .25+.075*skills.effect(3,2,g)
				if foe.hp<=0:
					if foe.has("faction"): townsfolk.down(self,foe)
					else:
						collapse(foe.body,g.p.direction_to(foe.p))
						enemies.erase(foe)
			g.punch = maxf(0,g.get("punch",0.)-dt)
			var swing=sin(g.punch*PI/.22)
			var wrist=Vector3(.14,1.32,-.32-.38*swing)
			bend_arm(g.body,1,Vector3(.29,1.27,-.25),wrist)
			tool.visible=true
			tool.position=wrist
			tool.rotation=Vector3(1.1-1.36*swing,0,0)
			continue
		if foe!=null and not patrol.can_shoot(g):
			g.task = "สู้ประชิด • "+["ค้อน","มีดพร้า","มีด"][g.id%3]
			if not mobilized and not patrol.following(g) and reach>2.3 and instincts.seek_bullets(self,g,dt): continue
			if not mobilized and not patrol.following(g) and (g.hp<35 or (reach<3. and instincts.outnumbered(self,g))):
				if instincts.retreat(self,g,foe.p,dt): continue
			go_to(g,foe.p,dt,3.8,.91)
			continue
		if foe!=null and not on_watch and (reach<instincts.resolve(g.bio) or (g.hp<40 and reach<5.) or (reach<3.6 and instincts.outnumbered(self,g))):
			instincts.retreat(self,g,foe.p,dt)
			if not daily.shot(self,g.p,foe.p): continue
		if foe!=null and patrol.can_shoot(g):
			g.task = "DEFEND" if reach>2.15 and g.hp>=40 else "RETREAT"
			var aim = g.p.direction_to(foe.p)
			g.body.rotation.y = atan2(-aim.x,-aim.y)
			if g.fire<=0:
				g.fire = (.84 if g.bio.job!=2 else 1.25)*(1.0-.05*rank_of(g.life.shots))*(.72 if g.bio.perk==0 else 1.0)
				g.fire *= (1.-.04*skills.effect(0,1,g))*instincts.cadence(g.bio)
				g.beam = .115
				g.aim = foe.p
				g.ammo -= 1
				if randf()>skills.accuracy(self,g,reach):
					g.aim+=aim.orthogonal()*(1. if randf()<.5 else -1.)*randf_range(.76,1.71)
					blast(g.body,g.aim,false,true)
					continue
				skills.shot(self,reach,"Rifle",g)
				blast(g.body,foe.p,true,true)
				foe.stagger = .1+.06*skills.effect(0,2,g)
				skills.follow_through(self,g,foe,g.p,true)
				distress.hit(foe)
				foe.hp -= instincts.shot(self,1,reach,g,foe.has("faction"))
				if foe.hp<=0:
					if foe.has("faction"): townsfolk.down(self,foe)
					else:
						collapse(foe.body,aim)
						enemies.erase(foe)
		elif foe==null:
			if not construction.work(self,g,dt): orders(g,dt)

func harm_survivor(g,damage,strain=-1):
	if g.hp<=0 or g.hit>0: return
	g.hit=.75
	g.hp=maxi(0,int(g.hp)-damage)
	if g.joined: recovery_team.wound(self,g,damage,strain)
	if g.hp>0: return
	if g.has("faction"):
		townsfolk.down(self,g)
		return
	g.body.visible=false
	g.down=60. if g.joined else 18.
	if g.joined:
		recovery_team.critical(self,g,0.)
		notice=g.title+" โคม่า • ดูที่ชุมชน > สลับตัว / รักษา"
		notice_time=4.
	if rescue.special(g) and rescue.active()!=null and g==rescue.survivor(self):
		rescue.tick(self)
	else: aftermath.tick(self,1.)

func draw_people():
	outbreak.draw(self)
	for patient in guards:
		if not recovery_team.coma(patient) or player.distance_to(patient.p)>12.: continue
		var bed_pos=pos(patient.p,1.48)
		if camera.is_position_behind(bed_pos) or (shoulder and not clear_line(player,patient.p)): continue
		label_at(camera.unproject_position(bed_pos)-Vector2(60,0),patient.title+" • โคม่า",18,Color("ff9d88"))
	for g in guards+townsfolk.people:
		if not g.body.visible or room_at(g.p)!=current_room: continue
		if camera.is_position_behind(pos(g.p,2.37+g.body.position.y)): continue
		if shoulder and (g.p.distance_squared_to(player)>400. or not clear_line(player,g.p)): continue
		var point = camera.unproject_position(pos(g.p,2.37+g.body.position.y))
		var tint = Color("94ebc4") if g.joined else Color("ffcb86")
		if g.has("faction"): tint = Color("ff6861") if g in townsfolk.hostile else Color(city.avenues.COLORS[g.faction])
		hud.draw_string_outline(ui_font,point-Vector2(96,0),g.title,HORIZONTAL_ALIGNMENT_CENTER,192,18,4,Color("101918"))
		hud.draw_string(ui_font,point-Vector2(96,0),g.title,HORIZONTAL_ALIGNMENT_CENTER,192,18,tint)
		hud.draw_rect(Rect2(point+Vector2(-19,4),Vector2(.38*g.hp,3)),tint)
		var desc = thai(g.task)
		if g.get("tower",false) and g.active: desc += " • %d/12"%g.ammo
		var width = ui_font.get_string_size(desc,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		hud.draw_string_outline(ui_font,point+Vector2(-width/2,27),desc,HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,Color("101918"))
		label_at(point+Vector2(-width/2,27),desc,16,Color("ffe09b"))
		if g.active and g.life.job!=9: hud.draw_rect(Rect2(point+Vector2(-width/2,34),Vector2(width*min(1.0,g.life.time/shift_length(g)),2)),Color("87e9bf"))
	for p in cache_rooms.get(current_room,[]):
		if marker_visible(p) and not camera.is_position_behind(pos(p,caches[p].height+.29)):
			var pt = camera.unproject_position(pos(p,caches[p].height+.29))
			hud.draw_circle(pt,6,Color("ffcf5c") if boxes.has(p) else Color("b5f6ec"))
			hud.draw_arc(pt,10,0,TAU,16,Color.WHITE,1.4,true)
	if notice_time>0:
		var line = thai(notice)
		var span = minf(hud.size.x-320,ui_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+32)
		var banner = Rect2(Vector2((hud.size.x-span)*.5,279 if not construction.job.is_empty() and distress.state!=distress.WAIT else 200 if rescue.active()!=null or distress.state!=distress.WAIT else 166),Vector2(span,40))
		hud.draw_rect(banner,Color("111c20ed"))
		hud.draw_string(ui_font,banner.position+Vector2(0,27),line,HORIZONTAL_ALIGNMENT_CENTER,span,20,Color("ffe293"))


var scavenging
var searching = null
var opened = null
var elapsed = 0.0
var duration = 0.0

func contents(kind):
	match kind:
		"POWER BANK": return {"Power cell":1,"Parts":1}
		"FRIDGE": return {"Food":2}
		"MEDICINE": return {"Medkit":1}
		"AMMO": return {"Pistol rounds":12,"Rifle rounds":8}
		"GUN LOCKER": return {"Rifle":1,"Rifle rounds":12}
		"TOOLBOX": return {"Parts":2}
		"NIGHTSTAND","DRAWERS": return {}
	return {"Parts":1}

func loot_save():
	var saved = {}
	for p in caches:
		if caches[p].seen: saved[p] = caches[p].items
	return saved

func begin_search(p,mode=0):
	if caches[p].get("loose",false):
		if caches[p].seen or nearest_loot()!=p: return
		opened=p
		caches[p].seen=true
		caches[p].face.hide()
		take(-1)
		if not caches[p].items.is_empty():
			caches[p].seen=false
			caches[p].face.show()
			opened=null
		if auto_save: checkpoint()
		return
	scavenging.begin(self,p,mode)

func advance_search(dt):
	if searching==null: return
	if nearest_loot()!=searching:
		searching = null
		return
	if not scavenging.advance(self,dt): return
	reset_bag()
	outfit.remote_page=0
	outfit.message=""
	opened = searching
	searching = null
	if not caches[opened].seen:
		skills.award(self,1,1,null,skills.search_style(caches[opened].items))
		skills.scavenge(caches[opened].items)
		if not caches[opened].items.is_empty(): tenure.earn(10)
		open_drawer(opened)
		caches[opened].seen = true
		journal.discover(self,opened)
	fingers.clear()
	shooting = false
	hud.queue_redraw()

func take(index):
	if opened==null and personal.weapons_page:
		personal.withdraw(self,index)
		return
	if opened==null and not near_store(): return
	var items = container_items()
	if index>=items.size(): return
	var picked=[]
	outfit.message=""
	var keys = items.keys() if index<0 else [items.keys()[index]]
	for key in keys:
		if key in owned: continue
		var number = outfit.fits(self,key,items[key])
		if number<items[key]: outfit.message="น้ำหนักหรือช่องไม่พอ • ของที่เหลือยังอยู่ที่เดิม"
		if number<=0: continue
		picked.append(thai(key))
		match key:
			"Power cell": boxes.erase(opened)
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
					if key=="SMG": stock.cylinders[2]=15
					if key=="DMR": stock.cylinders[3]=5
					if selected=="Fists" or key=="Rifle": choose_weapon(key)
		items[key]-=number
		if items[key]<=0: items.erase(key)
		if key in stock.EXTRA: stock.page = stock.page_of(pockets,key)
	if not picked.is_empty(): mixer.play(self,"grab",player,-7.)
	notice = outfit.message if outfit.message!="" else "เก็บแล้ว  "+", ".join(picked) if picked else "ไม่มีของใหม่"
	notice_time = 1.7
	if items.is_empty() and opened!=null:
		opened = null
	hud.queue_redraw()

func draw_search():
	if searching!=null and not map_open: scavenging.meter(self)

var nav = AStarGrid2D.new()
var occupied = []
var blocked_paths = {}
var last_pose = Vector3.INF

func car_distance(p):
	if patrol.away(): return INF
	return vehicle_gap(p,car_pos,truck.rotation.y)

func inside_car(p,padding=RADIUS):
	return car_distance(p)<padding or fleet.obstacle(self,p,padding) or patrol.blocks(self,p,padding)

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
	if last_pose==pose and not patrol.away() and not occupied.is_empty() and parked_stamp==truck.get_instance_id(): return
	last_pose = pose
	blocked_paths.clear()
	if nav.region.size==Vector2i.ZERO:
		nav.region = grid.region
		nav.diagonal_mode = grid.diagonal_mode
		nav.update()
		for x in range(-370,371):
			for y in range(-370,371):
				var cell = Vector2i(x,y)
				if (grid.is_point_solid(cell) and openings.entries.get(Vector2(cell),{}).get("window",true)) or terrain.blocked.has(cell) or homes.blocked.has(cell): nav.set_point_solid(cell)
	for cell in occupied:
		if not grid.is_point_solid(cell) and not terrain.blocked.has(cell) and not homes.blocked.has(cell):
			nav.set_point_solid(cell,false)
	occupied.clear()
	var centers = [car_pos]
	if parked_stamp!=truck.get_instance_id() or parking_cells.is_empty():
		parked_stamp = truck.get_instance_id()
		for cell in parking_cells:
			if not grid.is_point_solid(cell) and not homes.blocked.has(cell) and not terrain.blocked.has(cell): nav.set_point_solid(cell,false)
		parking_cells.clear()
		centers.append_array(fleet.parked.map(func(c):return c.p))
	for idx in centers.size():
		if patrol.away(idx-1): continue
		var center = centers[idx]
		for x in range(-3,4):
			for y in range(-3,4):
				var q = center.round()+Vector2(x,y)
				var cell = Vector2i(q)
				if clear_at(q) and not terrain.blocked.has(cell) and not homes.blocked.has(cell) and (car_distance(q)<.35 if center==car_pos else vehicle_gap(q,center,fleet.parked[idx-1].yaw)<.35):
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

func survive(g,dt):
	var refuge = g.home if not g.joined else camp if camp!=HOME else g.watch

	if g.joined and g.order=="scout":
		g.life.scout_minutes=g.life.get("scout_minutes",0.)+dt*GAME_MINUTES_PER_SECOND
	if g.stock>=(5 if g.joined else 2) or (g.order=="scout" and g.life.get("scout_minutes",0.)>=360.) or (not g.joined and g.ammo<=3) or g.hp<=55:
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
			var peer=bonds.partner(self,g)
			if peer!=null and g.stock>0 and g.p.distance_to(peer.p)>7.:
				g.task="รอคู่หู"
				g.wait+=dt
				if g.wait<14.: return
				bonds.cancel(self,"คู่หูพลัดกัน • เรียกกลับแยกเส้นทาง")
			g.task = "REST"
			if not g.joined: g.hp = minf(skills.max_hp(self,g),g.hp+dt*.6)
			if not g.joined and g.id%4==0: g.ammo = 12
			if g.joined and g.stock>0:
				supply.store(self,"Food",1+g.stock*skills.supplies(2,g))
				supply.store(self,"Parts",maxi(0,g.stock-1)+g.stock*skills.supplies(1,g))
				supply.store(self,"Medkit",1+g.stock*skills.supplies(3,g))
				supply.store(self,"Rifle rounds",4*g.stock)
				if g.bio.job==9: skills.award(self,4,g.stock,g)
				bonds.delivered(self,g)
				notice = g.title+" ส่งเสบียงแล้ว"
				notice_time = 2.5
			g.stock = 0
			g.life.scout_minutes=0.
			if g.joined and camp!=HOME and g.hp<skills.max_hp(self,g)-1:
				g.order="base"
				g.goal=camp
				return
			if not g.joined and g.hp<skills.max_hp(self,g)-1: return
		else:
			g.task = "SEARCH"
			g.body.rotation.y = PI/2
			bend_arm(g.body,1,Vector3(.298,1.085,-.247),Vector3(.135,1.137,-.53+.127*sin(g.wait*7)))
		g.wait += dt
		if g.wait>=(48. if g.joined and g.goal!=refuge else 2.4)*(.78 if g.joined and bonds.role(g.bio)==1 else 1.)*(1.-.06*rank_of(g.life.sense))*(1.-.04*skills.effect(1,0,g)):
			if g.goal!=refuge:
				skills.award(self,1,1,g,2)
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
	senses.noise(self,Vector2(body.position.x,body.position.z),(25. if long_gun else 19.)*(.6 if body==hero and ops.plan.mods[gun_index()] else 1.))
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
	if body!=hero and mixer.play(self,"long_shot" if long_gun else "shot",Vector2(body.position.x,body.position.z),-11.,18.):
		return
	var audio = sounds[int(long_gun)]
	audio.volume_db = -6 if body==hero else -11-distance
	audio.pitch_scale = randf_range(.94,1.06)
	audio.play()

func collapse(body,direction):
	var at=Vector2(body.position.x,body.position.z)
	var special=body.get_meta("variant",0)
	aftermath.leave(self,at,body.rotation.y,null,body.get_meta("jacket","745044"))
	aftermath.rows.back()[7]=special>0
	if special==4: outbreak.cloud(self,at)
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(body,"rotation:x",-1.48,.28)
	tween.tween_property(body,"position:y",.18,.28)
	body.get_node("Contact").visible=false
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
	if not driving and selected not in CLOSE and (shoulder or shooting or axis.length()>.2):
		var reticle = hud.get_local_mouse_position() if shooting else hud.size/2+axis.normalized()*175
		if shoulder:
			var focus=pos(player+aim_world(axis)*6.,1.24)
			reticle=camera.unproject_position(focus) if not camera.is_position_behind(focus) else hud.size*.5
			reticle=reticle.clamp(hud.size*.24,hud.size*.76)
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
		if camera.is_position_behind(f.at) or camera.is_position_behind(f.end): continue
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

const NEW_BASES=[Vector2(-125,115),Vector2(116,-112)]
const TOWNS = [Vector2(-88,-70),Vector2(32,-116),Vector2(105,-38),Vector2(83,81),Vector2(-41,111),Vector2(-119,28)]
const NAMES = ["ซีดาร์","เฮเวน","ไอรอนฮิลล์","ปาล์มเบย์","เวสต์ฟิลด์","โคฟ","ป้อมศิลา","ชุมทางเหนือ","รพ.สนเหนือ","เรือนจำหินแดง","ห้างริมน้ำ","สนามบินตะวันตก"]
var shelters = {}
var coast = PackedVector2Array()
var routes = []
var streets=preload("res://streetplan.gd").new()
var highway = {}
var camp = HOME
var clinic_sign
var flag = Node3D.new()
var relay_online = true
var sector_timer = 0.0
var groves = []

func shore(angle):
	if coastlands.enabled: return coastlands.radius(angle)
	return 301+31*cos(4*angle)+13*sin(angle*3+.7)+8*sin(angle*7)+5*cos(angle*11)

func residential(site):
	if site in city.landmarks: return false
	if district_ids.has(site): return district_sites[district_ids[site]].find(site) in [0,2]
	return abs(site.x)==6 or shelters.has(site) or site.length()>25 and int(site.x+site.y)%2==0

func build_island():
	coastlands.setup(self)
	for i in 240:
		var angle = TAU*i/240
		coast.append(Vector2.from_angle(angle)*shore(angle))
	for x in range(-370,371):
		for z in range(-370,371):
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
	make_road([SITES[6]+Vector2(0,17),Vector2(-105,141),Vector2(-80,134),TOWNS[4]],false)
	make_road([SITES[7]+Vector2(0,12),Vector2(103,-89),TOWNS[2]],false)
	for i in SITES.size():
		shelters[SITES[i]]=NAMES[i]
		build_fort(i)
		partitions(i)
		homestead.house(self,i)
		tenure.paint_parking(self,SITES[i])
		facilities.build(self,i)
	city.plan_city(self)
	outskirts.extend(self)
	coastlands.build(self)
	frontier.build(self)
	loft.build(self)
	for x in [-16,-6,6,16]:
		for z in [-6,6]: streets.reserve(Vector2(x,z),3,3)
	streets.flush(self)
	for i in 10600:
		var extent = 184 if i<4400 else 356
		var p = Vector2(randi_range(-extent,extent),randi_range(-extent,extent))
		if i>=4400 and p.length()<171: continue
		if i<4400 and p.length()>shore(p.angle())-101.: continue
		if city.protected_area(p): continue
		if city.room(p)!=null or city.buildings.keys().any(func(at):return at.distance_squared_to(p)<118.): continue
		if maxf(abs(p.x),abs(p.y))<25 or p.length()>shore(p.angle())-6: continue
		if highway.has(Vector2i(p)) or not clear_at(p): continue
		var skip = false
		for t in TOWNS:
			if maxf(abs(t.x-p.x),abs(t.y-p.y))<18: skip = true
		for t in SITES:
			if p.distance_to(t)<(24 if t==SITES[3] or t in facilities.SITES else 16): skip = true
		if skip: continue
		var v = randf_range(.7,1.52)
		if i%3==0:
			if i%9!=0: continue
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
	streets.pending.append(line)

func paint_road(line):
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
			mesh.add_vertex(pos(start+axis*uv.y+n*(uv.x*2-1),.018+(routes.size()%12)*.00045))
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
	if not forts.has(site) or not forts[site].fixed or site==camp or not homestead.at_table(self,site): return
	homestead.prepare(self,site)
	tenure.tick(self,0.,false)
	tenure.open(self,site,false)

func establish(site):
	facilities.move_services(self,site)
	camp = site
	daily.refresh(self)
	daily.decorate(self)
	radio_message = ""
	radio_id = -1
	position_camp()
	homestead.cooldown=0.
	homestead.alarm=false
	homestead.intruders.clear()
	homestead.threats.clear()

func position_camp():
	flag.visible = camp!=HOME
	flag.position = pos(camp+Vector2(0,0.2))
	if clinic_sign: clinic_sign.visible = camp==HOME

func draw_camp_hint():
	for site in forts:
		var f = forts[site]
		var target = site if f.fixed else gate(site)
		if player.distance_to(target)>13: continue
		if camera.is_position_behind(pos(target,3.6)): continue
		var anchor = camera.unproject_position(pos(target,3.6))
		label_at(anchor-Vector2(96,0),f.title+"  /  "+f.size,18,Color("ffe3a2"))
		var n = tenure.blockers(self,site)
		var hint = "โต๊ะจัดการฐาน • คลัง [Tab]"
		if site==camp:
			var zone=rooms.inside(self,player)
			if zone>=0:
				var kind=f.layout[zone]
				hint=rooms.LOCATION[zone]+" • "+(FAC[kind]+" ระดับ "+str(level(kind)) if level(kind)>0 else "เลือกงานที่โต๊ะแผนที่")
		if site!=camp:
			tenure.markers(self,site)
			var left=tenure.left(self,site)
			hint="รังเชื้อที่ทางเข้า" if site in tenure.nests else "จุดที่ยังไม่ตรวจ %d • ซอมบี้ %d"%[left,n] if left+n>0 else "ตรวจสิทธิ์ที่โต๊ะแผนที่"
		label_at(anchor+Vector2(-96,23),hint,17,Color.WHITE if not n else Color("ffb397"))

func spawn_local():
	if city.upstairs(player) or daily.buffer(self,player): return
	for i in 14:
		var point = (player+Vector2.from_angle(randf()*TAU)*randf_range(14,20)).round()
		if not SITES.any(func(p):return point.distance_to(p)<15) and not guards.any(func(g):return g.p.distance_to(point)<3.2) and clear_at(point) and not inside_car(point) and room_at(point)==null and point.distance_to(camp)>8 and not ops.protected_post(point):
			spawn(point)
			break

func region_tick(dt):
	if city.upstairs(player): return
	sector_timer -= dt
	if sector_timer>0: return
	sector_timer = 1.4
	for enemy in enemies.duplicate():
		if not enemy.get("roaming",false) and enemy.p.distance_to(player)>49 and not SITES.any(func(site):return homestead.inside(self,site,enemy.p)) and enemy not in defense.horde and enemy not in distress.attackers:
			enemy.body.queue_free()
			enemies.erase(enemy)
	var metro=city.within(player,0)
	var dense=metro or city.within(player,1) or city.within(player,3) or city.within(player,2)
	var limit=40 if metro else 28 if dense else 19 if crossings.ISLES.any(func(c):return player.distance_to(c)<40.) else 6
	var count=enemies.filter(func(e):return e.p.distance_squared_to(player)<2500.).size()
	if player.distance_to(HOME)>30:
		for j in mini(4 if dense else 1,maxi(0,limit-count)): spawn_local()

func draw_island_map():
	var mid = hud.size/2
	var rect = Rect2(mid-Vector2(334,334),Vector2(668,668)) if map_open else radar_rect()
	var scale_px = frontier.SCALE if map_open else 3.65
	var origin = mid if map_open else rect.get_center()-city.surface(player)*scale_px
	var cream = Color("f6dc9e")
	var green = Color("89f2be")
	var dark = Color("10232b")
	if map_open:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("081822f8"))
		label_at(mid+Vector2(-603,-223),"เกาะคลื่นเหนือ",27,cream)
		label_at(mid+Vector2(-603,-187),"แผนที่เกาะ",17,Color("98b7ae"))
		label_at(mid+Vector2(-603,-24),"สมาชิก %d   •   อิทธิพล %d"%[tenure.population(self),tenure.influence],17,green)
		label_at(mid+Vector2(-603,76),"ฐาน • "+shelters.get(camp,"ยังไม่มี"),20,Color.WHITE)
		label_at(mid+Vector2(-603,240),"แตะเพื่อปิด   /   M",18,Color("bad1cc"))
		if not frontier.details: label_at(mid+Vector2(-603,139),"ปีนเสาเปิดพื้นที่   %d / 4"%frontier.surveyed.size(),18,cream)
		if not frontier.details: label_at(mid+Vector2(-603,171),"สถานีเปิดเขตกลาง" if relay_online else "สถานีต้องใช้แบตเตอรี่ 3 ก้อน",16,green)
		var legend = {"คุณ":"ffffff","รถ":"fd8258","ที่มั่น":"ffcf70","แบตเตอรี่":"ffae3d","เสาสัญญาณ":"80dbff","ทีมสำรวจ":"5de9f5"}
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
		hud.draw_colored_polygon(polygon,Color("30403c"))
		hud.draw_polyline(polygon,Color("bcaa7b"),3,true)
		crossings.map(self,origin,scale_px)
		for i in 4:
			var q=origin+frontier.MASTS[i]*scale_px
			hud.draw_circle(q,6,green if i in frontier.surveyed else Color("80dbff"))
			hud.draw_arc(q,10,0,TAU,20,Color("80dbff"),1.5,true)
	else:
		hud.draw_rect(rect,Color("1d3835f5"))
	for line in routes:
		if map_open:
			var mapped = PackedVector2Array()
			for p in line:
				if frontier.known(self,p): mapped.append(origin+p*scale_px)
				elif not mapped.is_empty():
					if mapped.size()>1: hud.draw_polyline(mapped,Color("b3ac88"),1.6,true)
					mapped.clear()
			if mapped.size()>1: hud.draw_polyline(mapped,Color("b3ac88"),1.6,true)
		else:
			for i in range(1,line.size()):
				var p = origin+line[i]*scale_px
				if rect.grow(-5).has_point(p): hud.draw_line(origin+line[i-1]*scale_px,p,Color("b1a47f"),5)
	for r in [-20,-11,0,11,20]:
		if map_open and not frontier.known(self,HOME): continue
		for axis in [Vector2.DOWN,Vector2.RIGHT]:
			var q = origin+axis*r*scale_px
			var a = q-axis.orthogonal()*21*scale_px
			var b = q+axis.orthogonal()*21*scale_px
			if rect.intersects(Rect2(a,b-a).abs().grow(1)):
				hud.draw_line(a.clamp(rect.position,rect.end),b.clamp(rect.position,rect.end),Color("97a191"),2 if map_open else 4)
	for p in roofs:
		if map_open: continue
		var q = origin+p*scale_px
		if not rect.grow(-10).has_point(q): continue
		hud.draw_rect(Rect2(q-Vector2.ONE*2.7*scale_px,Vector2.ONE*5.4*scale_px),Color("6c7665"))
	city.draw(self,rect,origin,scale_px)
	outbreak.roaming.draw(self,rect,origin,scale_px)
	for house in outskirts.alerted:
		var mark=origin+house*scale_px
		if rect.grow(-7).has_point(mark):
			hud.draw_circle(mark,6,Color("6a1821"))
			hud.draw_circle(mark,3,Color("ff866e"))
	if map_open:
		tracks.draw(self,origin,scale_px)
		for post in ops.posts: hud.draw_circle(origin+post*scale_px,4,Color("91e6ff"))
		for site in ops.outposts.sites:
			var center=origin+site*scale_px
			if rect.grow(-6).has_point(center):
				hud.draw_circle(center,16.*scale_px,Color("44eaba44"))
				hud.draw_circle(center,5,Color("44eaba"))
	for p in shelters:
		if p!=camp and p not in outskirts.discovered: continue
		var q = origin+p*scale_px
		if rect.grow(-10).has_point(q):
			var color = green if p==camp else Color("ff9070") if p in tenure.nests else cream
			if p==tenure.focus: hud.draw_arc(q,23.,0.,TAU,28,Color.WHITE,2.,true)
			var contour = PackedVector2Array()
			for v in forts[p].outline: contour.append(q+v*scale_px)
			if p in tenure.nests:
				var radius=19. if map_open else 38.
				if rect.grow(-radius).has_point(q):
					hud.draw_circle(q,radius,Color("cc473638"))
					hud.draw_arc(q,radius,0.,TAU,30,Color("ed856780"),1.3,true)
			if not map_open and p!=camp and p.distance_to(player)<18. and not city.upstairs(player):
				var list=tenure.sectors(self,p)
				for i in list.size():
					if (tenure.checked.get(p,0)&(1<<i))==0: pin(rect,origin,list[i],scale_px,"ffc96d",3)
				if p in tenure.nests: pin(rect,origin,tenure.nests[p].at,scale_px,"ff6746",5)
			if map_open or rect.grow(-42).has_point(q):
				hud.draw_polyline(contour,color,2.2,true)
			else: hud.draw_circle(q,5,color)
			if map_open and (p==camp or p==tenure.focus):
				var above = SITES.find(p) in [0,1,4]
				label_at(q+Vector2(-36,-21 if above else 33),shelters[p]+" / "+forts[p].size,15,color)
	if not map_open:
		for e in enemies:
			if e.p.distance_to(player)<10.: pin(rect,origin,e.p,scale_px,"ff5c55",3)
	defense.mark(self,rect,origin,scale_px)
	patrol.mark(self,rect,origin,scale_px)
	relief.pins(self,rect,origin,scale_px)
	distress.mark(self,rect,origin,scale_px)
	for g in guards:
		if g.hp<=0 or g.in_car or map_open and g.id!=radio_id: continue
		if g.joined or g.id==radio_id or g.p.distance_to(player)<16:
			pin(rect,origin,g.p,scale_px,"68f4ef" if g.joined else "b399ff",5 if g.joined else 4)
			if map_open and g.id==radio_id:
				var point = origin+city.surface(g.p)*scale_px
				hud.draw_arc(point,13,0,TAU,32,Color("dbb1ff"),3,true)
				label_at(point+Vector2(16,-6),g.title,18,Color.WHITE)
	for p in boxes: pin(rect,origin,p,scale_px,"ffae3d",4)
	pin(rect,origin,HOME,scale_px,"6aedac",4)
	pin(rect,origin,camp,scale_px,"6aedac",6)
	if not map_open:
		for c in fleet.parked:
			if c.node.visible: pin(rect,origin,c.p,scale_px,"fd8258",4)
	if not patrol.away(): pin(rect,origin,car_pos,scale_px,"fd8258",4)
	pin(rect,origin,player,scale_px,"ffffff",5)
	hud.draw_rect(rect,Color("95bfae"),false,1.5)
	if map_open:
		chip(tenure.map_button(self),"ฐานที่เดินพบแล้ว [B]")
		chip(journal.tab(self),"บันทึก %d / 4   [N]"%journal.total(self))
		chip(frontier.more(self),"ซ่อนรายชื่อ" if frontier.details else "สถานที่และภารกิจ")
		if frontier.details:
			townsfolk.map_panel(self,mid)
			rescue.draw(self,mid)

func pin(rect,origin,p,s,c,r):
	var q = origin+city.surface(p)*s
	if rect.grow(-r).has_point(q):
		hud.draw_circle(q,r+1.5,Color("152528"))
		hud.draw_circle(q,r,Color(c))

func item_art(center,key,scale_factor=.86):
	hud.draw_set_transform(center,0,Vector2.ONE*scale_factor)
	var cream = Color("f5e6bf")
	var gold = Color("ffbe58")
	var dark = Color("152325")
	var edge = Color("c5d2c8")
	hud.draw_rect(Rect2(-34,-33,68,66),Color("172a2d"))
	hud.draw_rect(Rect2(-34,-33,68,66),Color("627670"),false,1)
	hud.draw_circle(Vector2(3,5),25,Color("0a161886"))
	match key:
		_ when key in outfit.DATA: outfit.icon(hud,key,edge,gold)
		_ when key in stock.EXTRA: stock.icon(hud,key,edge,gold)
		"Power cell":
			for x in [-12,5]: hud.draw_rect(Rect2(x,-24,8,6),edge)
			hud.draw_rect(Rect2(-20,-19,40,39),Color("566b69"))
			hud.draw_rect(Rect2(-20,-19,40,8),gold)
			hud.draw_rect(Rect2(-17,-9,34,25),dark)
			hud.draw_colored_polygon(PackedVector2Array([Vector2(2,-8),Vector2(-9,5),Vector2(-1,5),Vector2(-4,15),Vector2(9,1),Vector2(1,1)]),gold)
			for i in 3: hud.draw_rect(Rect2(-14+i*5,-16,3,3),dark)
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
const TYPES = ["ค่ายป่าไม้","โรงพยาบาลสนาม","โรงถลุงเหล็ก","คลังทหาร","ไร่นา","อู่ต่อเรือ","ค่ายทหาร","ศูนย์ขนส่ง","โรงพยาบาล","เรือนจำ","ห้างสรรพสินค้า","สนามบิน"]
const FAC = ["ห้องพยาบาล","แปลงผัก","ห้องนอน","โรงกระสุน","ลานรีไซเคิล","ศูนย์วิทยุ"]
const EFFECT = ["รักษาและผลิตชุดยา","อาหาร","เตียงนอน","ปืนพก • ไรเฟิล • ลูกซอง","อะไหล่และซ่อมรถ","ค้นหาผู้รอดชีวิต"]
const BONUS = [5,0,2,3,1,4]
const PAINT = ["477870","7a8544","af632e","536272","93795b","88624c"]
var tenure
var personal
var recovery_team
var rooms
var homestead
var forts = {}
var command
var managing = false
var supply_time = 0.0

func gate(site):
	return site+Vector2(0,forts[site].r)

func build_fort(i):
	var site = SITES[i]
	var index=i
	i=rooms.style(i)
	var tier = [0,1,2,2,0,1][i]
	var r = 6+tier*2
	var f = {"r":r,"cost":tier+2,"slots":[3,4,6][tier],"size":["เล็ก","กลาง","ใหญ่"][tier],"title":TYPES[index],"fixed":false,"levels":{},"bonus":BONUS[i],"models":{}}
	if i==3:
		f.size="ใหญ่มาก"
		f.cost=6
		f.r=13
		r=13
		f.slots=6
	if i==5:
		f.size="ใหญ่"
		f.slots=6
		f.cost=4
	forts[site] = f
	var paint = ["694a32","828775","695a4c","4a594b","836345","475d65"][i]
	# Each perimeter starts at the right gatepost and ends at the left.
	var outline = PackedVector2Array()
	for pair in SHAPES[i]:
		var corner=Vector2(pair[0],pair[1])
		if i==3:
			corner=(corner*1.3).round()
		outline.append(corner)
	f.outline = outline
	f.rear=site+Vector2(-3,[-10,-11,-12,-16,-11,-10][i])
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
					daily.boundary[Vector2i(site+cell)]=site
		for n in count:
			var point = site+start+axis*n/count
			var panel = point+axis*.5/count
			if absi(roundi(panel.y-f.rear.y))<=1 and absf(panel.x-f.rear.x)<.83: continue
			if j==outline.size()-2 and n in [count-4,count-3,count-2] and axis.y==0 and count>=5:
				if n==count-4: frontier.wall(self,site,site+Vector2(-3,r),turn,2.,paint)
				continue
			if j==0 and n in [1,2,3] and axis.y==0:
				if n==1: frontier.wall(self,site,site+Vector2(3,r),turn,2.,paint)
				continue
			var h = [1.84,1.72,2.35,2.15,1.46,1.92][i]+sin(n*21+j)*.06
			prop(pos(point,h*.54),Vector3(.15,h*1.12,.24),"403e36",turn)
			if i in [0,4]:
				for y in [.34,.83]:
					prop(pos(panel,h*y),Vector3(length+.02,.16,.18),paint,turn)
				for k in 4:
					var q = point+axis*(k+.5)/(count*4)
					prop(pos(q,h*.48),Vector3(length*.258,h*.96,.12),paint,turn)
			else:
				prop(pos(panel,h*.5),Vector3(length,h,.24),paint,turn)
				prop(pos(panel,.25),Vector3(length,.5,.48),"545148",turn)
				for y in [.87,1.04,1.11]:
					prop(pos(panel,h*y),Vector3(length,.043,.07),"383832",turn)
				if i in [2,5]:
					for k in range(1,5):
						prop(pos(point+axis*k/(5*count),h*.52),Vector3(.043,h,.31),"524c41",turn)
	grid.set_point_solid(Vector2i(f.rear))
	for x in [-.86,.86]: prop(pos(f.rear+Vector2(x,0),1.22),Vector3(.27,2.44,.46),"4e453a")
	prop(pos(f.rear,2.33),Vector3(2.,.24,.46),"65533d")
	for side in [-1,1]:
		if i!=2 or side>0:
			for x in [1.68,4.73]:
				prop(pos(gate(site)+Vector2(side*x,0),1.),Vector3(.59,2.,.28),paint)
		var deck=gate(site)+Vector2(3*side,-1.32)
		for j in 4:
			prop(pos(deck+Vector2(0,.30*(j-4)),.18*(j+1)),Vector3(2.24,.20,.32),"87613d")
		for j in 5:
			prop(pos(deck+Vector2(0,.18*j),1.26),Vector3(2.24,.20,.19),"815739")
		for x in [-.97,.97]:
			prop(pos(deck+Vector2(x,.44),1.),Vector3(.14,2.,.15),"494644")
			prop(pos(deck+Vector2(x,-.47),1.51),Vector3(.09,.09,1.88),"aa845b",Vector3(-.51,0,0))
	grid.set_point_solid(Vector2i(gate(site)))
	daily.boundary[Vector2i(gate(site))]=site
	places.entrance(self,gate(site),i)
	for x in [-1,1]:
		var p = gate(site)+Vector2(x*1.21,0)
		prop(pos(p,1.44),Vector3(.42,2.88,.57),"383a35")
		for j in 4: prop(pos(p,.55+j*.39),Vector3(.44,.16,.6),"d29c41")
		if i in [1,3]:
			for j in [0]:
				for k in 3:
					prop(pos(p+Vector2(x*(.73+j*.73),.52+.09*k),.17+k*.255),Vector3(.93,.41,.59),"928162",Vector3(0,j*.07,0),true)
		if i!=3: continue
		var tower = site+Vector2(x*6,-10)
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
	signboard.text = NAMES[index]+"  //  "+f.title
	signboard.position = pos(gate(site)+Vector2(0,.23),2.91)
	signboard.pixel_size = .005
	signboard.font_size = 43
	signboard.outline_size = 8
	signboard.modulate = Color("ffe5ab")
	signboard.visibility_range_end = 50
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ids = Geometry2D.triangulate_polygon(outline)
	for j in range(0,ids.size(),3):
		for k in [0,1,2]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(pos(site+outline[ids[j+k]],.055))
	var floor_node = MeshInstance3D.new()
	floor_node.mesh = surface.commit()
	add_child(floor_node)
	floor_node.material_override = patina("797162" if i!=1 else "988f7c",false,true)
	if index==6:
		var mast=site+Vector2(8,-7)
		prop(pos(mast,3.5),Vector3(.12,7.,.12),"6e7567")
		prop(pos(mast+Vector2(1,0),6.25),Vector3(2.,1.23,.06),"445839")
		prop(pos(mast+Vector2(1,0),6.25),Vector3(.23,.78,.08),"ebe5c0")
		prop(pos(mast+Vector2(1,0),6.25),Vector3(.8,.23,.08),"ebe5c0")
		for s in [-1,1]:
			for j in 5:
				for h in 2:
					prop(pos(site+Vector2(s*(6.+.68*j),10),.23+.38*h),Vector3(.71,.39,.58),"827655",Vector3.ZERO,true)
	elif index==7:
		for j in 2:
			var cargo=site+Vector2(-8+j*2.,-6)
			for y in range(-2,3): grid.set_point_solid(Vector2i(cargo+Vector2(0,y)))
			prop(pos(cargo,1.12),Vector3(1.93,2.24,4.92),["9c553c","426572"][j])
			for x in 6: prop(pos(cargo+Vector2(-.8+.32*x,2.47),1.12),Vector3(.063,2.17,.07),"3c4a4b")
	var landmark_at = site+[Vector2(1,-9),Vector2(0,-10),Vector2(-7,-10),Vector2(6,-10),Vector2(-8,-4),Vector2(-10,-4)][i]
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
	[[1,6],[6,6],[9,4],[10,-5],[7,-10],[-6,-10],[-10,-7],[-10,2],[-7,6],[-1,6]],
	[[1,8],[7,8],[7,6],[11,6],[11,-8],[7,-8],[7,-11],[-6,-11],[-6,-9],[-11,-9],[-11,6],[-7,6],[-7,8],[-1,8]],
	[[1,10],[7,10],[12,6],[12,-5],[10,-5],[10,-10],[4,-12],[-11,-12],[-11,4],[-9,4],[-9,9],[-3,10],[-1,10]],
	[[1,10],[7,10],[12,6],[12,3],[10,1],[12,-2],[12,-8],[7,-12],[-7,-12],[-12,-8],[-12,-2],[-10,1],[-12,3],[-12,6],[-7,10],[-1,10]],
	[[1,6],[9,6],[10,2],[9,-9],[-5,-11],[-10,-7],[-10,3],[-7,6],[-1,6]],
	[[1,8],[7,8],[12,4],[12,-5],[8,-10],[-8,-10],[-12,-6],[-12,5],[-7,8],[-1,8]]
]

func pad_at(site,k):
	return rooms.anchor(self,site,k)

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
		if player.distance_to(gate(site)+Vector2.DOWN)>=1.85 or parts<f.cost or not homestead.approach_clear(self,site): return
		construction.start(self,7,site,gate(site),f.cost,120)
		return
	f.fixed = true
	openings.add(self,gate(site),false)
	openings.add(self,f.rear,false)
	for j in [-1,0,1]:
		var rear_cell=Vector2i(f.rear)+Vector2i(0,j)
		grid.set_point_solid(rear_cell,j==0)
		if nav.region.has_point(rear_cell): nav.set_point_solid(rear_cell,false)
		daily.boundary[rear_cell]=site
	f.debris.visible = false
	var cell = Vector2i(gate(site))
	grid.set_point_solid(cell,true)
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
	return (n+(1 if forts[camp].bonus==k else 0))*[1,1,8,5,1,1][k] if n>0 else 0

var radio_id = -1
var radio_delay = 0.
var radio_message = ""

func scan_radius():
	return [0.,260.,480.,800.][level(5)]

func invite_contact():
	var visitor=radio_contact()
	if visitor==null or camp==HOME or level(5)==0: return "ค้นหาสัญญาณก่อน"
	if visitor.get("invited",false): return "ส่งพิกัดแล้ว"
	visitor.invited=true
	visitor.repath=0.
	var risk=.28-.04*level(5)-.18*skills.expertise(self,5)
	if randf()<risk and townsfolk.intercept(self):
		return "มีโจรดักฟังสัญญาณ • ระวังทางเข้าฐาน"
	return visitor.title+" กำลังเดินทางมาที่ประตูฐาน"

func scan_radio(operator=null):
	if camp==HOME or level(5)==0 or radio_delay>0: return
	var list = guards.filter(func(g):return not g.joined and not rescue.special(g) and g.order!="retired" and g.hp>0 and city.surface(g.p).distance_to(camp)<=scan_radius())
	list.sort_custom(func(a,b):return city.surface(a.p).distance_squared_to(camp)>city.surface(b.p).distance_squared_to(camp))
	if list.is_empty():
		radio_message = "ไม่มีคนตอบในระยะ %d ม."%int(scan_radius())
		hud.queue_redraw()
		return
	var ids = list.map(func(g):return g.id)
	radio_id = ids[(ids.find(radio_id)+1)%ids.size()]
	if operator!=null: skills.work(self,5,1,operator)
	elif people[0].job in [4,7]: skills.work(self,5,1)
	var g = guards[radio_id]
	radio_message = "รับสัญญาณ • "+g.title+"  %d ม."%roundi(city.surface(g.p).distance_to(camp))
	notice = radio_message+" • ดูแผนที่ [M]"
	notice_time = 5.
	radio_delay = [0.,40.,25.,12.][level(5)]/(1.+skills.expertise(self,5))
	if operator==null:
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
	command.tick(self,dt)
	supply_time += dt*CLOCK_SPEED*(1.+.04*rank_of(xp[4]))*(1.35 if inherited(5) else 1.)
	if supply_time<90: return
	supply_time -= 90
	if inherited(6): supply.store(self,"Parts",1)
	if 0 in crossings.claimed: supply.store(self,"Medkit",1)
	if 1 in crossings.claimed: supply.store(self,"Parts",3)
	ops.production(self)
	if ops.network>0: supply.store(self,"Parts",ceili(sqrt(float(ops.network))))
	daily.harvest(self)
	if 0 in daily.addons(self): supply.store(self,"Food",2)
	if 1 in daily.addons(self): supply.store(self,"Cure",1)
	supply.store(self,"Food",output(1))
	supply.store(self,"Parts",output(4))
	supply.store(self,"Medkit",output(0))
	if forts[camp].levels.size()>0:
		notice = "ผลผลิตเข้าคลังฐานแล้ว"
		notice_time = 2.0

func build_cost(k):
	return level(k)+2-int(forts[camp].bonus==k)

func improve(k):
	if k<0 or k>=FAC.size() or not near_store(): return
	var f = forts[camp]
	if level(k)>=3 or (level(k)==0 and daily.full(self,k)): return
	if construction.budget(self,camp)<build_cost(k):
		construction.report(self,"อะไหล่ไม่พอ")
		return
	var rank = level(k)+1
	var site = pad_at(camp,k)
	if rank==1 and rooms.blocked(self,camp,k):
		notice = "ย้ายตัวละครหรือรถออกจากพื้นที่ก่อสร้างก่อน"
		notice_time = 3
		return
	construction.start(self,k,camp,site,build_cost(k),60*(2+rank))

func finish_build(k):
	var f = forts[camp]
	var rank = level(k)+1
	f.levels[k] = rank
	model(camp,k)
	if rank>1:
		# Checkpoint after the next queued job has been activated.
		hud.queue_redraw()
		return
	for g in guards:
		if g.order=="retired" or g.hp<=0 or g.p.distance_to(camp)>17: continue
		if not floor_clear(g.p) and not g.in_car:
			end_shift(g)
			g.p = open_spot(g.p,camp)
			g.body.position = pos(g.p)
		elif g.life.job in [6,7,8] or g.life.job==k: end_shift(g)
	reseat()
	hud.queue_redraw()

func model(site,k):
	var f=forts[site]
	if not f.models.has(k) or not is_instance_valid(f.models[k]):
		var fixture=Node3D.new()
		add_child(fixture)
		f.models[k]=fixture
		rooms.mount(self,site,k,fixture)
		if not f.has("built_cells"): f.built_cells=[]
		for pt in rooms.footprint(self,site,k):
			var cell=Vector2i(pt)
			if not grid.is_point_solid(cell): f.built_cells.append(cell)
			grid.set_point_solid(cell)
			if nav.region.has_point(cell): nav.set_point_solid(cell)
		blocked_paths.clear()
	var t=f.models[k]
	for tier in range(1,f.levels[k]+1): rooms.fit(self,site,k,t,tier)
	if k==5: t.get_meta("antenna").visible=f.roof.visible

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
	if i==14: return Rect2(p+Vector2(-504,-300),Vector2(449,41))
	if i in [12,13]: return Rect2(p+Vector2(-43+(i-12)*280,-263),Vector2(272,59))
	if i==11: return Rect2(p+Vector2(-501,209),Vector2(344,67))
	if i==10: return Rect2(p+Vector2(-488,-10),Vector2(404,60))
	if i==9: return Rect2(p+Vector2(-496,83),Vector2(420,54))
	if i==8: return Rect2(p+Vector2(-496,142),Vector2(420,56))
	if i>=6: return Rect2(p+Vector2(-146+(i-6)*335,209),Vector2(322,67))
	return Rect2(p+Vector2(-43,-190+i*64),Vector2(552,63))

func fort_input(e):
	if command.handle(self,e): return
	var i = -1
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_1 and e.keycode<=KEY_6: i = e.keycode-KEY_1
		if e.keycode==KEY_TAB: i = 14
		if e.keycode==KEY_R: i = 6
		if e.keycode==KEY_F: i = 8
		if e.keycode==KEY_7: i = 9
		if e.keycode==KEY_X: i = 10
		if e.keycode==KEY_8: i = 11
		if e.keycode==KEY_9: i = 12
		if e.keycode==KEY_0: i = 13
		if e.keycode in [KEY_ESCAPE,KEY_E]: i = 7
	if (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed:
		for j in 15:
			if fort_rect(j).has_point(e.position): i = j
	if i<0: return
	if i==14:
		managing = false
		toggle_pack()
		return
	if i in [12,13]: defense.order(self,i==13)
	elif i==11:
		defense.wire.order(self)
	elif i==10: construction.undo(self)
	elif i==9:
		if construction.total(camp)<construction.limit(self,camp): construction.start(self,6,camp,construction.anchor(self,camp,construction.total(camp)),3,240)
	elif i==8: scan_radio()
	elif i<6: improve(i)
	else:
		managing = false
		if i==6:
			daily.rest(self)
	hud.queue_redraw()

func draw_fort():
	if command.overview:
		command.draw(self)
		return
	var f = forts[camp]
	var p = hud.size/2
	var mint = Color("93dbb8")
	var gold = Color("f0c47c")
	hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("070d1399"))
	hud.draw_rect(Rect2(p-Vector2(533,303),Vector2(1066,606)),Color("111e23fa"))
	chip(fort_rect(14),shelters[camp]+"  •  เปิดคลังฐาน [Tab]")
	label_at(p+Vector2(-498,-234),"คลัง   อาหาร %d    ยา %d    อะไหล่ %d    กระสุน %d / %d"%[stash.get("Food",0),stash.get("Medkit",0),stash.get("Parts",0),stash.get("Pistol rounds",0),stash.get("Rifle rounds",0)],17,mint)
	label_at(p+Vector2(-498,-202),daily.summary(self)+"  •  "+daily.bonus(self,camp),17,gold)
	var scale_map = 125.0/maxf(11.,f.r+2.)
	var mid = p+Vector2(-278,-48)
	var outline = PackedVector2Array()
	for q in f.outline: outline.append(mid+q*scale_map)
	hud.draw_colored_polygon(outline,Color("294239"))
	hud.draw_polyline(outline,Color("bbac87"),4,true)
	defense.wire.mark(self,mid,scale_map)
	for segment in f.dividers:
		hud.draw_rect(Rect2(mid+(segment-camp)*scale_map-Vector2.ONE*scale_map*.29,Vector2.ONE*scale_map*.58),Color("a09272"))
	for door in f.doors:
		hud.draw_circle(mid+(door-camp)*scale_map,3.5,mint)
	hud.draw_circle(mid+Vector2.UP*scale_map,5,gold)
	for g in guards:
		if supply.on_site(self,g): hud.draw_circle(mid+(g.p-camp)*scale_map,4.,mint)
	for e in enemies:
		if homestead.inside(self,camp,e.p): hud.draw_circle(mid+(e.p-camp)*scale_map,5.,Color("ef6350"))
	for k in 6:
		var rect = fort_rect(k)
		var v = rect.position+Vector2(8,26)
		var n = level(k)
		var full = n==0 and daily.full(self,k)
		var cost = build_cost(k)
		if n:
			var at = mid+(pad_at(camp,k)-camp)*scale_map
			hud.draw_circle(at,16,Color("102329"))
			hud.draw_arc(at,16,0,TAU,32,mint,1.6,true)
			label_at(at+Vector2(-5,7),str(k+1),19,mint)
		hud.draw_line(rect.position,rect.position+Vector2(rect.size.x,0),Color("394941"))
		label_at(v,"%d   %s"%[k+1,FAC[k]]+("  ระดับ %d"%n if n else ""),21,mint if n else Color.WHITE)
		label_at(v+Vector2(28,28),EFFECT[k]+(("  %d ม."%int(scan_radius()) if k==5 else "  +%d"%output(k)) if n else "")+("   /   โบนัส" if f.bonus==k else ""),17,Color("adc4ba"))
		var action = "เต็มระดับ" if n==3 else "พื้นที่เต็ม" if full else ("อัป" if n else "สร้าง")+" %d ชิ้น • %d ชม."%[cost,3+n]
		var place = construction.position_of(k)
		if place>=0: action = "กำลังสร้าง" if place==0 else "รอคิว %d"%place
		label_at(v+Vector2(350,10),action,18,gold if n<3 and construction.budget(self,camp)>=cost and not full else Color("acb4b4"))
	if level(5)>0:
		chip(fort_rect(8),"[F]  ค้นหาผู้รอดชีวิต   %d ม."%int(scan_radius()) if radio_delay<=0 else "รอสัญญาณ   %d วินาที"%ceili(radio_delay))
		if radio_message!="" and (notice_time<=0 or construction.job.is_empty()): label_at(p+Vector2(-496,299),radio_message,16,mint)
	var built = construction.total(camp)
	var cap = construction.limit(self,camp)
	var label = "[7] ป้อม %d/%d • 3 ชิ้น • 4 ชม."%[built,cap]
	if built>=cap: label = "ป้อมครบ %d แห่ง • ยาม %d คน"%[cap,guards.filter(func(a):return a.get("tower",false) and a.active).size()]
	chip(fort_rect(11),defense.wire.caption(self))
	if construction.job.is_empty():
		journey.chat.fit(self,p+Vector2(-491,66),defense.wire.status(self),397,18,mint)
	var slot_number = construction.position_of(6)
	if slot_number>=0: label = "ป้อมยาม • "+("กำลังสร้าง" if slot_number==0 else "รอคิว %d"%slot_number)
	chip(fort_rect(9),label)
	construction.panel(self,p)
	defense.panel(self,p)
	if notice_time>0 and (radio_message=="" or not construction.job.is_empty()): label_at(p+Vector2(-480,299),notice,16,gold)
	chip(fort_rect(6),"[R]   พักและบันทึก")
	chip(fort_rect(7),"[E]   ปิด")
	command.chip(self,"back","กลับไปที่ผังฐาน [B]")

func patina(color,leaf=false,yard=false):
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://patina.gdshader")
	mat.set_shader_parameter("tint",Color(color))
	mat.set_shader_parameter("leaf",leaf)
	mat.set_shader_parameter("yard",yard)
	if not leaf and not yard:
		var kind = 0
		if color in city.skyline.SIDING or color in ["967653","b69978","84938a"]: kind = 1
		elif color in ["856459","84533b","983b2a","a45d40"]: kind = 2
		elif color in ["8c7460","788681"]: kind = 3
		elif color in city.skyline.ROOF: kind = 4
		elif color in ["253e43","283739","344748","142124"]: kind = 5
		mat.set_shader_parameter("surface_kind",kind)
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
		if absf(absf(a)-4.)<2. and b>r+1.: continue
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

const TH = {"POWER":"แบตเตอรี่","RELAY":"สถานีสื่อสาร","MOVE":"เดิน","FIRE":"ยิง","PLAY AGAIN":"เริ่มใหม่","CANCEL SEARCH":"หยุดค้นหา","EXIT TRUCK":"ลงรถ","RESCUE":"ช่วยหมอ","CLEAR GATE FIRST":"กำจัดซอมบี้หน้าประตู","CLEAR AREA FIRST":"กำจัดซอมบี้ในพื้นที่","CLAIM BASE":"ตรวจสิทธิ์ยึดฐาน","MANAGE BASE":"โต๊ะจัดการฐาน","BUILD CLINIC":"สร้างห้องพยาบาล","DRIVE":"ขับรถ","FRIDGE":"ตู้เย็น","DRAWERS":"ลิ้นชัก","POWER BANK":"ตู้แบตเตอรี่","MEDICINE":"ตู้ยา","TOOLBOX":"กล่องเครื่องมือ","GUN LOCKER":"ตู้ปืน","AMMO":"ตู้กระสุน","Pistol":"ปืนพก","Helmet":"หมวกนิรภัย","Vest":"เสื้อเกราะ","Power cell":"แบตเตอรี่","Parts":"อะไหล่","Food":"อาหาร","Medkit":"ชุดปฐมพยาบาล","Pistol rounds":"กระสุนปืนพก","Rifle rounds":"กระสุนไรเฟิล","Rifle":"ปืนไรเฟิล","MEDIC":"หมอ","HELP":"ช่วยด้วย","NOK":"นก","KAI":"ไก่","MIN":"มิน","DOC":"หมอ","DEFEND":"ป้องกัน","RETREAT":"ถอย","REST":"พัก","RETURN":"กลับฐาน","SEARCH":"ค้นหา","SCOUT":"สำรวจ","TRUCK":"รถกระบะ","DRIVING":"กำลังขับรถ","MELEE":"ประชิด","RELOADING":"เติมกระสุน","RIFLE  [2]":"ไรเฟิล  [2]","PISTOL  [1]":"ปืนพก  [1]","PACK  [TAB]":"กระเป๋า [Tab]","CLOSE":"ปิด","SAVE":"บันทึก","SAVED":"บันทึกแล้ว","SAVE FAILED":"บันทึกไม่สำเร็จ","PATROL":"ลาดตระเวน","IDLE":"รอ"}
func thai(txt):
	if txt in outfit.DATA: return outfit.DATA[txt][0]
	if txt in stock.names: return stock.names[txt]
	if txt in CLOSE: return CLOSE[txt][5]
	if TH.has(txt): return TH[txt]
	if txt.begins_with("[E]  "): return "[E]  "+thai(txt.substr(5))
	if txt.begins_with("REPAIR GATE / "): return "ซ่อมประตู  /  อะไหล่ "+txt.split(" ")[3]+" ชิ้น"
	if txt.begins_with("NEED "): return "ต้องใช้อะไหล่ "+txt.split(" ")[1]+" ชิ้น"
	if txt.begins_with("SEARCH "): return "ค้น"+thai(txt.substr(7))
	if txt.begins_with("OPEN "): return "เปิด"+thai(txt.substr(5))
	return txt.replace("  NIGHT","  กลางคืน").replace("  DAY","  กลางวัน")

var outfit=preload("res://outfitter86.gd").new()
var gear = {"Helmet":0,"Vest":0}
var worn = []
var pockets=[]
var stash = {}
var selection = -1
var held_slot = -1
var pointer = Vector2.ZERO
var last_tap = 0
var armor_models = {}
const BAG_KEYS = ["Medkit","Food","Parts","Pistol rounds","Rifle rounds","Helmet","Vest"]
const INFO = {"Knife":"แทงเร็ว • ใช้แรงน้อย","Bat":"ฟาดกว้าง • ผลักศัตรูถอย","Crowbar":"ตีหนัก • ทำให้ชะงัก","Axe":"ผ่าแรง • ใช้แรงมาก","Pistol":"อาวุธหลัก • ใช้กระสุนปืนพก","Rifle":"อาวุธระยะไกล • ใช้กระสุนไรเฟิล","Medkit":"ฟื้นพลังชีวิต 40 หน่วย","Food":"อาหาร +45  กำลัง +20","Parts":"ใช้ซ่อมประตูและก่อสร้าง","Helmet":"ลดความเสียหายจากซอมบี้ 10%","Vest":"ลดความเสียหายจากซอมบี้ 20%","Power cell":"นำกลับไปที่สถานีสื่อสาร","Pistol rounds":"กระสุนสำรองสำหรับปืนพก","Rifle rounds":"กระสุนสำรองสำหรับไรเฟิล"}

func page_button():
	return Rect2(hud.size/2+Vector2(-212,188),Vector2(134,52))

func turn_page():
	stock.page = (stock.page+1)%5
	reset_bag()
	hud.queue_redraw()

func reset_bag():
	selection = -1
	held_slot = -1
	last_tap = 0

func protection():
	return outfit.armor(worn)

func show_armor():
	if armor_models.is_empty():
		armor_models.Helmet = oval(hero.get_node("Head"),Vector3(0,.092,.012),Vector3(.272,.176,.305),"797850")
		armor_models.Vest = oval(hero,Vector3(0,1.25,0),Vector3(.565,.55,.41),"4b503d")
	for key in armor_models: armor_models[key].visible = key in worn
	outfit.visuals(self)

func near_store():
	return camp!=HOME and homestead.at_table(self,camp)

func container_items():
	if opened!=null: return caches[opened].items
	if not near_store(): return {}
	return personal.contents() if personal.weapons_page else stash

func carried():
	var inventory = {"Knife":int("Knife" in owned),"Bat":int("Bat" in owned),"Crowbar":int("Crowbar" in owned),"Axe":int("Axe" in owned),"Pistol":int("Pistol" in owned),"Rifle":int(unlocked),"Medkit":kits,"Food":meals,"Parts":parts,"Pistol rounds":reserve[0],"Rifle rounds":reserve[1],"Power cell":0,"Helmet":gear.Helmet,"Vest":gear.Vest}

	inventory.merge(stock.counts)
	for key in stock.EXTRA:
		if key in CLOSE or key in stock.GUNS: inventory[key] = int(key in owned)
	return inventory

func deposit(k):
	if opened==null and k in owned:
		personal.deposit(self,k)
		return
	if opened==null and near_store(): personal.weapons_page=false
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
	if i>=32: return Rect2(p+Vector2(-557+(i-32)%3*92,-158+int((i-32)/3)*85),Vector2(63,61))
	if i>=16: return Rect2(p+Vector2(227+(i-16)%4*78,-180+(i-16)/4*77),Vector2(70,70))
	if i<4: return Rect2(p+Vector2(-208+i*84,-180),Vector2(70,70))
	return Rect2(p+Vector2(-208+(i-4)%4*84,-55+(i-4)/4*77),Vector2(70,70))

func loot_rect(i):
	if i<0: return bag_button(4 if i==-1 else 7)
	return bag_rect(i+16)

func bag_button(i):
	var p = hud.size/2
	if i==1: return Rect2(p+Vector2(345,-241),Vector2(187,51))
	if i==0: return Rect2(p+Vector2(-560,250),Vector2(553,56))
	if i==7: return Rect2(p+Vector2(466,-305),Vector2(103,52))
	if i==6: return Rect2(p+Vector2(-65,188),Vector2(175,52))
	if i>=4: return Rect2(p+Vector2(223+(i-4)*158,149),Vector2(150,64))
	return Rect2(p+Vector2(-560+i*283,250),Vector2(270,56))

func remote_button():
	return Rect2(hud.size*.5+Vector2(185,-241),Vector2(148,51))

func remote_offset():
	outfit.remote_page=mini(outfit.remote_page,maxi(0,int((container_items().size()-1)/16)))
	return outfit.remote_page*16

func slot_key(i):
	if i<0: return ""
	if i>=32: return (selected if selected!="Fists" else "") if i==34 else outfit.equipped(worn,i-32)
	if i>=16:
		var keys = container_items().keys()
		var offset=i-16+remote_offset()
		return keys[offset] if offset<keys.size() else ""
	var k = pockets[stock.slot(i)]
	return k if carried().get(k,0)>int(k in worn) else ""

func activate_slot(i):
	var k = slot_key(i)
	if k=="": return
	if i>=16 and i<32:
		take(i-16+remote_offset())
	elif k=="Shells": reload_gun()
	elif outfit.group(k)>=0: outfit.wear(self,k)
	elif k in outfit.ITEMS: outfit.consume(self,k)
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
		if opened==null and personal.weapons_page and k in owned:
			personal.report(self,"มีอาวุธชนิดนี้แล้ว")
			reset_bag()
			return
		var page_before = stock.page
		take(a-16+remote_offset())
		stock.page = page_before
		var j = pockets.find(k)
		if j>=0:
			pockets[j] = pockets[stock.slot(b)]
			pockets[stock.slot(b)] = k
	elif a>=32 and a!=34 and b<16: activate_slot(a)
	elif b>=32 and (outfit.group(k)==b-32 or b==34 and k in owned):
		if a<16: activate_slot(a)
	reset_bag()

func bag_action(i):
	match i:
		0:
			if selection<0 or slot_key(selection)=="": return
			activate_slot(selection)
		1: personal.toggle(self)
		2: assign_medic()
		3:
			if auto_save: checkpoint()
		4: take(-1)
		5:
			if opened==null and personal.weapons_page:
				if selection>=0 and selection<16 and slot_key(selection) in owned:
					personal.deposit(self,slot_key(selection))
				else:
					var amount=owned.size()
					for k in owned.duplicate(): personal.deposit(self,k)
					if owned.is_empty(): personal.report(self,"ฝากอาวุธ %d ชิ้น"%amount if amount else "ไม่มีอาวุธให้ฝาก")
			else:
				for k in BAG_KEYS+stock.STACK: deposit(k)
		6:
			var counts = carried()
			var sorted = pockets.slice(4)
			sorted.sort_custom(func(a,b):return counts.get(a,0)>counts.get(b,0))
			pockets = pockets.slice(0,4)+sorted
			stock.page = 0
		7:
			outfit.message=""
			outfit.remote_page=0
			opened = null
			pack = false
	reset_bag()
	hud.queue_redraw()

func bag_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		var keys = [KEY_ENTER,KEY_U,KEY_B,KEY_NONE,KEY_E,KEY_P,KEY_T,KEY_ESCAPE]
		if e.keycode in [KEY_H,KEY_KP_ENTER]: bag_action(0)
		elif e.keycode==KEY_V: turn_page()
		elif e.keycode==KEY_TAB: bag_action(7)
		elif e.keycode in keys: bag_action(keys.find(e.keycode))
		elif e.keycode>=KEY_1 and e.keycode<=KEY_9:
			var i = e.keycode-KEY_1
			if opened!=null: take(i+remote_offset())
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
	for i in 38:
		if bag_rect(i).has_point(pointer): idx = i
	if e.pressed:
		outfit.message=""
		if container_items().size()>16 and remote_button().has_point(pointer):
			outfit.remote_page=(outfit.remote_page+1)%ceili(container_items().size()/16.)
			reset_bag()
			hud.queue_redraw()
			return
		if page_button().has_point(pointer):
			turn_page()
			return
		for i in 8:
			if i==1 and (opened!=null or not near_store()): continue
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
	journey.chat.fit(self,p+Vector2(-555,-266),"สัมภาระ • "+people[0].name,320,25,gold)
	var hint="แตะดูข้อมูล • แตะซ้ำเพื่อใช้หรือหยิบ • ลากเพื่อย้าย"
	if opened==null and near_store() and personal.weapons_page:
		hint=personal.feedback if personal.feedback!="" else "เลือกอาวุธในกระเป๋าแล้วแตะฝาก • แตะซ้ำในตู้เพื่อหยิบ"
	if outfit.message!="": hint=outfit.message
	journey.chat.fit(self,p+Vector2(-218,-267),hint,662,20,mint)
	label_at(p+Vector2(-555,-203),"อุปกรณ์ที่สวม",23,plain)
	label_at(p+Vector2(-209,-201),"ช่องด่วน   1–4",22,gold)
	var used=outfit.usage(self)
	var cap=outfit.limit(worn)
	journey.chat.fit(self,p+Vector2(-209,-71),"%d/%d ช่อง • %.1f/%d กก. • วิ่ง %d%%"%[used[0],cap[0],used[1],cap[1],roundi(100.-32.*field.strain(self))],364,19,Color("ff997a") if used[0]>=cap[0] or used[1]>=cap[1] else gold)
	var remote = opened!=null or near_store()
	var preview = "" if remote else inspect_key()
	if container_items().size()>16: chip(remote_button(),"คลัง %d/%d ›"%[1+int(remote_offset()/16),ceili(container_items().size()/16.)])
	else: label_at(p+Vector2(226,-201),thai(caches[opened].kind) if opened!=null else ("ตู้อาวุธ" if personal.weapons_page else "คลังฐาน") if remote else "ตรวจอาวุธ" if preview!="" else "คลังอยู่ที่โต๊ะแผนที่",22,gold)
	var at_desk=opened==null and remote
	if at_desk: chip(bag_button(1),"ไปคลังของ [U]" if personal.weapons_page else "ไปตู้อาวุธ [U]")
	var items = container_items()
	var counts = carried()
	for i in 38:
		var rect = bag_rect(i)
		var k = slot_key(i)
		hud.draw_rect(rect,Color("213037" if i<16 else "302e29" if remote else "1b2528"))
		if k!="":
			item_art(rect.get_center(),k)
			var n = items[k] if i>=16 and i<32 else counts[k]-int(k in worn) if i<16 else 1
			if n>1: label_at(rect.end-Vector2(29,5),str(n),18,plain)
		if i>=32: label_at(rect.position-Vector2(0,4),["ศีรษะ","ลำตัว","อาวุธ","มือ","เท้า","เป้"][i-32],16,mint)
		hud.draw_rect(rect,gold if i==selection else Color("536765"),false,3 if i==selection else 1)
	if at_desk and personal.weapons_page and items.is_empty():
		label_at(p+Vector2(243,-41),"ลากอาวุธมาฝากที่นี่",19,mint)
	if opened!=null and items.is_empty(): label_at(p+Vector2(240,90),"ว่างเปล่า • ถูกค้นไปแล้ว",18,gold)
	if preview!="": armory.panel(self,p+Vector2(218,-182),preview)
	for j in 4:
		var q = p+Vector2(-555,16+j*34)
		var value = [hp,energy,food,protection()*10][j]
		label_at(q,["ชีวิต","กำลัง","อาหาร","เกราะ"][j],19,plain)
		hud.draw_rect(Rect2(q+Vector2(70,-14),Vector2(131,11)),Color("33403f"))
		hud.draw_rect(Rect2(q+Vector2(70,-14),Vector2(131.*value/[skills.max_hp(self),skills.max_energy(self),100,100][j],11)),[Color("d26958"),mint,gold,Color("87b2dd")][j])
		label_at(q+Vector2(211,0),str(int(value)),18,plain)
	chip(page_button(),"หน้า %d/5 [V]"%(1+stock.page))
	var chosen = slot_key(selection)
	if chosen!="":
		journey.chat.fit(self,p+Vector2(-555,169),"%s • %.2f กก. • %d/ช่อง"%[thai(chosen),outfit.kg(self,chosen),outfit.stack(chosen)],299,19,gold)
		var info="พกไว้ • ฝึกจากการกระทำเร็วขึ้น 25%" if chosen in stock.BOOKS else INFO.get(chosen,stock.NOTES.get(chosen,""))
		if chosen in outfit.DATA: info=outfit.DATA[chosen][2]
		if at_desk and personal.weapons_page and selection>=16 and selection<32:
			info="มีอาวุธนี้แล้ว" if chosen in owned else "กระสุนในปืน %d นัด"%personal.locker[chosen][0] if chosen in stock.GUNS else "แตะซ้ำเพื่อหยิบอาวุธ"
		journey.chat.fit(self,p+Vector2(-555,211),info,302,18,plain)
	elif remote: label_at(p+Vector2(-555,193),"ลากของข้ามฝั่งเพื่อเก็บหรือฝาก",18,mint)
	else: label_at(p+Vector2(-555,193),"แตะอาวุธเพื่อดูภาพขยาย",18,mint)
	for i in 8:
		if i==1 or (not remote and i in [4,5]): continue
		chip(bag_button(i),[("เลือกสิ่งของเพื่อใช้" if chosen=="" else ("หยิบ " if selection>=16 and selection<32 else "ถอด " if selection>=32 and selection!=34 else "สวม " if outfit.group(chosen)>=0 else "ดูผล " if chosen in stock.ALL_MANUALS else "ใช้ ")+thai(chosen)+"  [Enter]"),"",("ให้หมอตาม" if stationed else "ให้หมอรอ") if recruited and player.distance_to(camp)<=2.5 and guards[3].p.distance_to(player)<=4 and not driving else "ไปที่ฐานพร้อมหมอ",thai(save_status),"หยิบอาวุธ [E]" if at_desk and personal.weapons_page else "เก็บหมด [E]",("ฝากชิ้นนี้ [P]" if selection>=0 and selection<16 and chosen in owned else "ฝากทุกชิ้น [P]") if at_desk and personal.weapons_page else "ฝากหมด [P]","จัดเรียง [T]","ปิด"][i])
	if held_slot>=0 and slot_key(held_slot)!="" and pointer.distance_to(bag_rect(held_slot).get_center())>36:
		item_art(pointer,slot_key(held_slot))

# Community routines and saved experience
var skills
var xp = [0,0,0.0,0,0]
var team_open = false
const DUTY = ["รักษาแผล","พรวนดิน","นอนพัก","จัดกระสุน","คัดเศษโลหะ","ติดต่อทางวิทยุ","พักผ่อน","กินข้าว","เฝ้าประตู","ก่อสร้าง"]
const ROLES = ["ลาดตระเวน","คุ้มกัน","สำรวจ","แพทย์","เกษตรกร","ช่าง","สื่อสาร","กู้ภัย","กู้ภัย"]

func rank_of(value):
	return mini(7,int(value/8.0))

func init_member(g,id):
	g.life = {"energy":float([85,75,90,89,78,17,72,64,69][id%9]),"food":80.0,"mood":70.0,"work":0,"shots":0,"job":-1,"time":0.0,"target":Vector2.ZERO,"focus":Vector2.ZERO,"cursor":[2,3,4,0,1,2,5,5,1][id%9],"preference":-1}
	g.id = id
	g.joined = false
	g.order = "free"
	g.need = ["","","food","","","med","","",""][id%9] if id<7 else ""
	g.watch = g.p
	g.event_time = 0.0
	g.encounter = false
	g.in_car = false
	if g.need=="med": g.hp = 48
	if g.need=="food": g.life.food = 14
	g.bio = people[id+1]
	g.life.shots = g.bio.shots
	if id%4!=0: g.ammo=0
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
	return Rect2(hud.size/2+Vector2(-162,160),Vector2(324,66))

func near_people():
	var list = (guards+townsfolk.people).filter(func(g):return g.hp>0 and g not in townsfolk.hostile and g.body.visible and g.p.distance_to(player)<2.65 and clear_line(player,g.p))
	list.sort_custom(func(a,b):return a.p.distance_squared_to(player)<b.p.distance_squared_to(player))
	if rescue.active()!=null:
		var escorted = rescue.survivor(self)
		if escorted in list and rescue.arrived(self,escorted):
			list.erase(escorted)
			list.push_front(escorted)
	return list

func members():
	return guards.filter(func(g):return g.joined)

func give_order(g,order):
	if g.hp<=0 or g.life.has("trip"): return
	if recovery_team.infected(g.bio) and camp!=HOME and recovery_team.has_ward(self): order="base"
	if g.id==radio_id:
		radio_message = ""
		radio_id = -1
	end_shift(g)
	if not g.joined:
		tenure.earn(100)
		if people[0].job==9: skills.award(self,4,2)
	g.joined = true
	g.order = order
	g.life.scout_minutes=0.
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
	if g.get("invited",false):
		if g.joined or camp==HOME: g.erase("invited")
		else:
			var dest=gate(camp)+Vector2(0,2)
			g.task="มาถึงแล้ว • คุยได้" if townsfolk.travel(self,g,dest,dt,3.6,1.5) else "มาตามสัญญาณวิทยุ"
			return
	if g.order in ["shelter","post"]:
		g.task = "รอความช่วยเหลือ" if g.order=="shelter" else "ดูแลเสบียง"
		if g.p.distance_to(player)<2.5:
			g.body.rotation.y = atan2(g.p.x-player.x,g.p.y-player.y)
		elif g.p.distance_to(g.home)>.55: go_to(g,g.home,dt,2.8,.41)
		elif g.order=="shelter":
			bend_arm(g.body,0,Vector3(-.314,1.046,-.091),Vector3(.05,1.053,-.241))
		return
	if not g.joined and g.order!="follow":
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
			g.task = ["สำรวจถนน","วิ่งหาที่หลบ","ตามหาอาหาร","ค้นหายา","หาเมล็ดพันธุ์","หาเครื่องมือ","ตามหาวิทยุ"][g.id%7]
		return
	match g.order:
		"follow":
			g.task = "ติดตาม"
			var target = city.surface(player) if city.upstairs(player) and not city.upstairs(g.p) else player
			var d = g.p.distance_to(target)
			if driving:
				g.task = "ตามไปที่รถ"
				if d<7 and room_at(g.p)==null and fleet.motor.board(self,g,dt): return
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
			if not bonds.escort(self,g,dt): survive(g,dt)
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
				if nav.get_point_path(Vector2i(camp),Vector2i(p)).is_empty(): continue
				score = cost
				best = p
	return best

func end_shift(g):
	g.erase("upstairs_rest")
	if g.active and g.life.job in [0,6]:
		g.body.position=pos(g.p)
		g.body.get_node("Contact").show()
	g.rearming = false
	if g.get("tower",false) and g.active and occupied_by_actor(g.p,g.body):
		var at = free_place(g.p,g.body)
		if at!=null: g.p = at
	g.tower = false
	if g.active:
		g.tool.visible = false
		for limb in g.arms: limb.transform = limb.get_meta("original")
		combat_pose(g.body,false,0)
		g.body.rotation.x = 0
		g.body.rotation.z = 0
		g.body.position = pos(g.p)
		stride(g.body,0,0)
		for parent in [g.tool,g.prop_root]:
			for part in parent.get_children():
				parent.remove_child(part)
				part.queue_free()
		g.fixture = null
	g.active = false
	g.life.job = -1
	g.life.time = 0.0
	g.route = PackedVector2Array()
	g.step = 0
	g.repath = 0
	g.goal = null

func available_job(k,applicant=null):
	for person in guards:
		if person.life.job==k: return false
		if applicant!=null and person!=applicant and person.order=="base" and person.life.preference==k and supply.on_site(self,person) and person.life.energy>=28 and person.life.food>=34 and person.hp>=84: return false
	return level(k)>0

func choose_job(g):
	var s = g.life
	if g.hp<84 and recovery_team.can_admit(self,g): return 0
	if (s.energy<28 or g.hp<55) and daily.can_sleep(self): return 6
	if s.food<34 and stash.get("Food",0)>0: return 7
	var shift=patrol.shift(self,g)
	if shift==1 and daily.can_sleep(self) and s.energy<skills.max_energy(self,g)-5: return 6
	if patrol.mealtime(self,g) and stash.get("Food",0)>0: return 7
	if shift==2: return 8
	if s.preference in [2,6] and daily.can_sleep(self): return 6
	if s.preference==7 and stash.get("Food",0)>0: return 7
	if s.preference==8 or s.preference in [0,1,3,4,5] and available_job(s.preference,g): return s.preference
	var priority=command.priority(self,g)
	if priority>=0: return priority
	for task in command.batches:
		if task!=2 and (task!=0 or not recovery_team.infected(g.bio)) and available_job(task,g): return task
	if construction.vacant(self,g): return 8
	if g.bio.job==2 and not recovery_team.infected(g.bio) and available_job(0) and not members().any(func(other):return other.hp>0 and other.hp<84): return 0
	var specialty=skills.JOB_OUTPUT[g.bio.job]
	if specialty==3 and stash.get("Parts",0)>0 and available_job(3,g): return 3
	if specialty>0 and specialty not in [2,3] and available_job(specialty,g): return specialty
	for offset in 5:
		var k = 1+posmod(s.cursor-1+offset,5)
		if k==3 and stash.get("Parts",0)>0 and available_job(3,g): return 3
		if k not in [2,3] and available_job(k,g): return k
	return 8

func begin_shift(g,k):
	var s = g.life
	var origin = camp
	var focus = camp
	if k==6 and camp in loft.rooms and daily.sleeping(self)>=daily.beds(self)-2:
		focus=loft.up[camp].at
		origin=focus+Vector2.LEFT
	elif k==6 and level(2)>0:
		focus=pad_at(camp,2)
		origin=focus+Vector2.DOWN
	elif k<6:
		focus = pad_at(camp,k)
		origin = focus+Vector2.DOWN
		if k!=0: s.cursor = k%5+1
	elif k==8:
		origin = gate(camp)+Vector2(1 if g.id%2 else -1,-2)
		focus = gate(camp)
	else:
		var direction=1 if k==7 else -1
		origin = camp+Vector2((forts[camp].width+1)*direction,1)
		focus=origin+Vector2.UP
	g.tower = k==8 and construction.vacant(self,g)
	if g.tower:
		g.post = construction.free_post(self,g)
		origin = construction.anchor(self,camp,g.post)
	s.target = origin if k==3 else open_spot(origin,focus)
	if g.tower and s.target.distance_to(origin)>1.6: g.tower = false
	s.focus = focus
	s.job = k
	s.time = 0.0
	g.step = 0
	g.route = PackedVector2Array()
	g.repath = 0.0

func shift_length(g):
	if g.get("tower",false) or g.life.job==8 and patrol.shift(self,g)==2: return 120./GAME_MINUTES_PER_SECOND
	return [13.0,17.0,16.0,15.0,15.0,14.0,12.0,7.0,11.0,12.0][g.life.job]

func walk_to_duty(g,dt):
	var s = g.life
	if g.p.distance_to(s.target)<1.36 and occupied_by_actor(s.target,g.body):
		g.delay_at_job=g.get("delay_at_job",0.)+dt
		if g.delay_at_job>.77:
			var alt=open_spot(s.target,s.focus)
			if s.job!=3 and alt.distance_to(s.target)<=1.5 and alt!=s.target:
				s.target=alt
				g.repath=0.
			else: end_shift(g)
			g.delay_at_job=0.
			return false
	else: g.delay_at_job=0.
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
	var duty=patrol.shift(self,g)
	if s.get("last_shift",duty)!=duty and s.job in [1,3,4,5,8]: end_shift(g)
	s.last_shift=duty
	if s.preference<0 and s.job in [1,4,5,8] and not g.get("tower",false) and not command.batches.has(s.job) and s.time>=1.:
		var priority=command.priority(self,g)
		if priority>=0 and priority!=s.job:
			end_shift(g)
			begin_shift(g,priority)
	if s.job==8 and (s.energy<28 and daily.can_sleep(self) or patrol.mealtime(self,g) and stash.get("Food",0)>0): end_shift(g)
	if s.job<0:
		if duty==1 and g.p.distance_to(camp)<14. and not homestead.alarm and not recovery_team.resting(g):
			var meal=(s.food<34 or patrol.mealtime(self,g)) and stash.get("Food",0)>0
			if not meal and (not daily.can_sleep(self) or s.energy>=skills.max_energy(self,g)-5):
				g.task="พักนอกเวร"
				s.food=maxf(0.,s.food-dt*.03)
				s.mood=minf(100.,s.mood+dt*.045)
				go_to(g,camp+Vector2(1 if g.id%2 else -1,1),dt,2.2,1.85)
				return true
		if g.p.distance_to(camp)>17 and (g.id>=4 or g.goal==camp or s.preference>=0 or g.hp<84 or s.energy<=30):
			begin_shift(g,8)
		else: begin_shift(g,choose_job(g))
	if s.job==8 and g.p.distance_to(camp)<14 and s.time==0 and not g.active and s.preference!=8:
		var k = choose_job(g)
		if k!=8: begin_shift(g,k)
	if not clear_at(s.target) or inside_car(s.target):
		end_shift(g)
		return true
	if not g.active:
		if not walk_to_duty(g,dt): return true
		if s.job==7 and supply.withdraw(self,"Food",1)==0:
			end_shift(g)
			return true
		g.active = true
		g.p = s.target
		g.body.position = pos(g.p)
		g.stock = 0
		prepare_pose(g)
	var k = s.job
	g.task = "เฝ้าป้อมยาม" if g.get("tower",false) else DUTY[k]
	if k==0 and g.bio.job==2 and g.hp>=84: g.task = "ดูแลผู้ป่วย" if command.needs_doctor(self) else "ตรวจอุปกรณ์"
	if k==4 and command.can_repair(self,g): g.task="ซ่อมรถประจำฐาน"
	s.food = maxf(0,s.food-dt*.06)
	var resting = k in [0,6,7]
	var gain = (6.7 if k==6 else 1.1)*(1.+.1*skills.effect(2,2,g))
	var drain = (.26 if k==8 else .46)*(.55 if g.bio.perk==3 else 1.)*(1.-.1*skills.effect(2,1,g))
	s.energy = clampf(s.energy+dt*(gain if resting else -drain),0,skills.max_energy(self,g))
	instincts.team_spirit(self,g,dt)
	s.mood = clampf(s.mood+dt*(-1.6 if g.hp<45 or s.food<25 else 1.25 if resting else -.18),0,100)
	if k==0 and level(0)>0 and not homestead.alarm and not recovery_team.infected(g.bio): g.hp = minf(recovery_team.cap(self,g),g.hp+dt*(.42+.12*output(0)))
	
	if g.bio.perk==7 and k==6: s.energy = minf(skills.max_energy(self,g),s.energy+dt*3.5)
	if k==7: s.food = minf(100,s.food+dt*11.0)
	s.time += dt*(1.0 if resting or g.get("tower",false) else (.78+s.mood*.003+rank_of(s.work)*.065+skills.expertise(self,k,g))*(1.35 if g.bio.perk==5 else 1.15 if g.bio.perk==6 else 1.0))
	animate_duty(g)
	if s.time>=shift_length(g):
		if g.get("tower",false): construction.last_watch = g.id
		if k in [1,3,4,5]:
			if k!=3: skills.work(self,k,2,g)
			var amount = 1
			if k==4 and command.repair_car(self,g):
				end_shift(g)
				return true
			match k:
				1:
					supply.store(self,"Food",amount)
					if g.bio.job in [5,9]:
						for peer in members():
							if not supply.on_site(self,peer): continue
							var boost=20.*skills.expertise(self,1,g)
							if g.bio.job==5: peer.life.energy=minf(skills.max_energy(self,peer),peer.life.energy+boost)
							else: peer.life.mood=minf(100.,peer.life.mood+boost)
				2,3: pass
				4: supply.store(self,"Parts",amount)
				5: radio_delay = maxf(0.,radio_delay-amount*6.)
			if k in [1,4] and player.distance_to(camp)<16:
				notice = thai(g.title)+" ส่งเข้าคลัง • "+EFFECT[k]+" +"+str(amount*([1,1,3,2,1,1][k]))
				notice_time = 1.8
		elif k==0 and g.bio.job==2 and g.hp>=84 and not recovery_team.resting(g):
			skills.work(self,k,2,g)
			s.mood=minf(100.,s.mood+2.)
		if k==s.preference and k in [6,7,8] and not (k==8 and construction.towers.has(camp)): s.preference = -1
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
		light.position = Vector3(0,1.8,-.67) if k in rooms.INDOOR else Vector3(-.8,2.26,-.72)
		light.light_color = Color("ffbe71" if k!=0 else "c9ebff")
		light.omni_range = 4.7
		light.light_energy = 1.35
		g.fixture = light
		if k not in rooms.INDOOR:
			drum(g.prop_root,Vector3(-.8,1.16,-.72),.025,2.32,"393e3a")
			drum(g.prop_root,Vector3(-.8,2.37,-.72),.19,.15,"4c493c",.08)
			drum(g.prop_root,Vector3(-.8,2.298,-.72),.201,.016,"323b3c")
			drum(g.prop_root,Vector3(-.8,2.459,-.72),.064,.052,"373d38")
			drum(g.prop_root,Vector3(-.8,.043,-.72),.155,.086,"4a483d",.098)
			for j in 4:
				var axis = Vector3(cos(j*PI*.5),0,sin(j*PI*.5))
				drum(g.prop_root,Vector3(-.8,2.202,-.72)+axis*.114,.006,.213,"4b5045")
			drum(g.prop_root,Vector3(-.8,2.094,-.72),.121,.022,"38413f")
			var bulb = oval(g.prop_root,Vector3(-.8,2.22,-.72),Vector3(.17,.22,.17),"fff1c6")
			var glow = StandardMaterial3D.new()
			glow.emission_enabled = true
			glow.emission = light.light_color
			bulb.material_override = glow
	g.prop_root.position = pos(g.p,.06)
	g.prop_root.rotation.y = g.body.rotation.y
	var t = g.tool
	t.transform = Transform3D.IDENTITY
	fieldwork.prepare(self,g)

func animate_duty(g):
	fieldwork.animate(self,g)

func team_button():
	return Rect2(hud.size.x-495,22,177,64)

const UI=preload("res://interface.gd")
var hub=preload("res://community.gd").new()

func team_input(e):
	if pack or map_open or managing or opened!=null: return false
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if team_open and key==KEY_ESCAPE:
		hub.back(self)
		return true
	if key==KEY_C or (not team_open and tap and team_button().has_point(e.position)) or (team_open and not crossings.shown and (tap and Rect2(hud.size/2+Vector2(400,-308),Vector2(150,55)).has_point(e.position))):
		team_open = not team_open
		hub.selected=-1
		hub.page=0
		bonds.shown=false
		ops.shown=false
		ops.yard=false
		crossings.shown=false
		recovery_team.shown=false
		supply.shown = false
		patrol.panel=false
		skills.shown = false
		fitting.clear()
		fingers.clear()
		shooting = false
		hud.queue_redraw()
		return true
	if not team_open: return false
	if crossings.shown: return crossings.input(self,e,tap)
	if patrol.input(self,e,tap,key): return true
	if crossings.input(self,e,tap): return true
	if ops.input(self,e,tap): return true
	if bonds.input(self,e,tap): return true
	if not skills.shown and not supply.shown and recovery_team.handle(self,e,key,tap): return true
	if supply.handle(self,e,key,tap): return true
	if skills.handle(self,e,key,tap): return true
	return hub.handle(self,tap,e.position if tap else Vector2.ZERO,key)

func draw_team():
	var p=hud.size/2
	hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("071316d9"))
	UI.box(hud,Rect2(p-Vector2(576,332),Vector2(1152,664)),UI.PANEL,14.)
	if not crossings.shown: chip(Rect2(p+Vector2(400,-308),Vector2(150,55)),"ปิด [C]")
	if not hub.active(self):
		hub.draw(self)
		return
	if patrol.panel:
		patrol.draw(self)
		return
	if crossings.shown:
		crossings.draw(self)
		return
	if ops.shown:
		ops.draw(self)
		return
	if bonds.shown:
		bonds.draw(self)
		return
	if recovery_team.shown:
		recovery_team.draw(self,p)
	elif supply.shown:
		chip(supply.button(self,-3),"กลับชุมชน [B]")
		supply.draw(self,p)
	elif skills.shown:
		chip(skills.toggle_rect(self),"กลับชุมชน [K]")
		skills.draw(self)

# Reach, damage, cycle in seconds, stamina, sweep half-angle, display name, knockback.
const CLOSE = {
	"Cleaver":[1.48,2,.41,5,.88,"มีดปังตอ",.16],
	"Saber":[2.,2,.62,10,1.17,"ดาบลาดตระเวน",.24],
	"Baton":[1.76,1,.39,4,1.23,"กระบองยาม",.88],
	"Sledge":[2.06,4,1.13,21,1.01,"ค้อนปอนด์",1.1],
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

func side_button():
	return Rect2(hud.size.x-198,343,102,54)

func camera_hint():
	if shoulder:
		notice="ลากพื้นที่ว่างฝั่งขวาเพื่อหมุนกล้อง • กดวงขวาล่างเพื่อโจมตี"
		notice_time=5.

func change_view():
	shoulder=not shoulder
	camera_hint()
	if not shoulder:
		notice="มุมสูง • แตะข้ามไหล่เพื่อกลับ"
		notice_time=1.8
	rig.reset()
	fingers.clear()
	pinch.clear()
	shooting=false
	follow()
	apply_light()
	hud.queue_redraw()

func choose_weapon(k):
	if k!="Fists" and not k in owned: return
	if loading>0 or swing_time>0: return
	for tool in hand_models.values(): tool.visible = false
	ready_time = 2.6 if k in hand_models else 0.
	if k!=selected: motion.reset()
	selected = k
	if k in CLOSE and k!="Fists": preferred = k
	rifle = k in ["Rifle","Shotgun","SMG","DMR"]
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
	if direction==Vector2.ZERO:
		var nest=tenure.near_nest(self)
		if nest==null: return
		direction=player.direction_to(tenure.nests[nest].at)
		if direction.is_zero_approx(): direction=Vector2.UP
	senses.noise(self,player,.65 if kind=="Knife" and senses.quiet else 2.3 if kind in ["Fists","Knife"] else 5.6)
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
	var nest=tenure.target(self,swing_dir,maxf(stats[0],1.82),.97)
	if nest!=null:
		tenure.hit(self,nest,1 if swing_key=="Fists" else 4 if swing_key in ["Hammer","Axe","Sledge"] else 2)
		return
	var targets = []
	for enemy in targets_in_reach():
		var offset = enemy.p-player
		if offset.length()>stats[0] or (offset.length()>.1 and swing_dir.dot(offset.normalized())<cos(stats[4])): continue
		if clear_line(player,enemy.p): targets.append(enemy)
	targets.sort_custom(func(a,b):return player.distance_squared_to(a.p)<player.distance_squared_to(b.p))
	for i in mini(targets.size(),3 if swing_key in ["Bat","Spade","Saber"] else 2 if swing_key in ["Crowbar","Pipe","Machete","Sledge","Baton"] else 1):
		var e = targets[i]
		var push = player.direction_to(e.p)
		skills.award(self,3,1,null,3 if swing_key=="Fists" else 2 if swing_key in ["Bat","Hammer","Pipe"] else 1 if swing_key in ["Crowbar","Spade"] else 0)
		skills.follow_through(self,null,e,player,false)
		distress.hit(e)
		if swing_key=="Knife" and traverse.behind(self,e):
			e.hp=0
			notice="ลอบสังหาร"
			notice_time=1.3
		else: e.hp -= instincts.punch(self,stats[1],null,e.has("faction"))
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
	var spare=""
	if not driving and selected not in ["Rifle","Shotgun","SMG","DMR"] and (selected in ["Pistol","Revolver","Knife","Fists","Hammer","Machete"]):
		for k in ["Rifle","Shotgun","SMG","DMR"]:
			if k in owned and k in holsters:
				spare=k
				break
	for k in ["Rifle","Shotgun","SMG","DMR"]:
		if k in holsters:
			holsters[k].visible=k==spare or k==key
			if k==spare: loadout.carrier(hero,holsters[k])
	if key==last_slung:
		if key in holsters: loadout.carrier(hero,holsters[key])
		return
	if last_slung!=spare and holsters.has(last_slung): holsters[last_slung].visible = false
	last_slung = key
	if holsters.has(key):
		holsters[key].visible = true
		loadout.carrier(hero,holsters[key])

func rummage():
	motion.reset_ankles(hero)
	var dir = player.direction_to(searching)
	hero.rotation.y = atan2(-dir.x,-dir.y)
	var high = caches[searching].height>1.
	var phase = elapsed*9.7*scavenging.RATE[scavenging.mode]
	var crouch = (.64 if high else 1.)*smoothstep(0,.24,elapsed)
	hero.position.y = -(.263+.012*sin(phase))*crouch
	hero.get_node("Head").rotation.x = (-.41+.055*sin(phase*.65))*crouch
	for j in 2:
		var leg = hero.get_child(j)
		leg.rotation.x = (.846 if j==0 else .69)*crouch
		leg.get_child(1).rotation.x = -1.61*crouch
		var s = j*2-1
		var h = sin(phase+j*PI)
		var reach = clampf(player.distance_to(searching)-.37,.44,.65)
		var height = (1.23 if high else 1.02)+.067*cos(phase+j*PI)
		bend_arm(hero,j,Vector3(s*.331,1.136,-.222),Vector3(s*(.164-.055*h),height,-reach-.081*h))

func setup_blades():
	for k in CLOSE:
		if k=="Fists": continue
		var t = Node3D.new()
		hero.add_child(t)
		t.visible = false
		hand_models[k] = t
		var length = {"Baton":.65,"Sledge":.97,"Cleaver":.41,"Saber":.88,"Knife":.31,"Bat":.94,"Crowbar":.73,"Axe":.84,"Machete":.58,"Spade":1.09,"Hammer":.42,"Pipe":.87}[k]
		if k not in ["Machete","Knife","Cleaver","Saber"]:
			var shaft = armory.tube(self,t,Vector3(0,0,-length*.44),.026 if k!="Bat" else .051,length+.14,"606b70" if k=="Pipe" else "895034" if k!="Crowbar" else "a33e28")
			shaft.mesh.bottom_radius = .028
		for j in 6:
			drum(t,Vector3(0,0,.096-j*.041),.041,.037,"2b2926" if j%2 else "423d37").rotation.x = PI/2
		match k:
			"Sledge":
				block(t,Vector3(0,0,-.93),Vector3(.36,.15,.16),"4d5961")
				block(t,Vector3(0,0,-.93),Vector3(.09,.16,.17),"ce913e")
			"Baton":
				block(t,Vector3(.09,0,-.19),Vector3(.2,.046,.05),"303e42")
			"Saber","Cleaver":
				block(t,Vector3(0,0,-.12),Vector3(.19,.048,.04),"c99745")
				block(t,Vector3(0,0,-.1-length*.5),Vector3(.14 if k=="Cleaver" else .06,.023,length),"d6e4ec")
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
		infected.pose(self,body,0.,0.,false)

func bend_arm(body,side,elbow,hand):
	var limbs = body.get_meta("limbs")
	var shape = body.get_meta("shape")
	var shoulder = shoulder_at(body,side)
	for j in 2:
		var a = shoulder if j==0 else elbow
		var b = elbow if j==0 else hand
		var part = limbs[side*3+j]
		part.position = (a+b)/2
		part.basis = Basis(Quaternion(Vector3.BACK,a.direction_to(b)))*Basis.from_scale(Vector3((.113 if j==0 else .097)*lerpf(1.,shape[5],.78),(.118 if j==0 else .101)*lerpf(1.,shape[5],.78),a.distance_to(b)+.094))
	limbs[side*3+2].position = hand
	limbs[side*3+2].rotation = Vector3.ZERO

func combat_pose(body,raised,dt):
	var gun = body.get_node("Gun")
	gun.visible = raised
	if body.has_node("Slung"):
		body.get_node("Slung").visible = not raised
		loadout.carrier(body,body.get_node("Slung"))
	var offset = body.get_meta("offset")
	var head = body.get_node("Head")
	var torso = body.get_node("Coat")
	var glance = .21*sin(breath*1.29+offset)*(1.-body.get_meta("moving",0.))
	head.rotation = Vector3(.062+.023*sin(breath*2+offset)+.28*torso.rotation.x,glance+.16*torso.rotation.y,-.18*torso.rotation.z) if not raised else Vector3(-.08,-.05,.094)
	if body==hero: sling_weapon()
	if raised:
		loadout.hands(self,body)
		return
	var walk_amount = cos(body.get_meta("gait",0.0)+.24)*body.get_meta("moving",0.0)
	var run = body.get_meta("run",0.)
	var direction = body.get_meta("walk_dir",Vector2.UP)
	walk_amount *= direction.y
	for i in 2:
		var side = i*2-1
		var sway = side*walk_amount*(.153 if body==hero and senses.quiet else .208+.043*run)
		var h = .017*sin(breath*2.65+side*.5)+(.088 if body==hero and senses.quiet else .0)
		var shape = body.get_meta("shape")
		var center = body.get_node("Coat").transform
		var spread = maxf(.224*shape[1],.186*shape[2]+.049)
		var elbow = center*Vector3(side*spread,1.066+h+run*.05+absf(sway)*.24,.044+sway*.60+run*.081)
		var wrist = center*Vector3(side*(.194*shape[3]+.048),.805+h+abs(sway)*.296+body.get_meta("moving",0.0)*.064+run*.255,-.087+sway-.175*run)
		bend_arm(body,i,elbow,wrist)
		body.get_meta("limbs")[i*3+2].rotation = Vector3(.17-sway,-side*.95,-side*.08)

func animate_player(dt,speed):
	breath += dt
	motion.window = maxf(0.,motion.window-dt)
	for impact in dust_hits.duplicate():
		impact[1] -= dt
		if impact[1]<=0: dust_hits.erase(impact)
	if swing_time<=0 or driving:
		hand_models["Hammer"].visible = false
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
		activities.pose(self)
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
	return body.get_node("Coat").transform*Vector3((side*2-1)*.201*body.get_meta("shape")[1],1.362,-.006)

func contact_phase():
	if swing_key in ["Knife","Fists"]: return .38
	if swing_key in ["Axe","Spade"]: return .49
	return .45

# Keep the hands on the same rigid handle. The chest leads the blade,
# the planted leg flexes under load, then the arms trail the recovery.
func strike_pose(t):
	var ambush=swing_key=="Knife" and senses.quiet
	var thrust = swing_key in ["Fists","Knife"]
	var overhead = swing_key in ["Axe","Hammer","Sledge"]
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
	if ambush: lean+=.17*weight
	var coat = hero.get_node("Coat")
	if motion.chain==2: lean += .069*push
	coat.rotation = Vector3(-lean,twist,(.054 if reverse else -.04)*weight)
	# Rotate the jacket around the pelvis, not the feet.
	var pivot = Vector3(0,.93,0)
	coat.position = pivot-coat.basis*pivot
	var head = hero.get_node("Head")
	head.position = coat.transform*Vector3(0,1.624,-.052)
	head.rotation = Vector3(.06-lean,.20*twist,-.04*weight)
	hero.position.y = traverse.elevation(self)+(.084 if current_room!=null else .019)-hero.scale.y*(.064*weight+.044*push)
	motion.brace(hero,weight,push,reverse)
	var rest = grip[0]
	var hand = Vector3(.35,1.37,-.235)
	var angle = Vector3(.17,-.36,.0)
	if thrust:
		hand = hand.lerp(Vector3(.067,1.54 if ambush else 1.36 if swing_key=="Fists" else 1.19,-.78),push)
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
		tool.basis = Basis.from_euler(grip[1]).slerp(Basis.from_euler(angle),weight)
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
		if camera.is_position_behind(hit[0]): continue
		var at = camera.unproject_position(hit[0])
		var fade = hit[1]/.22
		for j in 9:
			var v = Vector2.from_angle(j*2.4)*(.61+.19*(j%3))
			var q = at+v*(9+(1-fade)*32)
			hud.draw_line(q,q+v*10*fade,Color(.62,.075,.05,fade),2.8,true)

var botany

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
var district_art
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

func roll_profiles():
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
	tailor.cast.assign(people,run_seed,legacy_cast)
	return rng

func roll_locations(rng):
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
	return maxf(1.,stats[3]*(.8 if "Gloves" in worn else 1.)*(.7 if talent(2) else 1.0)*(1.-.06*rank_of(xp[3])))

func reload_seconds():
	return [1.1,1.6,1.85,2.1,1.45,2.35][gun_index()]*(.7 if talent(4) else 1.0)*(.8 if skills.unlocked(self,0) else 1.)

func pace(g):
	return (1.12 if g.get("order","")=="scout" and bonds.role(g.bio)==5 else 1.)*instincts.pace(g.bio)*(1.22 if g.bio.perk==1 else 1.0)*(1.+.02*rank_of(g.life.run))*(1.+.02*skills.effect(2,0,g))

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
		if city.within(player,n): name_text = city.NAMES[n]+" • "+(city.THEMES[n] if city.regional else city.avenues.THEMES[n])
	if current_room in city.levels:
		name_text = ("บ้านติดเชื้อ • " if city.levels[current_room].root in tenure.nests else "")+city.title(current_room)
		var level = city.levels[current_room]
		for dir in [-1,1]:
			var at = current_room+Vector2(dir*(level.x-1),level.z-2)
			if city.stairways.has(at):
				if not camera.is_position_behind(pos(at,1.48)): label_at(camera.unproject_position(pos(at,1.48))-Vector2(22,4),"ขึ้น" if dir>0 else "ลง",18,color)
	elif current_room in outskirts.active: name_text="บ้านติดเชื้อ • รังอยู่ใกล้ประตู"
	elif tenure.focus!=null and city.target==null:
		name_text = shelters[tenure.focus]+" • %d ม."%roundi(player.distance_to(tenure.focus))
	elif city.target!=null:
		name_text = "%s  •  %d ม."%[city.title(city.target).split("  •")[0],roundi(player.distance_to(city.target))]
	if rescue.active()!=null and city.target==rescue.goal(self,rescue.active()):
		var g = rescue.survivor(self)
		var mark = Rect2(hud.size.x*.5-160,146,320,43)
		hud.draw_rect(mark,Color("0c2027ed"))
		hud.draw_rect(Rect2(mark.position+Vector2(0,40),Vector2(320*clampf(g.hp/skills.max_hp(self,g),0,1),3)),Color("76dfc1"))
		hud.draw_string(ui_font,mark.position+Vector2(0,27),rescue.objective(self,g),HORIZONTAL_ALIGNMENT_CENTER,320,18,Color("ffcf86"))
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
var quality = 1 if OS.has_feature("android") else 2
var options_delay = 0.
var climate=preload("res://climate76.gd").new()
var rain = 0.0
const DETAIL = ["ประหยัดพลังงาน","กลาง","สูง","สูงสุด"]
const OPTIONS = "user://visual.cfg"

func graphics_button():
	return Rect2(hud.size*.5+Vector2(-200,198),Vector2(400,65))

func torch_button():
	return Rect2(hud.size.x-138,278,114,54)

func setup_weather():
	glass.emission_enabled = true
	glass.emission = Color("ffad56")
	glass.albedo_color = Color("1a3132")
	glass.roughness = .18
	hero.add_child(torch)
	torch.position = Vector3(.17,1.438,-.32)
	torch.rotation.x = -.24
	torch.spot_range = 15.5
	torch.spot_attenuation = .49
	torch.spot_angle = 34
	torch.spot_angle_attenuation = .73
	torch.light_color = Color("ffe6bf")
	grade.shader = preload("res://weather.gdshader")
	add_child(atmosphere)
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.material = grade
	var config = ConfigFile.new()
	if auto_save and config.load(OPTIONS)==OK:
		quality = clampi(int(config.get_value("display","detail",quality)),0,3)
		lamp_on = config.get_value("display","lamp",true)==true
	apply_detail()

const FPS_LIMITS=[24,30,40,60]
func apply_detail(mobile=OS.has_feature("android")):
	if mobile:
		Engine.max_fps=FPS_LIMITS[quality]
		Engine.physics_ticks_per_second=30 if quality<2 else 60
		get_viewport().scaling_3d_scale=[.70,.82,.90,1.][quality]
		atmosphere.visible=quality>0
	if shoulder: camera.far=[40.,54.,68.,82.][quality]
	sun.shadow_enabled=quality>=2
	sun.directional_shadow_max_distance = [12.,24.,34.,46.][quality]
	torch.shadow_enabled = false
	apply_light()
	hud.queue_redraw()

func store_options():
	options_delay = 0.
	if not auto_save: return
	var cfg = ConfigFile.new()
	cfg.load(OPTIONS)
	cfg.set_value("display","detail",quality)
	cfg.set_value("display","lamp",lamp_on)
	cfg.save(OPTIONS)

func cycle_detail():
	quality = (quality+1)%DETAIL.size()
	apply_detail()
	options_delay = .55

func toggle_lamp():
	lamp_on = not lamp_on
	mixer.play(self,"grab",player,-14.,4.,1.65 if lamp_on else 1.24)
	apply_light()
	store_options()
	hud.queue_redraw()

func update_weather(daylight):
	if not torch.is_inside_tree(): return
	climate.sample(self)
	var phase=climate.phase
	var fog=climate.fog
	var flash=climate.flash
	camera.environment.fog_density=.014+fog*.029
	sun.shadow_opacity *= 1.-rain*.48
	camera.environment.ambient_light_energy += .035*rain+.14*flash
	sun.light_energy *= 1.-rain*.63
	camera.environment.ambient_light_color = camera.environment.ambient_light_color.lerp(Color("97aabe"),rain*.66)
	glass.emission_energy_multiplier = .0 if daylight>.9 else .67*(1.-daylight)
	torch.visible = lamp_on and not driving
	torch.light_energy = .75+(1.-daylight)*8.3+rain*1.45
	var strength = (.22+.88*(1.-daylight)) if torch.visible else 0.
	var axis = Vector2.UP.rotated(-hero.rotation.y)
	var reach = 13.
	if strength>0.:
		for step in range(2,27):
			var pt = player+axis*step*.5
			if not clear_at(pt) or inside_car(pt,.02):
				reach = maxf(1.,step*.5)
				break
	var cone = Vector4(player.x,player.y,axis.x*reach,axis.y*reach)
	torch.spot_range = clampf(reach+1.6,3.,15.)
	lamp.light_energy += strength*.76*(1.-daylight)
	var water = climate.wet
	var wet = water if quality>0 else 0.
	fleet.illuminate(self,maxf(1.-daylight,.53*rain),wet)
	var drops = rain if quality>=2 else 0.
	for mat in road_surfaces:
		mat.set_shader_parameter("torch_cone",cone)
		mat.set_shader_parameter("torch_power",strength)
		mat.set_shader_parameter("rain",wet)
		mat.set_shader_parameter("drops",drops)
		mat.set_shader_parameter("beam",fleet.beam)
		mat.set_shader_parameter("headlights",fleet.strength)
	asphalt.set_shader_parameter("torch_cone",cone)
	asphalt.set_shader_parameter("torch_power",strength)
	asphalt.set_shader_parameter("beam",fleet.beam)
	asphalt.set_shader_parameter("headlights",fleet.strength)
	asphalt.set_shader_parameter("drops",drops)
	asphalt.set_shader_parameter("rain",wet)
	grade.set_shader_parameter("rain",rain*[0.,.35,.75,1.][quality])
	grade.set_shader_parameter("wind",sin(phase*.29)*.14+.13+climate.storm*.39)
	grade.set_shader_parameter("flash",flash)
	grade.set_shader_parameter("mist",fog*[0.,.42,.72,1.][quality])
	grade.set_shader_parameter("shelter",1. if room_at(player)!=null else 0.)
	grade.set_shader_parameter("wound",1.-smoothstep(12.,40.,hp))
	grade.set_shader_parameter("dusk",1.-smoothstep(3.,26.,absf(clock-175.)))

# Each run is an interior partition between two rooms. The last value is
# the centre of a walkable doorway, measured along that wall.
var interior_walls = []

func partitions(i):
	var site = SITES[i]
	i=rooms.style(i)
	var f = forts[site]
	f.doors = []
	f.dividers = []
	f.runs77=[]
	var paint = ["635344","9ca99f","69645c","52605b","987446","516e79"][i]
	var span = [2,3,2,3,2,2][i]
	f.width = span
	f.layout=range(6)
	var edge=rooms.extents(i)
	# Full wall runs leave doorways at the centre and the ends of the hall.
	for run in [[-span,-2,-span,2,0],[span,-2,span,2,0],[-edge,2,edge,2,0],[-edge,-2,maxi(edge,6),-2,-1],[-edge,-2,-edge,2,0],[edge,-2,edge,2,0],[-2,-5,2,-5,null],[-2,-5,-2,-2,null],[2,-5,2,-2,-3],[2,-6,6,-6,null],[6,-6,6,-2,-4],[2,-6,2,-5,null]]:
		var start = Vector2(run[0],run[1])
		var end = Vector2(run[2],run[3])
		var axis = start.direction_to(end)
		var turn = Vector3(0,-axis.angle(),0)
		f.runs77.append([start,end,turn])
		var top = Node3D.new()
		add_child(top)
		var door = Vector2.ZERO
		var wide=run[4]==0
		var shift=axis*(.5 if axis.x==0 else -.5) if wide else Vector2.ZERO
		if run[4]!=null:
			door = Vector2(start.x,run[4]) if axis.x==0 else Vector2(run[4],start.y)
			f.doors.append(site+door)
			if wide: f.doors.append(site+door+shift*2)
		if run[4]!=null:
			for cell in ([site+door,site+door+shift*2] if wide else [site+door]):
				openings.add(self,cell,false)
				var entry=openings.entries[cell]
				entry.node.get_parent().rotation.y=turn.y
				entry.vertical=axis.x==0
				entry.hinge=1 if cell==site+door and shift.dot(axis)<0. or cell!=site+door and shift.dot(axis)>0. else -1
				entry.node.get_parent().scale.x=.71
		if run[1]==2: f.front=top
		interior_walls.append([site+start,top,site+end,site])
		for j in int(start.distance_to(end))+1:
			var p = site+start+axis*j
			if (run[4]!=null and p.distance_to(site+door+shift)<.95): continue
			grid.set_point_solid(Vector2i(p))
			f.dividers.append(p)
			# End panels meet flush at the corner, with a continuous post over the joint.
			var terminal=j==0 or p==site+end
			var center=p+axis*(.19 if j==0 else -.19) if terminal else p
			var size=.635 if terminal else 1.012
			prop(pos(center,.234),Vector3(size,.43,.26),"433f38",turn)
			var face=block(top,pos(center,1.176),Vector3(size,1.59,.215),paint)
			face.rotation=turn
			for h in [-.647,.698]:
				block(face,Vector3(0,h,0),Vector3(size,.078,.231),"383c37")
			if terminal:
				block(top,pos(p,1.168),Vector3(.28,1.625,.28),"604e3e")
			elif j%3==1:
				for side in [-1,1]:
					block(face,Vector3(0,.053,.11*side),Vector3(.72,.49,.036),"283e41")
					for h in [-.189,.31]:
						block(face,Vector3(0,h,.118*side),Vector3(.78,.044,.08),"bca77b")
					for x in [-.37,0.,.37]:
						block(face,Vector3(x,.06,.124*side),Vector3(.036,.5,.049),"bca77b")
		if run[4]==null: continue
		door+=shift
		var lintel = block(top,pos(site+door,2.006),Vector3(2.248 if wide else 1.248,.161,.29),"b08a57")
		lintel.rotation = turn
		for side in [-1,1]:
			block(lintel,Vector3((1.042 if wide else .542)*side,-.981,0),Vector3(.092,1.996,.243),"846849")
			block(lintel,Vector3((1.042 if wide else .542)*side,-.54,0),Vector3(.105,.129,.25),"e5ac55")
		prop(pos(site+door,.072),Vector3(2.01 if wide else 1.01,.026,.479),"b9a16b",turn)
