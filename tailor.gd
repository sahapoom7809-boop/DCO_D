extends RefCounted

# One indexed surface for each moving part. Rings describe the silhouette,
# small sewn-on features share the same draw call as their parent.
var pieces = {}
var stitch
var count
var fabric = ShaderMaterial.new()
var cast = preload("res://cast.gd").new()

func _init():
	fabric.shader = preload("res://cloth.gdshader")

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
			stitch.set_normal(matrix*normal)
			stitch.add_vertex(p+matrix*pt)
			if j:
				var k = count+(i+1)%n-i
				for q in [count-n,count,k-n,k-n,count,k]: stitch.add_index(q)
			count += 1

func patch(c,x,y,z,w,h,d,tilt=0.0,around=0.0,n=8):
	form(c,[[-h*.5,.001,.001],[-h*.38,w*.41,d*.41],[0,w*.5,d*.5],[h*.38,w*.41,d*.41],[h*.5,.001,.001]],Vector3(x,y,z),Vector3(0,around,tilt),n)

func legs(body,alive):
	for s in [-1,1]:
		var hip = Node3D.new()
		body.add_child(hip)
		hip.position = Vector3(s*.107,.89,0)
		var key = "thigh"+str(s)+str(alive)
		var pants = "36434a" if alive else "4b443c"
		if not pieces.has(key):
			start()
			form(pants,[[-.47,.039,.05],[-.41,.091,.085,-.025],[-.36,.095,.10],[-.31,.086,.097],[-.24,.108,.11],[-.14,.105,.126],[.012,.117,.133],[.076,.06,.085]])
			if alive:
				patch("555743",s*.093,-.22,.014,.085,.182,.17)
				patch("7a755b",s*.119,-.17,.011,.061,.056,.174)
				form("252828",[[-.311,.099,.104],[-.278,.104,.11]])
		finish(hip,key)
		var knee = Node3D.new()
		knee.position = Vector3(0,-.413,-.025)
		hip.add_child(knee)
		key = "boot"+str(alive)
		if not pieces.has(key):
			start()
			form(pants,[[-.33,.065,.075],[-.228,.084,.085,.027],[-.202,.075,.079,.031],[-.12,.09,.099,.029],[-.04,.078,.082],[.04,.082,.087],[.085,.045,.052]])
			if alive: patch("222928",0,0,-.071,.158,.18,.088)
			form("382d23",[[-.441,.08,.142,-.044],[-.395,.089,.166,-.052],[-.354,.078,.121,-.028],[-.29,.081,.09,.02],[-.236,.085,.096,.02],[-.22,.064,.077]])
			form("191c1b",[[-.466,.069,.135,-.054],[-.453,.088,.168,-.054],[-.422,.092,.167,-.054],[-.412,.082,.15,-.054]])
			for j in 3: patch("806549",0,-.33+j*.032,-.092+j*.012,.099,.011,.015,.12)
		finish(knee,key)

func jacket(body,c,skin,alive,id,look):
	var key = "coat"+c+str(id)+skin
	if not pieces.has(key):
		start()
		form(c,[[.801,.164,.125],[.833,.22,.157],[.916,.208,.148],[1.01,.186,.136],[1.074,.203,.153],[1.11,.192,.142],[1.24,.222,.162],[1.345,.249,.17],[1.405,.258,.144],[1.451,.19,.119],[1.48,.074,.079]],Vector3.ZERO,Vector3.ZERO,20)
		form("312923",[[.912,.21,.155],[.926,.228,.169],[.977,.22,.159],[.984,.19,.14]])
		patch("968361",0,.947,-.161,.105,.065,.029)
		form(skin,[[1.427,.091,.078],[1.473,.069,.071],[1.515,.056,.062],[1.554,.055,.059],[1.59,.061,.062],[1.622,.055,.052]],Vector3(0,0,-.026),Vector3.ZERO,24)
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
				patch("524d36",s*.106,1.135,-.158,.167,.163,.081)
				patch("393927",s*.111,1.17,-.192,.145,.055,.046)
				patch("514637",s*.213,.99,.014,.105,.154,.172)
			var scarf = ["5f4d42","6b6251","415052","493833"][look]
			form(scarf,[[1.364,.048,.091,-.086],[1.395,.093,.119,-.068],[1.429,.128,.129,-.035],[1.452,.121,.128,-.026],[1.459,.112,.115,-.022],[1.476,.115,.118,-.019],[1.495,.092,.094,-.021],[1.502,.067,.077,-.017],[1.492,.051,.053,-.013]],Vector3.ZERO,Vector3.ZERO,32)
			for j in 3:
				var side = 1 if j%2 else -1
				patch(scarf,side*.017,1.406+.027*j,-.171+.015*j,.159+.009*j,.031,.03,side*(.31-j*.05),0,18)
			for side in [-1,1]:
				patch(c,side*.104,1.407,-.113,.069,.155,.053,side*-.46,side*.46,16)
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
	var coat = finish(body,key)
	coat.name = "Coat"

func face(body,skin,i,alive):
	var head = MeshInstance3D.new()
	head.mesh = cast.sculpt(i,alive)
	head.name = "Head"
	body.add_child(head)
	head.position = Vector3(0,1.634,-.063)
	var key = "hair"+str(i)+str(alive)
	if not pieces.has(key):
		start()
		for s in [-1,1]:
			var x = s*.082*cast.BUILD[i]
			var ear = Vector3(x,-.011,.008)
			var angle = Vector3(.13,s*.19,-s*.155)
			form(skin,[[-.029,.004,.007],[-.026,.008,.01],[-.02,.01,.011],[-.013,.009,.012],[.003,.011,.015],[.017,.012,.014],[.024,.011,.012],[.028,.008,.009],[.03,.002,.003]],ear,angle,16)
			patch("754638" if alive else "55463c",x+s*.004,-.006,-.006,.012,.036,.007,-s*.13,0,14)
			patch(skin,x+s*.003,-.014,-.008,.007,.014,.006,-s*.07,0,12)
		var hair = cast.HAIR[i]
		if i in [1,7,8,10]:
			patch(hair,0,.078,.132,.119,.113,.128,0,0,14)
			if i!=1:
				for j in 6: patch(hair,.01*sin(j),.061-j*.033,.151,.063-j*.004,.092,.076)
		if i in [3,5]:
			for s in [-1,1]:
				for j in 9:
					patch(hair,s*(.083+.015*sin(j*.4)),-.034,.105-j*.016,.037,.283+.027*sin(j),.063,s*.11)
		if not alive: patch("733831",.052,-.034,-.081,.028,.067,.012,-.43)
	finish(head,key)

func outfit(body,dye,skin,alive,id,look,i):
	legs(body,alive)
	jacket(body,dye,skin,alive,id,look)
	face(body,skin,i,alive)
	for side in [-1,1]:
		for part in 3:
			var key = dye+str(part)+str(alive)+skin
			if not pieces.has(key):
				start()
				if part==2:
					patch("383631" if alive else skin,0,0,0,.118,.13,.15)
					patch("554533" if alive else skin,-.04,.018,-.031,.073,.082,.092)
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
