extends RefCounted

# One indexed surface for each moving part. Rings describe the silhouette,
# small sewn-on features share the same draw call as their parent.
var pieces = {}
var stitch
var count
var fabric = ShaderMaterial.new()
var tailoring = []
var torso_id = -1
var cast = preload("res://cast.gd").new()

func _init():
	fabric.shader = preload("res://cloth.gdshader")
	fabric.set_shader_parameter("faces",cast.ATLAS)

func start():
	stitch = SurfaceTool.new()
	stitch.begin(Mesh.PRIMITIVE_TRIANGLES)
	count = 0

func finish(parent,key):
	if stitch:
		pieces[key] = stitch.commit()
		pieces[key].surface_set_material(0,fabric)
		stitch = null
	var m = MeshInstance3D.new()
	m.mesh = pieces[key]
	parent.add_child(m)
	return m

# Cross section = height, half-width, half-depth, optional fore/aft shift.
func form(tint,rows,p=Vector3.ZERO,rot=Vector3.ZERO,n=12):
	var matrix = Basis.from_euler(rot)
	var dye = Color(tint)
	for j in rows.size():
		var row = rows[j]
		var lo = rows[maxi(0,j-1)]
		var hi = rows[mini(rows.size()-1,j+1)]
		var dy = maxf(.001,hi[0]-lo[0])
		for i in n:
			var a = TAU*i/n
			var u = sin(a)
			var v = cos(a)
			var pt = Vector3(u*row[1],row[0],v*row[2]+(row[3] if row.size()>3 else 0))
			var slope = -(u*u*(hi[1]-lo[1])+v*v*(hi[2]-lo[2]))/dy
			var normal = Vector3(u*row[2]/maxf(.001,row[1]),slope,v).normalized()
			var color = dye*(.86+.25*j/(rows.size()-1)+.045*cos(a*3+j))
			color.a = 1
			stitch.set_color(color)
			var vertex = p+matrix*pt
			var axis = matrix*normal
			var uv = Vector2.ZERO
			var painted = 0.
			if torso_id>=0 and vertex.z<-.015:
				var tile = torso_id
				var neck_t = clampf((1.548-vertex.y)/.167,0.,1.)
				var center = cast.MARKS[tile][0]
				var distance = cast.JAW[tile]+8
				var bottom = (int(tile/4)+1)*362-12
				uv = Vector2(center-clampf(vertex.x*874,-152,152),lerpf(distance,bottom,neck_t))/cast.ATLAS.get_size()
				painted = smoothstep(1.343,1.401,vertex.y)*smoothstep(.014,.051,-vertex.z)
			if not tailoring.is_empty():
				var y = vertex.y
				var torso = smoothstep(.97,1.36,y)
				var neck = smoothstep(1.411,1.53,y)
				var waist = lerpf(tailoring[3],tailoring[2],smoothstep(.91,1.06,y))
				var w = lerpf(lerpf(waist,tailoring[1],torso)*.875,1.,neck)
				var depth = lerpf(tailoring[4]*.91,1.,neck)
				if vertex.z>.17:
					w = lerpf(w,1.,.7)
					depth = lerpf(depth,1.,.75)
				vertex.x *= w
				vertex.z *= depth
				axis = Vector3(axis.x/w,axis.y,axis.z/depth).normalized()
			stitch.set_uv(uv)
			stitch.set_uv2(Vector2(painted,0))
			stitch.set_normal(axis)
			stitch.add_vertex(vertex)
			if j:
				var k = count+(i+1)%n-i
				for q in [count-n,count,k-n,k-n,count,k]: stitch.add_index(q)
			count += 1

func patch(c,x,y,z,w,h,d,tilt=0.0,around=0.0,n=8):
	form(c,[[-h*.5,.001,.001],[-h*.38,w*.41,d*.41],[0,w*.5,d*.5],[h*.38,w*.41,d*.41],[h*.5,.001,.001]],Vector3(x,y,z),Vector3(0,around,tilt),n)

func legs(body,alive,shape,look):
	for s in [-1,1]:
		var hip = Node3D.new()
		body.add_child(hip)
		hip.position = Vector3(s*.094*shape[3],.89,0)
		var key = "thigh"+str(s)+str(alive)+str(look)
		var pants = ["455154","594c39","303d52","4b5341"][look] if alive else "4b443c"
		if not pieces.has(key):
			start()
			form(pants,[[-.47,.039,.05],[-.41,.091,.085,-.025],[-.36,.095,.10],[-.31,.086,.097],[-.24,.108,.11],[-.14,.105,.126],[.012,.117,.133],[.076,.06,.085]])
			if alive:
				patch("555743",s*.093,-.22,.014,.085,.182,.17)
				patch("7a755b",s*.119,-.17,.011,.061,.056,.174)
				form("252828",[[-.311,.099,.104],[-.278,.104,.11]])
		finish(hip,key).scale = Vector3(shape[6]*.89,1,shape[6]*.9)
		var knee = Node3D.new()
		knee.position = Vector3(0,-.413,-.025)
		hip.add_child(knee)
		key = "boot"+str(alive)+str(look)
		if not pieces.has(key):
			start()
			form(pants,[[-.33,.065,.075],[-.228,.084,.085,.027],[-.202,.075,.079,.031],[-.12,.09,.099,.029],[-.04,.078,.082],[.04,.082,.087],[.085,.045,.052]])
			if alive: patch("252c2c",0,0,-.071,.15,.146,.049,0,0,14)
			form("382d23",[[-.441,.08,.142,-.044],[-.395,.089,.166,-.052],[-.354,.078,.121,-.028],[-.29,.081,.09,.02],[-.236,.085,.096,.02],[-.22,.064,.077]])
			form("191c1b",[[-.466,.069,.135,-.054],[-.453,.088,.168,-.054],[-.422,.092,.167,-.054],[-.412,.082,.15,-.054]])
			for j in 3: patch("806549",0,-.33+j*.032,-.092+j*.012,.099,.011,.015,.12)
		finish(knee,key).scale = Vector3(lerpf(1.,shape[6],.72)*.86,1,lerpf(1.,shape[6],.44)*.87)

func jacket(body,c,skin,alive,id,look,i):
	var key = "coat"+c+str(id)+skin+str(i)+str(look)
	tailoring = cast.SHAPE[i]
	torso_id = i if alive else -1
	if not pieces.has(key):
		start()
		form(c,[[.801,.164,.125],[.833,.22,.157],[.916,.208,.148],[1.01,.186,.136],[1.074,.203,.153],[1.11,.192,.142],[1.24,.222,.162],[1.345,.249,.17],[1.405,.258,.144],[1.451,.19,.119],[1.48,.074,.079]],Vector3.ZERO,Vector3.ZERO,20)
		form("312923",[[.912,.21,.155],[.926,.228,.169],[.977,.22,.159],[.984,.19,.14]])
		patch("968361",0,.947,-.161,.105,.065,.029)
		form(skin,[[1.39,.148,.096],[1.416,.111,.094],[1.447,.087,.077],[1.474,.062,.063],[1.514,.052,.056],[1.553,.053,.057],[1.587,.058,.06],[1.611,.048,.051]],Vector3(0,0,-.022),Vector3.ZERO,28)
		if alive:
			var bag = ["746448","614935","485849","675441"][look]
			form(bag,[[.944,.116,.083],[.987,.203,.123],[1.27,.215,.143],[1.4,.195,.132],[1.45,.147,.107],[1.458,.02,.024]],Vector3(0,0,.218))
			patch("443729",0,1.15,.344,.356,.294,.135)
			patch(bag,0,1.188,.369,.349,.231,.117)
			patch("343d36",0,1.398,.288,.497,.152,.216)
			form("302e28",[[1.053,.009,.011,-.151],[1.241,.01,.01,-.163],[1.361,.01,.01,-.172],[1.391,.01,.01,-.148]])
			for tooth in 16:
				patch("94856d",0,1.218+tooth*.009,-.171-tooth*.00064,.011,.004,.006)
			patch("827760",.003,1.31,-.186,.012,.036,.008,.18)
			for s in [-1,1]:
				patch("302d25",s*.133,1.226,.401,.037,.291,.036)
				patch("be9765",s*.133,1.23,.422,.046,.056,.024)
				patch("6a553b",s*.152,1.4,.292,.034,.167,.227)
				# Continuous webbing over the shoulder, with binding and a buckle.
				var edge = Vector3(s*.164,0,0)
				form("39362d",[[1.064,.029,.012,-.091],[1.158,.031,.019,-.127],[1.296,.034,.019,-.143],[1.383,.036,.021,-.131],[1.452,.035,.033,-.086],[1.471,.033,.068,-.027],[1.478,.028,.041,-.016]],edge,Vector3.ZERO,16)
				for inset in [-.023,.023]:
					form("786b52",[[1.208,.0015,.002,-.149],[1.296,.0015,.002,-.158],[1.383,.0015,.002,-.147],[1.447,.0015,.002,-.113]],edge+Vector3(inset,0,0),Vector3.ZERO,6)
				for bar in [1.293,1.331]:
					patch("70634c",s*.164,bar,-.164,.078,.009,.013)
				for inset in [-.032,.032]:
					patch("70634c",s*.164+inset,1.312,-.163,.01,.046,.014)
				patch("252724",s*.164,1.312,-.163,.063,.028,.014)
				if look==1 or (s<0 and look==2):
					patch("524d36",s*.106,1.135,-.14,.149,.132,.059,0,0,16)
					patch("393927",s*.111,1.17,-.168,.135,.046,.024,0,0,14)
				patch("514637",s*.213,.99,.014,.105,.154,.172)
			# Shape the opened jacket around the throat, leaving space below
			# the jaw for the photographed neck and collar.
			form(c,[[1.328,.209,.161,-.008],[1.363,.216,.154,-.011],[1.393,.224,.148,-.01],[1.421,.218,.143,-.008],[1.442,.184,.129,-.014],[1.457,.142,.116,-.019],[1.474,.089,.088,-.017],[1.487,.065,.063,-.017],[1.491,.049,.045,-.017]],Vector3.ZERO,Vector3.ZERO,36)
			for side in [-1,1]:
				patch(c,side*.096,1.435,-.096,.056,.144,.066,-side*.45,side*.26,16)
			# Small distinct silhouettes remain legible from the overhead camera.
			if look==0:
				form("91462e",[[1.421,.153,.128],[1.443,.162,.14],[1.476,.12,.13],[1.502,.095,.092],[1.508,.075,.08]],Vector3(0,0,-.019),Vector3(0,0,.075),24)
				patch("ae5632",-.062,1.359,-.17,.074,.204,.038,-.32)
			elif look==1:
				for h in [1.155,1.257]:
					form("ab985f",[[h,.23,.164],[h+.022,.234,.178]],Vector3.ZERO,Vector3.ZERO,24)
			elif look==2:
				for j in 4:
					patch("313834",-.094+.064*j,1.19,-.165,.065,.171,.071,0,0,12)
					patch("88765c",-.094+.064*j,1.215,-.202,.052,.039,.012)
			else:
				form("394145",[[1.364,.208,.132],[1.406,.221,.157],[1.46,.155,.13],[1.494,.092,.089]],Vector3(0,0,.05),Vector3.ZERO,24)
			if i in [1,4,8]:
				patch("504735",0,1.44,.113,.33,.15,.217,0,0,24)
			patch("bfa977",0,1.17,.425,.15,.063,.016)
			if id==4:
				patch("bc3932",0,1.23,.43,.148,.15,.03)
				patch("fff6dd",0,1.23,.448,.115,.033,.016)
				patch("fff6dd",0,1.23,.448,.033,.117,.016)
		else:
			for s in [-1,1]:
				for j in 3:
					patch("592923",s*(.04+.021*j),1.32-j*.034,s*.157,.022,.191-j*.028,.034,-.39)
			patch("682b21",.172,1.4,-.09,.165,.12,.149)
			patch("3d3429",0,1.43,-.104,.209,.084,.108)
	tailoring = []
	torso_id = -1
	var coat = finish(body,key)
	coat.name = "Coat"
	if alive: coat.material_override = fabric.duplicate()

func face(body,skin,i,alive):
	var head = MeshInstance3D.new()
	head.mesh = cast.sculpt(i,alive)
	if alive: head.material_override = cast.material.duplicate()
	head.name = "Head"
	body.add_child(head)
	head.position = Vector3(0,1.624,-.052)
	head.scale = Vector3.ONE*1.055/lerpf(1.,cast.SHAPE[i][0],.78)
	var key = "hair"+str(i)+str(alive)
	if not pieces.has(key):
		start()
		for s in [-1,1]:
			if i in [3,5]: continue
			var x = s*(cast.MARKS[i][3]*cast.unit(i)+.001)
			var ear = Vector3(x,-.011,.008)
			var angle = Vector3(.13,s*.19,-s*.155)
			form(skin,[[-.029,.004,.007],[-.026,.008,.01],[-.02,.01,.011],[-.013,.009,.012],[.003,.011,.015],[.017,.012,.014],[.024,.011,.012],[.028,.008,.009],[.03,.002,.003]],ear,angle,16)
			patch("754638" if alive else "55463c",x+s*.004,-.006,-.006,.012,.036,.007,-s*.13,0,14)
			patch(skin,x+s*.003,-.014,-.008,.007,.014,.006,-s*.07,0,12)
		var cut = cast.CUT[i]
		var shade = Color(cast.HAIR[i])
		var width = cast.MARKS[i][3]*cast.unit(i)
		var high = cast.CROWN[i]*cast.unit(i)
		if cut not in ["bare","buzz"]:
			# Layers sweep from the crown down to the nape, leaving the
			# brows and the photographed hairline unobstructed.
			var loose = cut in ["bob","loose"]
			var wave = cut in ["wave","curl","bun"]
			var curl = .01 if wave else .004
			# Locks across the parting add volume to the crown.
			for strand in 19:
				var side = (strand-9)*.095
				var span = width*side
				var y = high*sqrt(1.-side*side)
				var lift = .024 if wave else .012
				var drift = .022 if cut in ["wave","bob"] else -.007
				lock_strand(Vector3(span,y*.76,-.05),Vector3(span+drift,y+lift*2.,.013),Vector3(span*.86,y*.64,.091),shade*(.91+.18*sin(strand*3.4)),.011,8,curl*.53,strand)
			for j in 42:
				var a = (j/41.-.5)*(3.98 if loose else 3.48)
				var t = sin(14.7*j+i)
				var tint = shade*(.8+.28*t)
				var side = sin(a)
				var back = cos(a)
				var w = width*(1.51 if loose else 1.12)
				var bottom = (-.122 if loose else -.068 if wave else -.034)+.012*t
				var root = Vector3(side*.35*w,high*.78,.01+back*.029)
				var mid = Vector3(side*(w+curl),high*.44,.014+back*(.13+curl))
				var end = Vector3(side*(w+.009*t),bottom,.024+back*.085)
				if cut=="bob": end.x *= .60
				if cut=="loose": end.x *= .78
				lock_strand(root,mid,end,tint,.025 if loose else .017 if wave else .013,10,curl,j)
			if cut in ["bun","silver","tied","tail"]:
				var at = Vector3(.0,.088,.105) if cut=="bun" else Vector3(0,.004,.119)
				for j in 16:
					var a = j*2.4
					var tuft = at+Vector3(cos(a)*.036,sin(a)*.035,.008*cos(3*a))
					patch(shade*(.83+.2*sin(a)),tuft.x,tuft.y,tuft.z,.063,.064,.079,a,0,10)
				if cut in ["tail","tied"]:
					for j in 15:
						var x = sin(j*2.4)*.032
						lock_strand(at,at+Vector3(x,-.081,.056),at+Vector3(x-.035,-.237+.025*cos(j),.02),shade*(.78+.21*sin(j)),.014,9,.004,j)
			if cut in ["loose","bob","silver","tied","tail","bun"]:
				for s in [-1,1]:
					for j in 5:
						var d = s*(width+.002*j)
						lock_strand(Vector3(d*.45,.098,-.039),Vector3(d,.038,-.058),Vector3(d*1.1,-.093-.013*j,-.04+.008*j),shade*(.7+.13*j),.0028,9,.006,j)
		if not alive: patch("733831",.052,-.034,-.081,.028,.067,.012,-.43)
	finish(head,key)

func outfit(body,dye,skin,alive,id,look,i):
	var shape = cast.SHAPE[i]
	body.set_meta("shape",shape)
	body.set_meta("face",i)
	body.scale = Vector3.ONE*shape[0]
	legs(body,alive,shape,look)
	jacket(body,dye,skin,alive,id,look,i)
	face(body,skin,i,alive)
	for side in [-1,1]:
		for part in 3:
			var key = dye+str(part)+str(alive)+skin+str(side if part==2 else 0)
			if not pieces.has(key):
				start()
				if part==2:
					patch("383631" if alive else skin,0,0,0,.093,.123,.111,0,0,14)
					for digit in 4:
						patch("584e41" if alive else skin,-side*.005,.042-.026*digit,-.049,.081-.004*digit,.027,.039,0,0,8)
					patch("554533" if alive else skin,-side*.032,.018,-.031,.046,.072,.067)
				else:
					# Arm solver stretches the local Z axis between joints.
					var c = dye if alive or part==0 else skin
					var axis = Vector3(PI/2,0,0)
					form(c,[[-.5,.03,.03],[-.477,.271,.271],[-.436,.425,.425],[-.37,.53,.53],[-.297,.58,.58],[-.231,.59,.59],[-.065,.547,.547],[.014,.54,.54],[.105,.498,.498],[.128,.48,.48],[.21,.52,.52],[.369,.423,.423],[.456,.391,.391],[.5,.01,.01]],Vector3.ZERO,axis,16)
					if alive:
						form("8c723e" if part==0 else "2d2c28",[[.277,.489,.489],[.348,.465,.465]],Vector3.ZERO,axis)
				if part==0 and alive:
					form("483f33",[[-.072,.58,.58],[.025,.575,.575]],Vector3.ZERO,Vector3(PI/2,0,0))
			var limb = finish(body,key)
			limb.set_meta("arm",true)
			limb.position = [Vector3(.258*side,1.312,-.139),Vector3(.202*side,1.229,-.394),Vector3(.121*side,1.265,-.52)][part]
			if part<2:
				limb.rotation = Vector3(-.59,0,0) if part==0 else Vector3(.28,side*.49,0)
				limb.scale = Vector3(.157,.16,.424) if part==0 else Vector3(.134,.136,.368)

func lock_strand(a,b,c,tint,r,n,wave,seed_id):
	var path = []
	for j in n+1:
		var t = float(j)/n
		var d = (b-a).lerp(c-b,t).normalized()
		var side = d.cross(Vector3.BACK).normalized()
		var p = a.lerp(b,t).lerp(b.lerp(c,t),t)+side*sin(t*13+seed_id)*wave
		path.append([p,d,side])
	for j in n+1:
		var t = float(j)/n
		var ring = path[j]
		for k in 5:
			var radial = ring[2].rotated(ring[1],TAU*k/5.)
			stitch.set_color(tint*(.86+.15*cos(k*1.5)))
			stitch.set_uv(Vector2.ZERO)
			stitch.set_uv2(Vector2.ZERO)
			stitch.set_normal(radial)
			stitch.add_vertex(ring[0]+radial*r*(.76+.5*sin(t*PI))*(1.-smoothstep(.58,1.,t)))
			if j:
				var next = count+(k+1)%5-k
				for index in [count-5,count,next-5,next-5,count,next]: stitch.add_index(index)
			count += 1
