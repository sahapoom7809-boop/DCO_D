extends RefCounted

# Local, static detail layers. Each room shares one material and one draw
# call, and fades out of the visibility set with distance. Never consume
# gameplay random numbers or modify the navigation and loot grids.
const PAPER = "e6d9b8"
const INK = "2c383a"
const RED = "a64433"
const BRASS = "d09b43"
const STEEL = "849694"
const CLOTH = ["934a39","427268","405a73","976f42"]
var block_mesh = BoxMesh.new()
var rows = []
var count = 0
var areas = 0

func _init():
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .88
	block_mesh.material = mat

func part(x,y,z,a,b,c,color,angle=0.,tilt=0.):
	var basis = Basis.from_euler(Vector3(0,angle,tilt))*Basis.from_scale(Vector3(a,b,c))
	rows.append([Transform3D(basis,Vector3(x,y,z)),Color(color)])

func bake(w,p):
	var mesh = MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = block_mesh
	mesh.instance_count = rows.size()
	for j in rows.size():
		mesh.set_instance_transform(j,rows[j][0])
		mesh.set_instance_color(j,rows[j][1])
	var layer = MultiMeshInstance3D.new()
	layer.multimesh = mesh
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.position = w.pos(p)
	layer.visibility_range_end = 38.
	layer.visibility_range_end_margin = 4.
	w.add_child(layer)
	count += rows.size()
	areas += 1
	rows.clear()
	return layer

func runner(x,z,width,depth,h,tint):
	part(x,h,z,width,.012,depth,tint)
	for side in [-1,1]:
		part(x+side*(width*.5-.068),h+.008,z,.028,.009,depth-.1,PAPER)
		part(x,h+.008,z+side*(depth*.5-.068),width-.1,.009,.028,PAPER)
		for j in 4:
			part(x+(j-1.5)*.117,h+.009,z+side*depth*.33,.081,.011,.081,PAPER,.785)

func ledger(x,z,h,tint,angle):
	part(x,h,z,.33,.038,.24,tint,angle)
	part(x,h+.023,z,.31,.013,.215,PAPER,angle)
	part(x,h+.033,z,.018,.009,.216,INK,angle)
	for j in 3: part(x+.075,h+.034,z-.05+j*.042,.093,.007,.009,STEEL,angle)

func cork(x,z,tint,seed_id):
	part(x,1.91,z,1.62,1.01,.064,INK)
	part(x,1.91,z+.037,1.54,.93,.023,tint)
	for j in 5:
		var u = x+(j-2)*.256
		var h = 1.9+.17*sin(j*4+seed_id)
		part(u,h,z+.055,.242,.352,.012,PAPER,0,.1*cos(j))
		part(u,h+.032,z+.064,.174,.147,.01,CLOTH[(seed_id+j)%4])
		part(u,h+.138,z+.073,.032,.032,.015,RED)
		part(u,h-.092,z+.064,.131,.016,.01,INK)

func cross_mark(x,z,h,wall):
	part(x,h,z,.62,.14 if wall else .008,.04 if wall else .14,RED)
	part(x,h,z,.14,.62 if wall else .009,.04 if wall else .62,RED)

func interior(w,p,k,x,z,floor_id,n):
	var v = posmod(int(p.x*19+p.y*7)+floor_id+w.run_seed,4)
	var tint = CLOTH[v]
	var back = -z+.205
	var home = k<3 or k==7
	var accent = tint if home else w.city.TRIM[k]
	# Mullions, lintels and scarves above existing windows.
	for side in [-1,1]:
		var u = side*x*.45
		part(u,1.68,back+.052,.061,1.13,.064,PAPER)
		part(u,1.87,back+.057,2.08,.055,.066,PAPER)
		part(u,2.295,back+.057,2.37,.092,.1,INK)
		if home:
			for j in 5:
				var drop = 1.12+.12*cos(j+v)
				part(u+side*(.94-j*.079),2.28-drop*.5,back+.14+.036*(j%2),.096,drop,.064,tint)
		part(side*(x*.5+.48),.23,z-.17,x-1.,.119,.043,accent)
	if floor_id==0:
		runner(0,z-.68,1.39,.72,.106,accent)
		# External threshold, visible even with the roof on.
		for side in [-1,1]:
			part(side*.95,.343,z+.19,.125,.49,.06,w.city.avenues.COLORS[n%4])
	if home:
		var desk_x = (-1 if floor_id>0 else -2) if x>4 else -1
		ledger(desk_x+.23,2.11,.943,tint,.07)
		if floor_id==0:
			# Upper kitchen cabinets, pulls and a rail above the existing counter.
			var cabinet=1-x if x<=4 else 2-x
			for side in [-1,1]:
				part(cabinet+.255*side,1.99,.37,.5,.81,.45,"78583d")
				part(cabinet+.255*side,1.99,.61,.46,.74,.04,"a8815d")
				part(cabinet+.085*side,1.88,.65,.037,.23,.061,INK)
			part(cabinet,1.46,.38,.97,.044,.08,INK)
		else:
			for j in 4:
				part(-.8+.126*j,1.12,2.24,.095,.33,.22,CLOTH[(j+v)%4])
		# Mirror above sink and toiletries on the rim.
		part(x-1,1.62,back,.78,.91,.072,INK)
		part(x-1,1.62,back+.045,.704,.834,.026,"98b2b2")
		for j in 2:
			part(x-1.32+j*.12,1.17,1-z-.22,.081,.19,.069,tint if j else PAPER)
		runner(1.69,2,2.77,2.27,.128,tint)
		for j in 3:
			part(1-x,.765,1-z+.43+j*.089,1.14,.023,.045,tint if j!=1 else PAPER)
		var sx = 1 if x==4 and floor_id==0 and w.city.levels[p].height>1 else 3 if x>5 else 2
		part(sx-.045,.82,2.21,.41,.32,.52,CLOTH[(v+2)%4],.18,.2)
		if k==0:
			for j in 3:
				part(x*.45-.47+j*.3,1.24,back+.16,.217,.196,.2,"9d5939")
				for s in [-1,1]: part(x*.45-.47+j*.3+s*.046,1.4,back+.16,.084,.215,.08,"516943",0,s*.54)
		elif k==1:
			for j in 3:
				part(-x+.2,1.65,1-z+1.8+.44*j,.072,.48,.36,INK)
				part(-x+.24,1.65,1-z+1.8+.44*j,.022,.41,.3,CLOTH[(j+v)%4])
		elif k==2:
			for j in 4: part(2-x,.764,1-z+.58+j*.08,1.08,.024,.034,PAPER)
		else:
			for j in floor_id+1: part(.33*j-.33,2.16,back,.192,.39,.06,tint)
	match k:
		3:
			cork(0,back,"755644",v)
			ledger(-2,1.12,.94,INK,-.12)
			if floor_id==0:
				for j in 6: part(-5.8,1.42,-2.2+j*.086,.035,.23,.023,PAPER)
				part(-5,.746,-1.99,.68,.13,.35,PAPER)
				for j in 5: part(3+(j-2)*.28,.106,.42,.155,.015,.44,BRASS,.49)
			else:
				ledger(-4,-1.1,.94,RED,.09)
				for j in 3: part(4+j*.22,2.26,back,.15,.32,.06,BRASS)
		4:
			# Hose carts, couplings and a pair of striped parking bays.
			for s in [-1,1]:
				for j in 3:
					part(4*s,1.013,-j,.746,.082,.123,BRASS)
					part(4*s+.31,1.085,-j,.18,.09,.18,STEEL)
				for j in 6: part(s*3.16,.108,1.94+j*.413,.21,.017,.31,BRASS,.43*s)
				part(s*3.98,.102,4.27,1.89,.012,.096,PAPER)
		5:
			part(0,2.23,back,.91,.85,.067,PAPER)
			cross_mark(0,back+.049,2.23,true)
			for a in [-5,-2,2,5]:
				part(a,.78,-.77,.47,.06,.28,INK)
				part(a,.819,-.77,.393,.02,.219,PAPER)
				part(a,.835,-.81,.24,.016,.035,CLOTH[floor_id])
				part(a+.46,1.84,-1.826,.13,.085,.028,CLOTH[floor_id])
			for j in 6: part(0,.108,-2+j*.93,.105,.015,.68,CLOTH[floor_id])
			cross_mark(0,3.8,.11,false)
		6:
			for side in [-1,1]:
				for j in 4: part(side*2.48,.99,3-.23+j*.125,.118,.142,.104,CLOTH[j])
				for j in 6: part(side*2,.107,3.59+j*.14,.8,.014,.038,BRASS)
			for j in [-4,0,4]:
				part(j,2.31,back,1.33,.39,.058,accent)
				for a in 3: part(j-.41+a*.37,2.31,back+.041,.193,.16,.037,PAPER)
		8:
			for a in [-4,4]:
				for b in [-1,2]:
					for j in 2:
						part(a-.28+j*.18,1.057,b-.16,.104,.24,.104,RED if j==0 else BRASS)
						part(a-.28+j*.18,1.209,b-.16,.052,.073,.052,PAPER)
					part(a+.44,.944,b,.023,.025,.29,STEEL)
		9:
			for side in [-1,1]:
				for j in 8: part(side*3-1+j*.24,1.61+.24*sin(j*.68),back+.119,.215,.026,.03,PAPER,0,.6*cos(j*.68))
			for a in [-5,-3,2,4]: ledger(a+.14,-.99,.94,CLOTH[posmod(a,4)],.12)
		10:
			cork(0,back,INK,v)
			for a in [-3,3]:
				for j in 3:
					part(a-.4+j*.29,.975,.24,.23,.083,.032,STEEL,.18)
					part(a-.47+j*.29,.975,.24,.107,.1,.071,RED)
				for j in 4: part(a,.11,1+j*.22,1.16,.016,.082,BRASS)
		11:
			for side in [-1,1]:
				part(side*1.84,.129,0,.055,.014,6.9,BRASS)
				for a in [-2,2]:
					for j in range(-2,3): part(side*4+j*.57,.132,a+.63,.383,.018,.188,PAPER)
			for j in range(-2,3): part(0,.132,j*1.3,.67,.021,.67,PAPER,.785)
		12:
			cork(0,back,w.city.avenues.COLORS[n%4],v)
			for j in 4: part(-.21+j*.14,1.126,1-z+.09*sin(j),.041,.027,.054,RED)
			for a in [-4,3]: ledger(a+.17,2.18,.94,CLOTH[n%4],-.08)
	life(w,p,k,x,z,floor_id,n)
	bake(w,p)

func entrance(w,p,i):
	# Raised plaques sit on the fixed gateposts, clear of the moving doors.
	for side in [-1,1]:
		var x = side*1.21
		var paint = ["49634b","e6d9b8","8b392a","495541","946937","396077"][i]
		part(x,2.34,.316,.72,.782,.099,INK)
		part(x,2.34,.379,.65,.703,.04,paint)
		match i:
			0:
				for j in 3: part(x,2.53-j*.127,.417,.13+j*.15,.137,.03,PAPER)
				part(x,2.136,.418,.069,.168,.031,PAPER)
			1: cross_mark(x,.42,2.34,true)
			2,3:
				for j in 3:
					for s in [-1,1]:
						part(x+s*.112,2.16+j*.163,.419,.278,.049,.031,BRASS if i==2 else PAPER,0,-s*.46)
				if i==2:
					for j in 4: part(x-.18+j*.12,2.92,0,.065,.135,.47,BRASS)
			4:
				part(x,2.33,.416,.035,.55,.033,BRASS)
				for j in 3:
					for s in [-1,1]: part(x+s*.07,2.24+j*.117,.419,.149,.069,.034,PAPER,0,s*.52)
			5:
				part(x,2.36,.416,.044,.492,.03,PAPER)
				part(x,2.48,.417,.34,.041,.03,PAPER)
				for s in [-1,1]: part(x+s*.119,2.18,.418,.285,.05,.03,PAPER,0,s*.51)
		for j in 3: part(x+side*(.31+j*.22),.078,.69,.113,.018,.42,paint,.39*side)
	bake(w,p)

func crossing(w,hub,n):
	for s in [-1,1]:
		for j in range(-4,5):
			part(j*.54,.081,s*4.,.301,.013,1.58,PAPER)
		part(0,.082,s*5.16,4.91,.014,.16,w.city.avenues.COLORS[n])
	bake(w,hub+Vector2(0,10))

# Paper ephemera, boot prints and personal belongings are batched with
# each existing room. Keep every raised object on occupied furniture.
func letter(x,z,y,angle,tint):
	var shift = Vector2(.0,-.058).rotated(-angle)
	part(x,y,z,.245,.009,.314,tint,angle)
	part(x+shift.x,y+.006,z+shift.y,.176,.005,.105,INK,angle)
	for j in 3:
		var stripe = Vector2(.0,.036+j*.032).rotated(-angle)
		part(x+stripe.x,y+.006,z+stripe.y,.146,.006,.011,"685542",angle)

func boot_print(x,z,h,angle,side,color):
	var dir = Vector2(-sin(angle),-cos(angle))
	var edge = dir.orthogonal()
	for i in 4:
		var at = Vector2(x,z)+dir*(i*.04-.027)
		part(at.x,h,at.y,.094-i*.004,.003,.025,color,angle+side*.14)
	var heel = Vector2(x,z)-dir*.102
	part(heel.x,h,heel.y,.077,.003,.056,color,angle)

func life(w,p,k,x,z,level,n):
	var seed_id = posmod(int(p.x)*13+int(p.y)*17+w.run_seed,109)
	var room = k in [0,1,2,7]
	if room:
		var table = -1 if x<=4 or level>0 else -2
		match seed_id%4:
			0: # Photographs, camera case and a flash cube.
				for j in 3:
					letter(table-.28+j*.16,1.84+.021*j,.948+.013*j,j*.48-.3,PAPER)
				part(table-.34,.978,2.16,.2,.111,.08,"333c3d")
				part(table-.34,.984,2.214,.084,.079,.048,"222622")
			1: # Half-packed luggage on the end of the bed.
				var bed_x = 1-x
				part(bed_x,.861,1-z+1.01,.834,.198,.51,"604638")
				for s in [-1,1]:
					part(bed_x+s*.241,.869,1-z+1.01,.045,.212,.519,INK)
					part(bed_x+s*.241,.911,1-z+1.278,.075,.059,.026,BRASS)
				part(bed_x,.888,1-z+1.32,.222,.042,.057,INK)
				letter(bed_x+.05,1-z+.974,.978,.18,PAPER)
			2: # Folded spare blankets, with woven edges.
				for i in 3:
					part(1-x,.795+i*.088,1-z+.99,.777,.088,.462,CLOTH[(i+n)%4])
					part(.74-x,.805+i*.088,1-z+.99,.034,.088,.468,PAPER)
			3:
				part(table-.21,.957,1.83,.382,.054,.28,"3d4548")
				for j in 4: part(table-.34+j*.082,.99,1.84,.058,.011,.193,"aaab9f")
				for i in 6:
					var a = i*2.32
					part(1.41+.35*cos(a),.15,2.36+.37*sin(a),.172,.019,.113,CLOTH[i%4],a)
	elif k in [3,4,5,6,8,9,10,11,13,14]:
		for i in 6:
			var sign_x = i%2*2-1
			var depth = z-1.15-.365*i
			var h = .118 if k==8 else .138 if k==11 else .115
			boot_print(.366+sign_x*.117+.087*sin(i*.82),depth,h,-.12*sign_x,sign_x,"54483b" if i<4 else "706556")
		for i in range(2+seed_id%3):
			var dx = -.57+.173*cos(i*1.8)
			letter(dx,z-1.38-i*.327,.137+.004*i,.63*i-.28,"c8b998" if i%2 else PAPER)
	# Each of the four destinations has a record on a different surface.
	if k!=[8,10,9,11][n]: return
	var mark_x = [-1,3,-5,-4][n]
	var depth = 1-z
	var surface = 1.82 if k==9 else 1.005
	for j in 3:
		part(mark_x-.17+j*.17,surface,depth+.18,.085,.019,.256,"fbcb44",-.18)
		part(mark_x-.17+j*.17,.131,depth+.773,.077,.014,.307,"f2bd43",-.18)
	letter(mark_x-.072,depth-.128,surface+.008,.245,PAPER)
	match n:
		0:
			# Bowls and torn service tickets along the diner pass.
			for j in range(-3,4):
				if j==0: continue
				w.prop(w.pos(p+Vector2(j,-2.11),1.273),Vector3(.374,.173,.374),"d3cbb3",Vector3.ZERO,true)
				w.prop(w.pos(p+Vector2(j,-2.11),1.343),Vector3(.311,.036,.311),"94512c",Vector3.ZERO,true)
				part(j+.26,1.219,-1.79,.143,.027,.211,PAPER,.15*j)
		1:
			# Loop of a discarded belt, two spanners and a watch.
			for j in 16:
				var a = j*TAU/16.
				part(2.46+.272*cos(a),.117,-1.34+.301*sin(a),.125,.035,.041,"272729",-a-PI*.5)
			part(3.237,1.018,depth-.113,.069,.054,.247,"643c24")
			part(3.237,1.048,depth-.113,.117,.037,.109,BRASS)
			part(3.237,1.072,depth-.113,.096,.014,.094,INK)
			part(3.237,1.083,depth-.113,.053,.012,.012,PAPER,.74)
		2:
			# A makeshift triage station in the classroom.
			part(-5,.992,1.905,.61,.174,.36,"f5e9c7")
			part(-5,1.089,1.905,.235,.018,.064,RED)
			part(-5,1.09,1.905,.064,.018,.226,RED)
			for j in 3:
				part(-4.577,.982,2.14-j*.11,.064,.155,.074,"926435")
				part(-4.577,1.073,2.14-j*.11,.069,.037,.081,PAPER)
		3:
			# Numbered tickets tucked into a wet dispatch book.
			for j in 2:
				part(-3.74,1.02,depth-.2+j*.13,.239,.014,.087,"db9350",.06)
				for m in 4: part(-3.816+m*.045,1.033,depth-.2+j*.13,.018,.014,.048,INK)
