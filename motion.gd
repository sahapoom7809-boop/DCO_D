extends RefCounted

# Hip-relative two link gait. The boot stays low during stance and folds
# back during recovery. The opposite side carries more weight when hurt.
func walk(w,body,dt,speed):
	var player = w.hero==body
	var hurt = body.get_meta("injury",0.) if not player else 1.-smoothstep(16.,46.,w.hp)
	var fatigue = 1.-smoothstep(6.,28.,w.energy) if player else 0.
	var stealth = player and w.senses.quiet
	var pace = minf(1.,speed*2.1) if stealth else speed
	var run = 0. if stealth else smoothstep(.58,.96,speed)*(1.-.72*fatigue)
	var cadence = lerpf(8.6,13.9,run)*(1.-.12*hurt)
	var phase = body.get_meta("gait",0.)
	phase = fposmod(phase+dt*cadence*smoothstep(0.,.45,pace)*(1.-.24*hurt*maxf(0.,sin(phase))),TAU)
	body.set_meta("moving",pace)
	body.set_meta("gait",phase)
	var low = .156 if stealth else .0
	var limp = maxf(0.,sin(phase))*hurt*pace
	var drop = low+(.035+.034*run)*cos(phase)*cos(phase)*pace+.077*limp+.022*fatigue
	body.position.y = -drop
	var puff = sin(w.breath*(2.4+2.9*fatigue)+body.get_meta("offset"))
	var lean = .035*pace+.153*run+.91*low+.152*fatigue+.075*hurt
	var coat = body.get_node("Coat")
	coat.rotation = Vector3(-lean+.018*puff*(1.+fatigue),-.151*sin(phase)*pace,.048*cos(phase)*pace+.104*limp)
	var pivot = Vector3(0,.921,0)
	coat.position = pivot-coat.basis*pivot+Vector3.UP*puff*(.006+fatigue*.016)
	body.get_node("Head").position = coat.transform*Vector3(0,1.624,-.052)
	for i in 2:
		var hip = body.get_child(i)
		var step = phase+i*PI
		var span = (.288+.103*run-.43*low)*pace
		if i==1: span *= 1.-.49*hurt
		var lift = pow(maxf(0.,cos(step)),1.55)*pace*(.115+.183*run-.32*low)
		var z = -span*sin(step)+lift*.37
		var y = .873-drop-lift
		var flex = acos(clampf(sqrt(y*y+z*z)/.879,0.,1.))
		hip.rotation.x = atan2(-z,y)+flex
		hip.get_child(1).rotation.x = -2.*flex
	# Keep the contact shadow on the floor rather than under it.
	body.get_node("Contact").position.y = .071+drop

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
