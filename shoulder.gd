extends RefCounted

var low={}
var yaw=.51
var tilt=.17
var finger=-1
var last=Vector2.ZERO
var distance=0.
var in_vehicle=false
var side=1.
var offset=1.

func reset():
	finger=-1
	distance=0.

func turn(delta):
	yaw=wrapf(yaw-delta.x*.006,-PI,PI)
	tilt=clampf(tilt+delta.y*.0024,-.09,.58)

func handle(w,e):
	if e is InputEventScreenTouch and e.pressed and finger<0:
		if e.position.x>w.hud.size.x*.5 and w.field_touch(e.position):
			finger=e.index
			last=e.position
			return true
	if e is InputEventScreenDrag:
		if e.index==finger:
			turn(e.position-last)
			last=e.position
			return true
		if w.fingers.has(e.index) and not w.fingers[e.index].left:
			turn(e.position-w.fingers[e.index].at)
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		turn(e.relative)
		return true
	return false

func step(w,dt):
	offset=move_toward(offset,side,dt*7.)
	if w.driving!=in_vehicle:
		in_vehicle=w.driving
		reset()
		yaw=w.truck.rotation.y
	if w.driving and finger<0 and w.velocity.length_squared()>.04:
		yaw=lerp_angle(yaw,w.truck.rotation.y,1.-exp(-dt*6.))
	yaw+=dt*2.35*(int(Input.is_key_pressed(KEY_LEFT))-int(Input.is_key_pressed(KEY_RIGHT)))

func blocked(w,p,height):
	var cell=Vector2i(p.round())
	if not w.grid.region.has_point(cell): return true
	if w.grid.is_point_solid(cell) and height<low.get(cell,INF)+.12: return true
	if w.openings.blocks_camera(w,p,height): return true
	return w.homes.hits(p,.11) or w.terrain.hits(p,.11) or (not w.driving and w.inside_car(p,.11))

func place(w):
	var cam=w.camera
	if cam.projection!=Camera3D.PROJECTION_PERSPECTIVE:
		cam.projection=Camera3D.PROJECTION_PERSPECTIVE
		cam.near=.055
		cam.fov=61.
		cam.far=[40.,54.,68.,82.][w.quality]
		if w.driving: yaw=w.truck.rotation.y
	var rear=Vector2(sin(yaw),cos(yaw))
	var right=Vector2(rear.y,-rear.x)
	var angle=clampf(tilt+.13,.21,.56) if w.driving else tilt
	var span=clampf(w.zoom, .78,1.45)*(5.6 if w.driving else 3.)
	var lateral=0. if w.driving else offset*.57
	var boom=rear*span*cos(angle)+right*lateral
	# Sweep from the spine out, retract immediately and ease back out.
	var samples=ceili(boom.length()/.16)
	var limit=span
	var margin=boom.normalized().orthogonal()*.12
	for i in range(1,samples+1):
		var t=float(i)/samples
		var sample=w.player+boom*t
		var eye=(1.62 if w.driving else 1.49)+span*t*sin(angle)
		if blocked(w,sample,eye) or blocked(w,sample-margin,eye) or blocked(w,sample+margin,eye):
			limit=maxf(.12,span*(i-1.)/samples-.12)
			break
	if distance<=0. or distance>limit: distance=limit
	else: distance=move_toward(distance,limit,6.*w.get_physics_process_delta_time())
	var height=1.62 if w.driving else 1.49
	var close=clampf(1.35-distance,0.,1.)
	var lift=close*(2.55 if w.driving else .85)
	if w.driving: lift=maxf(lift,clampf(3.6-distance,0.,2.65))
	var p=w.player+boom*(distance/span)
	var ceiling=8.
	if not w.driving:
		var room=w.room_at(p)
		if w.current_room!=null or room!=null: ceiling=2.94
		if room!=w.room_at(w.player): ceiling=1.93
		for site in w.forts:
			var d=(p-site)
			if absf(d.x)<8. and d.y> -6.8 and d.y<3.1:
				ceiling=2.9
				break
	var y=minf(ceiling,height+distance*sin(angle)+lift+w.kick*.48)
	var pitch=atan2(y-height,maxf(.61,distance*cos(angle)))
	cam.position=w.pos(p,y+w.facilities.height(w))
	cam.rotation=Vector3(-pitch,yaw,0.)

func overhead(w):
	var cam=w.camera
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation=Vector3(deg_to_rad(-46),w.YAW,0.)
	cam.near=.05
	cam.far=85.
