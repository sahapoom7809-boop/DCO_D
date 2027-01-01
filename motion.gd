extends RefCounted

# Distances correspond to the knee offset and boot pivot in tailor. The
# foot is solved relative to the pelvis and counter-rotates at the ankle.
const THIGH = .413756
const SHIN = .35
const SOLE = .116

func stance(body,i,target,pitch,yaw,roll):
	var hip = body.get_child(i)
	var knee = hip.get_child(1)
	var ankle = knee.get_child(1)
	var dir = target-hip.position
	var length = clampf(dir.length(),.112,THIGH+SHIN-.0001)
	var along = (THIGH*THIGH+length*length-SHIN*SHIN)/(2.*length)
	var bend = sqrt(maxf(0.,THIGH*THIGH-along*along))
	var axis = dir.normalized()
	var pole = Vector3(roll,0,-1).slide(axis).normalized()
	var joint = axis*along+pole*bend
	hip.basis = Basis(Quaternion(Vector3(0,-.413,-.025).normalized(),joint.normalized()))
	var calf = Basis(Quaternion(Vector3.DOWN,(axis*length-joint).normalized()))
	knee.basis = hip.basis.transposed()*calf
	ankle.basis = calf.transposed()*Basis.from_euler(Vector3(pitch,yaw,0))

func reset_ankles(body):
	for i in 2:
		var hip = body.get_child(i)
		hip.rotation = Vector3(0,-(i*2-1)*.091,(i*2-1)*.047)
		hip.get_child(1).get_child(1).rotation = Vector3.ZERO

# Advance one phase per full stride in local metres. The stance segment
# travels backwards at ground speed, then the toes roll into recovery.
func walk(w,body,dt,speed):
	var player = w.hero==body
	var hurt = body.get_meta("injury",0.) if not player else 1.-smoothstep(16.,46.,w.hp)
	var fatigue = 1.-smoothstep(6.,28.,w.energy) if player else 0.
	var stealth = player and w.senses.quiet
	var scale_y = body.scale.y
	var actual = body.get_meta("travel_delta",Vector2.ZERO)
	if player: body.set_meta("travel_delta",Vector2.ZERO)
	else:
		var now = Vector2(body.position.x,body.position.z)
		actual = now-body.get_meta("travel_origin",now)
		body.set_meta("travel_origin",now)
	var distance = actual.length()
	if distance>maxf(.6,dt*8.) or dt<=0.: distance = 0.
	var moving = speed>.01 and (distance>.0001 or dt<=0.)
	var mps = distance/dt if dt>0. and distance>.0001 else speed*3.65
	if not moving: mps = 0.
	var pace = clampf(mps/1.82,0.,1.)
	var run = 0. if stealth else smoothstep(1.92,4.45,mps)*(1.-.56*fatigue)
	var phase = body.get_meta("gait",0.)
	var stride_length = lerpf(1.38,2.84,run)*(1.-.18*hurt)*(.78 if stealth else 1.)
	var ground = lerpf(.45,.226,run)
	if moving:
		var travelled = distance if distance>0. else mps*dt
		phase = fposmod(phase+TAU*minf(1.93*dt,travelled/(scale_y*stride_length)),TAU)
	var dir = body.get_meta("walk_dir",Vector2.UP)
	if distance>.0001: dir = actual.rotated(body.rotation.y).normalized()
	elif moving: dir = body.get_meta("walk_dir",Vector2.UP)
	body.set_meta("walk_dir",dir)
	body.set_meta("moving",pace)
	body.set_meta("gait",phase)
	body.set_meta("run",run)
	var low = .245 if stealth else .0
	var limp = maxf(0.,sin(phase))*hurt*pace
	var beat = cos(phase*2.-ground*TAU)
	var drop = low+(.058+.021*beat)*pace+.059*limp+.027*fatigue
	var floor_h = .035
	if player and w.current_room!=null: floor_h = .103
	if player and w.camp!=w.HOME:
		var rel=(w.player-w.gate(w.camp)).abs()
		if absf(rel.x-3.)<1.12 and rel.y<1.5:
			floor_h+=.29+clampf((1.32-rel.y)*.61,0.,.49)
	body.position.y = (floor_h-.012*scale_y)-drop*scale_y
	var puff = sin(w.breath*(2.4+2.9*fatigue)+body.get_meta("offset"))
	var lean = .035*pace+.106*run+.91*low+.152*fatigue+.075*hurt
	var coat = body.get_node("Coat")
	var sway = sin(phase)*pace
	var swing = cos(phase-ground*PI)*pace
	coat.rotation = Vector3(-lean+.016*puff*(1.+fatigue),-.119*sway*dir.y,.04*swing+.095*limp)
	var pivot = Vector3(0,.921,0)
	coat.position = pivot-coat.basis*pivot+Vector3(-.023*swing,puff*(.005+fatigue*.012),0)
	body.get_node("Head").position = coat.transform*Vector3(0,1.624,-.052)
	for i in 2:
		var side = i*2-1
		var t = fposmod(phase/TAU+i*.5,1.)
		var step = .5*ground-t
		var lift = 0.
		var pitch = 0.
		if t>ground:
			var u = (t-ground)/(1.-ground)
			step += smoothstep(0.,1.,u)
			lift = sin(u*PI)*(.096+.108*run-.22*low)*(1.+.32*cos(u*PI))
			pitch = -.39*sin(u*TAU)*(.44+.56*run)
		else:
			pitch = .124*(1.-smoothstep(.0,.19,t/ground))-.29*smoothstep(.68,1.,t/ground)
		var foot_dir = dir*step*stride_length*pace
		var width = side*(.038+body.get_child(i).position.x*side)
		var side_step = foot_dir.x
		# Offsetting the crossing foot prevents boot overlap when strafing.
		var z = foot_dir.y+.088*side*dir.x*pace
		if width*side_step<0.: side_step *= .65
		var rock = pitch*pace
		var height = SOLE+lift*pace+maxf(.078*sin(rock),-.192*sin(rock))+drop+.012
		stance(body,i,Vector3(width+side_step,height,z),rock,-side*.095,side*.14)
	body.get_node("Contact").position.y = (floor_h+.016-body.position.y)/scale_y

func brace(body,weight,push,opposite):
	for i in 2:
		var side = i*2-1
		var lead = side*(-1 if opposite else 1)
		var hip = body.get_child(i)
		var foot = hip.get_child(1).get_child(1)
		var from = hip.transform*hip.get_child(1).transform*foot.position
		var pivot = maxf(0.,lead)*push
		var target = Vector3(hip.position.x+side*.076,.114+.064*weight+.044*push+.037*pivot,lead*.18)
		stance(body,i,from.lerp(target,weight),-.18*pivot,.28*side+.29*push*lead,side*.12)

func soil(body,health,maximum):
	var injury = clampf(1.-float(health)/maximum,0.,1.)
	if is_equal_approx(body.get_meta("injury",-1.),injury): return
	body.set_meta("injury",injury)
	body.get_node("Coat").material_override.set_shader_parameter("injury",injury)
	body.get_node("Head").material_override.set_shader_parameter("injury",injury)

# Repeating the same attack in rhythm alternates the striking side.
var chain = 0
var window = 0.
var weapon = ""

func begin(kind,period):
	chain = (chain+1)%3 if window>0. and weapon==kind else 0
	weapon = kind
	window = period+.56

func reset():
	window = 0.
	chain = 0

func bonus_push():
	return 1.42 if chain==2 else 1.
