extends RefCounted

# One indexed surface for each moving part. Rings describe the silhouette,
# small sewn-on features share the same draw call as their parent.
var pieces = {}
var stitch
var count
var fabric = ShaderMaterial.new()
var tailoring = []
var torso_id = -1
var skin_panel = false
var tailored_edge = false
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
			if tailored_edge:
				u = signf(u)*pow(absf(u),.51)
				v = signf(v)*pow(absf(v),.51)
			var pt = Vector3(u*row[1],row[0],v*row[2]+(row[3] if row.size()>3 else 0))
			var slope = -(u*u*(hi[1]-lo[1])+v*v*(hi[2]-lo[2]))/dy
			var normal = Vector3(u*row[2]/maxf(.001,row[1]),slope,v).normalized()
			var shade = .86+.22*j/(rows.size()-1)+.034*cos(a*3+j)
			# Pressed cotton bunches around the waist, knees and cuffs.
			if rows.size()>=12 and not skin_panel and pt.z<.166:
				var fold = sin(row[0]*72.+2.6*u+.45*cos(a*3.))
				var amplitude = .005 if not tailoring.is_empty() else .0037 if row[1]<.19 else .014
				pt += normal*fold*amplitude
				shade *= 1.+.055*fold
			var color = dye*shade
			color.a = 1
			stitch.set_color(color)
			var vertex = p+matrix*pt
			var axis = matrix*normal
			var uv = Vector2.ZERO
			var painted = 0.
			if skin_panel and torso_id>=0 and vertex.z<-.015:
				var tile = torso_id
				var neck_t = clampf((1.548-vertex.y)/.167,0.,1.)
				var center = cast.MARKS[tile][0]
				var distance = cast.JAW[tile]+8
				var bottom = (int((tile%12)/4)+1)*362-12
				uv = Vector2(center-clampf(vertex.x*874,-152,152),lerpf(distance,bottom,neck_t))/cast.ATLAS.get_size()
				painted = smoothstep(1.456,1.503,vertex.y)*smoothstep(.014,.051,-vertex.z)
			if not tailoring.is_empty():
				var y = vertex.y
				var torso = smoothstep(.97,1.36,y)
				var neck = smoothstep(1.411,1.53,y)
				var waist = lerpf(tailoring[3],tailoring[2],smoothstep(.91,1.06,y))
				var w = lerpf(lerpf(waist,tailoring[1],torso)*.835,1.,neck)
				var depth = lerpf(tailoring[4]*.91,1.,neck)
				if vertex.z>.17:
					w = lerpf(w,1.,.7)
					depth = lerpf(depth,1.,.75)
				if vertex.z>.171:
					vertex.z -= .26*(vertex.z-.171)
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
		hip.position = Vector3(s*.096*shape[3],.89,0)
		hip.rotation.z = s*.047
		hip.rotation.y = -s*.091
		var key = "thigh"+str(s)+str(alive)+str(look)
		var pants = ["455154","594c39","303d52","4b5341"][look] if alive else "4b443c"
		if not pieces.has(key):
			start()
			form(pants,[[-.47,.039,.05],[-.433,.072,.076,-.021],[-.403,.081,.091,-.024],[-.374,.081,.094,-.014],[-.345,.085,.098,-.012],[-.332,.08,.086],[-.317,.088,.094],[-.289,.086,.091],[-.254,.093,.103],[-.195,.102,.116],[-.111,.109,.129,.009],[-.06,.11,.14,.015],[.016,.104,.137,.013],[.05,.08,.09]],Vector3.ZERO,Vector3.ZERO,20)
			if alive:
				tailored_edge = true
				patch("474739",s*.09,-.214,.015,.044,.162,.159)
				for d in [-1,1]: patch("575646",s*.113,-.19,.013+.048*d,.011,.105,.008)
				patch("292c2b",s*.114,-.182,.014,.014,.016,.022)
				patch("625f49",s*.101,-.155,.011,.048,.044,.162)
				tailored_edge = false
				form("252828",[[-.309,.09,.099],[-.288,.091,.099]])
		finish(hip,key).scale = Vector3(shape[6]*.868,1,shape[6]*.9)
		var knee = Node3D.new()
		knee.position = Vector3(0,-.413,-.025)
		hip.add_child(knee)
		key = "shin"+str(alive)+str(look)
		if not pieces.has(key):
			start()
			form(pants,[[-.33,.058,.061],[-.272,.065,.072,.017],[-.251,.076,.084,.023],[-.242,.067,.074,.023],[-.216,.074,.076,.026],[-.182,.073,.077,.032],[-.123,.083,.089,.026],[-.092,.082,.088,.019],[-.055,.074,.076,.009],[-.023,.073,.079],[.022,.081,.087],[.058,.069,.066],[.085,.046,.052]])
			if alive:
				patch("303836",0,0,-.066,.132,.149,.046,0,0,16)
				for h in [-.031,.0,.031]: patch("3c4543",0,h,-.088,.09,.018,.012)
		var limb_scale = Vector3(lerpf(1.,shape[6],.72)*.86,1,lerpf(1.,shape[6],.44)*.87)
		finish(knee,key).scale = limb_scale
		var ankle = Node3D.new()
		ankle.name = "Ankle"
		knee.add_child(ankle)
		ankle.position = Vector3(0,-.35,0)
		key = "foot"+str(alive)+str(look)
		if not pieces.has(key):
			start()
			form("382d23",[[-.441,.079,.15,-.046],[-.41,.083,.161,-.05],[-.389,.081,.157,-.05],[-.372,.079,.138,-.044],[-.352,.071,.107,-.022],[-.323,.064,.081,.007],[-.295,.069,.08,.008],[-.269,.068,.081,.009],[-.264,.074,.084,.009],[-.25,.074,.086,.009],[-.248,.063,.075,.008]])
			form("191c1b",[[-.466,.069,.135,-.054],[-.453,.088,.168,-.054],[-.422,.092,.167,-.054],[-.412,.082,.15,-.054]])
			for j in 4:
				for side in [-1,1]: patch("907454",0,-.346+j*.024,-.115+minf(.044,j*.021),.087,.006,.009,side*.25)
		var foot = finish(ankle,key)
		foot.position.y = .35
		foot.scale = limb_scale

func lapel(side,c):
	var anchor = Vector3(side*.017,1.31,0)
	var turn = Vector3(0,0,-side*.47)
	form(c,[[.0,.006,.006,-.171],[.046,.017,.013,-.158],[.097,.028,.017,-.131],[.143,.037,.025,-.097],[.175,.039,.025,-.054],[.181,.027,.017,-.038]],anchor,turn,16)
	form("45433e",[[.0,.004,.005,-.174],[.046,.005,.009,-.166],[.097,.005,.009,-.149],[.143,.005,.009,-.119],[.175,.004,.006,-.08]],anchor,turn,8)

func jacket(body,c,skin,alive,id,look,i):
	var key = "coat"+c+str(id)+skin+str(i)+str(look)
	tailoring = cast.SHAPE[i]
	torso_id = i if alive else -1
	if not pieces.has(key):
		start()
		var pants = ["455154","594c39","303d52","4b5341"][look] if alive else "4b443c"
		form(pants,[[.79,.04,.046,.033],[.82,.119,.075,.026],[.855,.189,.105,.011],[.898,.227,.129,.011],[.93,.223,.15],[.966,.201,.139]],Vector3.ZERO,Vector3.ZERO,24)
		# Shaped jacket hem below the web belt, with a center split at the zip.
		form(c,[[.857,.209,.139],[.863,.232,.164],[.875,.238,.17],[.899,.236,.168],[.914,.221,.152],[.941,.215,.148]],Vector3.ZERO,Vector3.ZERO,28)
		form(c,[[.951,.196,.121],[.976,.218,.15],[.99,.223,.161],[1.01,.208,.144],[1.043,.214,.151],[1.056,.203,.144],[1.103,.197,.143],[1.162,.205,.151],[1.232,.226,.162],[1.31,.246,.166],[1.367,.255,.155],[1.40,.241,.143],[1.428,.19,.123],[1.46,.104,.088],[1.48,.068,.067]],Vector3.ZERO,Vector3.ZERO,28)
		for s in [-1,1]:
			# Rounded deltoids blend into the mobile upper arms.
			patch(c,s*.201,1.347,.001,.187,.162,.189,-s*.35,0,18)
		form("312923",[[.918,.215,.151],[.922,.23,.165],[.969,.226,.162],[.974,.207,.143]],Vector3.ZERO,Vector3.ZERO,24)
		tailored_edge = true
		patch("98856a",0,.947,-.163,.082,.048,.018)
		patch("3a3832",0,.947,-.175,.05,.025,.009)
		for side in [-1,1]:
			patch(pants,side*.107,.948,-.147,.026,.074,.026)
		tailored_edge = false
		skin_panel = true
		form(skin,[[1.39,.148,.096],[1.416,.111,.094],[1.447,.087,.077],[1.474,.062,.063],[1.514,.052,.056],[1.553,.053,.057],[1.587,.058,.06],[1.611,.048,.051]],Vector3(0,0,-.022),Vector3.ZERO,28)
		skin_panel = false
		if alive:
			var bag = ["796346","4b392f","414e49","766543"][look]
			var liner=["74634f","405940","833f2d","544739"][look]
			form(liner,[[1.394,.175,.134],[1.429,.177,.148],[1.47,.146,.122],[1.496,.132,.111],[1.503,.113,.094]],Vector3(0,0,.025),Vector3.ZERO,24)
			if look==2:
				patch(liner,0,1.46,.119,.376,.214,.206,0,0,22)
				patch("413731",0,1.524,.119,.264,.094,.119,0,0,20)
			for side in [-1,1]:
				patch(liner,side*.076,1.364,-.153,.069,.178,.024,-side*.43)
				patch("a79773",side*.067,1.31,-.17,.008,.17,.009)
				patch("473834",side*.09,1.102,-.143,.109,.106,.032)
				patch(liner,side*.09,1.146,-.162,.124,.034,.019)
				if look==0:
					for j in 5: patch("54423b",side*.082,1.065+j*.061,-.153,.124,.009,.012)
					for j in 3: patch("a28467",side*(.039+.038*j),1.215,-.157,.007,.35,.011)
			for j in 10: patch("aa9874",0,1.007+j*.035,-.159,.014,.017,.012)
			tailored_edge = true
			form(bag,[[.944,.116,.083],[.987,.203,.123],[1.27,.215,.143],[1.4,.195,.132],[1.45,.147,.107],[1.458,.02,.024]],Vector3(0,0,.218))
			patch("443729",0,1.15,.344,.356,.294,.135)
			patch(bag,0,1.188,.369,.349,.231,.117)
			tailored_edge = false
			patch("343d36",0,1.38,.288,.434,.123,.203)
			form("302e28",[[1.053,.009,.011,-.151],[1.241,.01,.01,-.163],[1.361,.01,.01,-.172],[1.391,.01,.01,-.148]])
			for tooth in 16:
				patch("94856d",0,1.218+tooth*.009,-.171-tooth*.00064,.011,.004,.006)
			patch("827760",.003,1.31,-.186,.012,.036,.008,.18)
			for s in [-1,1]:
				patch("302d25",s*.133,1.226,.401,.037,.291,.036)
				patch("be9765",s*.133,1.23,.422,.046,.056,.024)
				patch("6a553b",s*.152,1.4,.292,.034,.167,.227)
				# Continuous webbing over the shoulder, with binding and a buckle.
				var edge = Vector3(s*.154,0,0)
				form("39362d",[[1.064,.029,.012,-.091],[1.158,.031,.019,-.127],[1.296,.034,.019,-.143],[1.383,.036,.021,-.131],[1.428,.035,.028,-.074],[1.446,.034,.072,-.014],[1.454,.03,.043,-.012]],edge,Vector3.ZERO,16)
				for inset in [-.023,.023]:
					form("786b52",[[1.208,.0015,.002,-.149],[1.296,.0015,.002,-.158],[1.383,.0015,.002,-.147],[1.447,.0015,.002,-.113]],edge+Vector3(inset,0,0),Vector3.ZERO,6)
				for bar in [1.293,1.331]:
					patch("70634c",s*.154,bar,-.164,.078,.009,.013)
				for inset in [-.032,.032]:
					patch("70634c",s*.154+inset,1.312,-.163,.01,.046,.014)
				patch("252724",s*.154,1.312,-.163,.063,.028,.014)
				if look in [1,3] or (s<0 and look==2):
					tailored_edge = true
					patch("524d36",s*.106,1.135,-.14,.149,.132,.059,0,0,16)
					patch("393927",s*.111,1.17,-.168,.135,.046,.024,0,0,14)
					patch("8c8167",s*.111,1.164,-.18,.015,.015,.009)
					tailored_edge = false
				tailored_edge = true
				patch("514637",s*.21,.986,.014,.066,.116,.142)
				patch("433c30",s*.21,1.018,.014,.074,.032,.146)
				tailored_edge = false
			# Shape the opened jacket around the throat, leaving space below
			# the jaw for the photographed neck and collar.
			# A folded cloth collar runs up from the zipper and tapers into the neck.
			form("333536",[[1.399,.154,.131],[1.436,.136,.112],[1.466,.106,.089],[1.488,.067,.064]],Vector3(0,0,-.014),Vector3.ZERO,28)
			for side in [-1,1]:
				lapel(side,c)
			# Small distinct silhouettes remain legible from the overhead camera.
			if look==0:
				form("91462e",[[1.421,.153,.128],[1.443,.162,.14],[1.476,.12,.13],[1.502,.095,.092],[1.508,.075,.08]],Vector3(0,0,-.019),Vector3(0,0,.075),24)
				patch("ae5632",-.062,1.359,-.17,.074,.204,.038,-.32)
			elif look==1:
				for h in [1.155,1.257]:
					form("ab985f",[[h,.23,.164],[h+.022,.234,.178]],Vector3.ZERO,Vector3.ZERO,24)
			elif look==2:
				tailored_edge = true
				for j in 4:
					patch("313834",-.094+.064*j,1.19,-.165,.065,.171,.071,0,0,12)
					patch("88765c",-.094+.064*j,1.215,-.202,.052,.039,.012)
				tailored_edge = false
			else:
				form("394145",[[1.364,.208,.132],[1.406,.221,.157],[1.46,.155,.13],[1.494,.092,.089]],Vector3(0,0,.05),Vector3.ZERO,24)
			if i in [1,4,8]:
				patch("504735",0,1.44,.113,.33,.15,.217,0,0,24)
			patch("bfa977",0,1.17,.425,.15,.063,.016)
			# Four packs with different top silhouettes and straps.
			var trim=["d8a14c","779e94","d5c6a1","a24b39"][i%4]
			for side in [-1,1]:
				if look in [0,2]:
					patch(trim,side*.086,1.353,-.157,.089,.024,.018)
					patch("353935",side*.086,1.331,-.153,.089,.015,.016)
				patch(trim,side*.127,1.312,.436,.043,.026,.016)
				patch(trim,side*.185,1.117,.288,.046,.12,.076)
			if i%3==0:
				patch("434942",.203,1.19,.35,.09,.195,.089,0,0,12)
				patch(trim,.203,1.296,.35,.063,.028,.063,0,0,12)
			var roll = ["657463","885034","5b6668","b69964"][look]
			if look in [0,3]:
				patch(roll,0,1.433,.31,.488,.154,.163,0,0,16)
				for s in [-1,1]: patch("353028",s*.116,1.436,.31,.038,.167,.181)
			elif look==1:
				patch("6d7569",.197,1.235,.248,.114,.226,.123,0,0,14)
				patch("363933",.197,1.347,.248,.065,.044,.064)
			else:
				patch("303737",-.151,1.363,.328,.102,.196,.092)
				patch("242a2a",-.168,1.50,.338,.012,.157,.012)
				for j in 3: patch("8c9181",-.15,1.37+j*.016,.372,.064,.006,.011)
			# A rolled rain cover, webbing and clipped torch move with the coat.
			for side in [-1,1]:
				patch("433b31",side*.129,1.18,.431,.029,.24,.022)
				patch("b39f78",side*.129,1.148,.448,.053,.044,.016)
			patch("313937",-.213,1.188,.333,.071,.214,.068,0,0,12)
			patch("d3b982",-.213,1.30,.333,.087,.043,.082,0,0,12)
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
	if alive and i>=12: coat.material_override.set_shader_parameter("faces",cast.ARRIVALS)

func face(body,skin,i,alive):
	var head = MeshInstance3D.new()
	head.mesh = cast.sculpt(i,alive)
	if alive: head.material_override = head.mesh.surface_get_material(0).duplicate()
	head.name = "Head"
	body.add_child(head)
	head.position = Vector3(0,1.624,-.052)
	head.scale = (Vector3(1.10+.014*(i%4),1.048,1.075) if alive else Vector3(1.181,1.069,1.102))/lerpf(1.,cast.SHAPE[i][0],.63)
	var key = "hair"+str(i)+str(alive)
	if not pieces.has(key):
		start()
		for s in [-1,1]:
			if i in [3,5,19,22]: continue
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
		if alive and cut not in ["bare","buzz","crew","fade","undercut","rows"] and i%3==1:
			patch(cast.HAIR[i],0,.024,.109,.108,.104,.114,0,0,16)
			patch("744736",0,.024,.085,.094,.091,.022,0,0,16)
		if cut not in ["bare","buzz","crew","fade","undercut","rows"]:
			# Layers sweep from the crown down to the nape, leaving the
			# brows and the photographed hairline unobstructed.
			var loose = cut in ["bob","loose","long"]
			var wave = cut in ["wave","curl","bun","long"]
			var curl = .01 if wave else .004
			# Locks across the parting add volume to the crown.
			for strand in 19:
				var side = (strand-9)*.095
				var span = width*side
				var y = high*sqrt(1.-side*side)
				var lift = .024 if wave else .012
				var drift = .022 if cut in ["wave","bob"] else -.007
				if cut=="pixie": drift = -.044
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
				if cut=="long":
					end.z += .024*cos(2.4*j)
					end.y -= .098+.023*t
					end.z += .018
					end.x *= .92
				if cut=="pixie": end.y += .028
				lock_strand(root,mid,end,tint,.025 if loose else .017 if wave else .013,10,curl,j)
			if cut in ["bun","silver","tied","tail","streak"]:
				var at = Vector3(.0,.088,.105) if cut=="bun" else Vector3(0,.004,.119)
				for j in 16:
					var a = j*2.4
					var tuft = at+Vector3(cos(a)*.036,sin(a)*.035,.008*cos(3*a))
					patch(shade*(.83+.2*sin(a)),tuft.x,tuft.y,tuft.z,.063,.064,.079,a,0,10)
				if cut in ["tail","tied"]:
					for j in 15:
						var x = sin(j*2.4)*.032
						lock_strand(at,at+Vector3(x,-.081,.056),at+Vector3(x-.035,-.237+.025*cos(j),.02),shade*(.78+.21*sin(j)),.014,9,.004,j)
			if cut in ["loose","bob","silver","tied","tail","bun","streak","braid","long"]:
				for s in [-1,1]:
					for j in 5:
						var d = s*(width+.002*j)
						lock_strand(Vector3(d*.45,.098,-.039),Vector3(d,.038,-.058),Vector3(d*1.1,-.093-.013*j,-.04+.008*j),shade*(.7+.13*j),.0028,9,.006,j)
		if i>=12: signature(i,cut,width,high,shade)
		if not alive: patch("733831",.052,-.034,-.081,.028,.067,.012,-.43)
	finish(head,key)

# Contours read from the top-down camera. All locks are baked into the
# cached head attachment, including the strands crossing each other.
func signature(i,cut,r,h,c):
	if cut=="braid":
		for j in 12:
			var t = j/11.
			var pos = Vector3(-.112*sin(t*1.72),.025-.245*t,.105-.067*t*t)
			for side in [-1,1]:
				patch(c*(.91+.16*sin(j*3.)),pos.x+side*.012,pos.y,pos.z+side*.007*cos(PI*j),.037-.014*t,.059-.018*t,.046-.014*t,side*.68,0,10)
		patch("a37f4c",-.11,-.201,.046,.048,.014,.046)
	if cut in ["crew","fade","undercut"]:
		# A continuous hair mass below the locks prevents gaps at the hairline.
		form(c,[[h*.26,r*.88,.087],[h*.5,r*.94,.094],[h*.73,r*.76,.075],[h*.91,r*.51,.053],[h*1.045,r*.18,.022],[h*1.052,.006,.008]],Vector3(0,0,.023),Vector3.ZERO,28)
		for j in 86:
			var a = 2.4*j
			var d = .94*sqrt((j+.5)/86.)
			var f = Vector3(r*d*cos(a),h*sqrt(1.-d*d),.012+.101*d*sin(a))
			var rise = .004 if cut=="crew" else .018
			var tint = c*(.78+.31*cos(j*15.))
			if cut=="fade":
				lock_strand(f-Vector3.UP*.019,f+Vector3(.008,.016,-.003),f+Vector3(.011,.007,.023),tint,.015,6,.002,j)
			else: lock_strand(f-Vector3.UP*.015,f+Vector3(.008,rise,-.004),f+Vector3(.016,rise*.72,.036),tint,.014,6,.003,j)
	if cut=="rows":
		for j in range(-5,6):
			var y = h*sqrt(1.-.03*j*j)
			var x = .17*j*r
			lock_strand(Vector3(x,.58*y,-.066),Vector3(x,1.58*y,.004),Vector3(x*.48,.068,.104),c*(1.05+.18*sin(j)),.0085,14,.002,j)
			lock_strand(Vector3(x,-.027,.071),Vector3(x,.033,.146),Vector3(0,.094,.106),c,.009,10,.002,j)
		for j in 23:
			var a = j*2.4
			patch(c*(1.+.31*sin(a)),.042*sin(a),.117+.033*cos(a),.092+.026*sin(a*2),.055,.059,.066,a,0,12)
	if cut=="streak" or cut=="pixie":
		for j in 7:
			var x = -.037+j*.004
			var tint = Color("b8b2a8") if cut=="streak" else c*1.12
			lock_strand(Vector3(x,.054,-.071),Vector3(x-.023,h*1.6,.002),Vector3(.01+x*.6,.046,.108),tint*(.83+.18*sin(j)),.006,14,.002,j)
	if cut=="bare":
		for side in [-1,1]:
			for j in 10:
				var y = -.02+.006*j
				lock_strand(Vector3(side*r,y,-.014),Vector3(side*r*1.07,y+.03,.068),Vector3(side*.026,y,.122),c*(.85+.12*sin(j)),.006,8,.002,j)
			lock_strand(Vector3(0,-.055,-.099),Vector3(side*.043,-.058,-.096),Vector3(side*.038,-.093,-.079),c,.011,10,.003,side)
	if i==21:
		for j in 23:
			var a = j*2.4
			patch(c*(1.+.24*sin(a)),.062*sin(a),.088+.014*cos(2*a),.014+.067*cos(a),.042,.051,.043,a)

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
					patch("383631" if alive else skin,0,-.012,0,.079,.137,.101,0,0,14)
					for digit in 4:
						patch("584e41" if alive else skin,-side*.005,.042-.026*digit,-.044,.066-.004*digit,.025,.035,0,0,8)
					patch("554533" if alive else skin,-side*.032,.018,-.031,.046,.072,.067)
				else:
					# Arm solver stretches the local Z axis between joints.
					var c = dye if alive or part==0 else skin
					var axis = Vector3(PI/2,0,0)
					form(c,[[-.5,.03,.03],[-.477,.281,.276],[-.436,.447,.415],[-.37,.549,.526],[-.297,.561,.569],[-.232,.538,.557],[-.165,.519,.532],[-.078,.491,.521],[.018,.473,.487],[.094,.45,.463],[.122,.493,.492],[.149,.444,.449],[.219,.458,.477],[.31,.405,.432],[.389,.399,.399],[.423,.419,.406],[.456,.349,.353],[.5,.01,.01]],Vector3.ZERO,axis,16)
					if alive:
						form("8c723e" if part==0 else "2d2c28",[[.304,.435,.438],[.339,.428,.431]],Vector3.ZERO,axis)
				if part==0 and alive:
					form("483f33",[[-.092,.519,.533],[.012,.485,.504]],Vector3.ZERO,Vector3(PI/2,0,0))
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
