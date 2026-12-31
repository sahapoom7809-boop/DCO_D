extends RefCounted

# Each body keeps its own reach, cadence and lead foot. Pursuit still
# depends entirely on sight and sound. Losing sight cancels a sprint.
func assign(e,kind):
	e.strain=kind
	e.body.set_meta("strain",kind)
	e.body.set_meta("gait",e.body.get_meta("offset"))
	e.surge=0.
	e.footfall=0.

func speed(e,seen,dt):
	var wound=e.hp<=1
	if not seen: e.surge=0.
	elif e.strain==2 and not wound: e.surge=fmod(e.surge+dt,4.8)
	if e.get("rush",false): return 2.12
	if not seen: return 1.39 if not wound else 1.11
	if wound: return 1.31
	if e.strain==1: return 1.61
	if e.strain==2:
		return 1.68+.94*smoothstep(.31,.62,e.surge)*(1.-smoothstep(1.74,2.21,e.surge))
	return 1.85

func pose(w,b,dt,meters,striking):
	var k=b.get_meta("strain",0)
	var hurt=b.get_meta("wounded",false)
	var limp=1. if hurt else .61 if k==1 else .05
	var quick=clampf((meters/maxf(.001,dt)-1.9)*1.45,0.,1.)
	var pace=clampf(meters/maxf(.001,dt)/1.34,0.,1.)
	var length_m=(1.08+.28*quick-.19*limp)*b.scale.y
	var phase=fposmod(b.get_meta("gait",0.)+TAU*meters/length_m,TAU)
	var t=w.breath*2.64+b.get_meta("offset")
	var side=1 if b.get_meta("offset")<PI else -1
	var sway=sin(phase)*pace
	var sag=.065+.064*limp*maxf(0.,sway*side)+.022*pace*cos(phase*2.)
	var lunge=.5+.5*cos(t*3.16) if striking else 0.
	b.set_meta("gait",phase)
	b.set_meta("moving",pace)
	b.rotation.x=0.
	b.position.y=.041-sag*b.scale.y
	var coat=b.get_node("Coat")
	var slump=[.195,.342,.131][k]+.124*limp+.083*quick+.113*lunge
	coat.rotation=Vector3(-slump+.027*sin(t),-.177*sway+.079*sin(t*.46),side*.09*limp+.048*sway)
	var hips=Vector3(0,.907,0)
	coat.position=hips-coat.basis*hips
	var face=b.get_node("Head")
	face.position=coat.transform*Vector3(0,1.624,-.052)
	face.rotation=Vector3(-.48*slump+.076*sin(t*1.18),.117*cos(t*.72)-.135*sway,side*.131+.063*cos(t))
	var shadow=b.get_node("Contact")
	shadow.rotation.x=0.
	shadow.position.y=(.061-b.position.y)/b.scale.y
	for j in 2:
		var sign_x=j*2-1
		var a=phase+j*PI
		var drag=limp if sign_x==side else 0.
		var lift=maxf(0.,sin(a))*pace*(1.-.85*drag)
		var advance=cos(a)*length_m*.19*pace*(1.-.38*drag)
		var sole=Vector3(sign_x*(.146+.028*limp),.122+sag+lift*(.127+.051*quick),advance+.044*drag)
		w.motion.stance(b,j,sole,-.19*lift,-sign_x*(.09+.143*drag),sign_x*.185)
		var high=1. if sign_x==side else .28
		var grab=clampf(.19*high+.15*quick+.61*lunge+.058*sin(t+sign_x),0.,1.)
		var wrist=coat.transform*Vector3(sign_x*(.199+.044*cos(t+sign_x)),.883+.536*grab+.094*high,-.242-.437*grab-.087*sign_x*sway)
		w.loadout.grip(w,b,j,wrist)

func advance(w,e,dt,meters,attack):
	e.body.set_meta("wounded",e.hp<=1)
	pose(w,e.body,dt,meters,attack)
	e.footfall+=meters
	if e.footfall>.58:
		e.footfall-=.58
		if w.player.distance_squared_to(e.p)<43.:
			w.mixer.play(w,w.mixer.surface(w,e.p)+str(w.mixer.rng.randi_range(0,2)),e.p,-14.,7.,.67,3)
