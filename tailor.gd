extends RefCounted

# One indexed surface for each moving part. Rings describe the silhouette,
# small sewn-on features share the same draw call as their parent.
var pieces = {}
var stitch
var count
var fabric = StandardMaterial3D.new()

func _init():
	fabric.vertex_color_use_as_albedo = true
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = .86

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
	var dye = Color(tint).srgb_to_linear()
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
			var color = dye*(.75+.28*j/(rows.size()-1)+.045*cos(a*3+j))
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
	var key = "coat"+c+str(id)
	if not pieces.has(key):
		start()
		form(c,[[.801,.164,.125],[.833,.22,.157],[.916,.208,.148],[1.01,.186,.136],[1.074,.203,.153],[1.11,.192,.142],[1.24,.222,.162],[1.345,.249,.17],[1.405,.258,.144],[1.451,.19,.119],[1.48,.074,.079]],Vector3.ZERO,Vector3.ZERO,20)
		form("312923",[[.912,.21,.155],[.926,.228,.169],[.977,.22,.159],[.984,.19,.14]])
		patch("968361",0,.947,-.161,.105,.065,.029)
		patch(skin,0,1.5,-.04,.178,.225,.18)
		if alive:
			var bag = ["746448","614935","485849","675441"][look]
			form(bag,[[.944,.116,.083],[.987,.203,.123],[1.27,.215,.143],[1.4,.195,.132],[1.45,.147,.107],[1.458,.02,.024]],Vector3(0,0,.218))
			patch("443729",0,1.15,.344,.356,.294,.135)
			patch(bag,0,1.188,.369,.349,.231,.117)
			patch("343d36",0,1.398,.288,.497,.152,.216)
			patch("d7c9a1",0,1.204,-.164,.015,.44,.017)
			for s in [-1,1]:
				patch("302d25",s*.133,1.226,.401,.037,.291,.036)
				patch("be9765",s*.133,1.23,.422,.046,.056,.024)
				patch("6a553b",s*.152,1.4,.292,.034,.167,.227)
				patch("343732",s*.166,1.296,-.124,.082,.389,.085,-s*.201)
				patch("a48555",s*.17,1.322,-.167,.078,.045,.024)
				patch("524d36",s*.106,1.135,-.158,.167,.163,.081)
				patch("393927",s*.111,1.17,-.192,.145,.055,.046)
				patch("514637",s*.213,.99,.014,.105,.154,.172)
			var scarf = ["ae522f","b48444","466168","81362a"][look]
			form(scarf,[[1.379,.102,.146],[1.438,.195,.198],[1.471,.18,.175],[1.506,.167,.163],[1.513,.103,.105]],Vector3(0,0,-.035))
			patch(scarf,.032,1.401,-.195,.142,.219,.065,-.43)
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

func face(body,skin,look,alive,variant_id):
	var hair = ["38261d","251d19","51382a","443934"][variant_id%4]
	var key = "face"+skin+str(look)+hair+str(alive)
	if not pieces.has(key):
		start()
		form(skin,[[-.142,.051,.062,-.055],[-.113,.091,.106,-.04],[-.052,.119,.128,-.019],[-.011,.133,.149,-.014],[.026,.131,.148,-.009],[.067,.139,.151],[.118,.127,.137],[.161,.086,.092],[.173,.01,.015]],Vector3.ZERO,Vector3.ZERO,20)
		patch(skin,0,-.019,-.162,.043,.083,.058)
		patch("834837" if alive else "473125",0,-.076,-.145,.081,.012,.019)
		for s in [-1,1]:
			patch(skin,s*.124,-.013,.004,.047,.082,.06)
			patch("754538" if alive else "493d34",s*.056,.004,-.147,.067,.034,.014,s*.12,-s*.35)
			patch("261e1b" if alive else "e0a94b",s*.056,.004,-.154,.035,.019,.011,0,-s*.35)
			patch(hair,s*.057,.034,-.149,.085,.018,.023,s*.19,-s*.29)
		if alive:
			patch(hair,0,.091,.021,.307,.217,.333,0,0,16)
			patch(hair,0,.028,.096,.268,.239,.147)
			for s in [-1,1]:
				patch(hair,s*.119,.051,-.014,.052,.151,.158)
			match look:
				0:
					patch(hair,0,.109,.178,.162,.156,.18)
					for j in 5: patch(hair,.009*sin(j),.061-j*.046,.212,.093-.009*j,.092,.087)
					patch("a24931",0,.084,.191,.125,.046,.094)
					for j in 9: patch(hair,-.101+j*.025,.12,-.114,.044,.122,.075,-.49)
				1:
					patch("9d733d",0,.124,.0,.335,.184,.366)
					patch("4a392c",0,.106,.0,.345,.052,.369)
					patch("ad8853",0,.085,-.016,.497,.037,.498,0,0,20)
					patch(hair,0,-.122,-.077,.164,.085,.153)
				2:
					patch("354d52",0,.134,0,.331,.16,.359)
					patch("2d3942",0,.08,-.147,.319,.036,.25)
					patch("d4a24e",0,.139,-.161,.072,.046,.022)
					for s in [-1,1]: patch("242a2a",s*.145,.001,.0,.062,.128,.104)
				3:
					form("45463a",[[-.014,.162,.156],[.061,.158,.172],[.122,.151,.166],[.191,.103,.112],[.222,.001,.001]],Vector3(0,.039,.021))
					patch("676649",0,.074,.005,.352,.085,.39)
					patch(hair,0,-.108,-.078,.203,.087,.148)
		else:
			patch("494238",.024,.138,.026,.21,.089,.245)
			patch("793f2e",.097,.068,-.093,.074,.101,.038)
	var head = finish(body,key)
	head.name = "Head"
	head.position = Vector3(0,1.643,-.068)

func outfit(body,dye,skin,alive,id,look):
	legs(body,alive)
	jacket(body,dye,skin,alive,id,look)
	face(body,skin,look,alive,absi(id))
	for side in [-1,1]:
		for part in 3:
			var key = dye+str(part)+str(alive)
			if not pieces.has(key):
				start()
				if part==2:
					patch("383631" if alive else skin,0,0,0,.118,.13,.15)
					patch("554533" if alive else skin,-.04,.018,-.031,.073,.082,.092)
				else:
					# Arm solver stretches the local Z axis between joints.
					var c = dye if alive or part==0 else skin
					var axis = Vector3(PI/2,0,0)
					form(c,[[-.5,.04,.04],[-.408,.49,.49],[-.263,.62,.62],[.014,.55,.55],[.128,.48,.48],[.21,.52,.52],[.369,.423,.423],[.456,.391,.391],[.5,.01,.01]],Vector3.ZERO,axis)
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
