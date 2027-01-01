extends RefCounted

# Closed cross sections in vehicle coordinates. UV.x is a material index
# (paint, rubber, glass, metal, lamps). All rigid trim shares one surface.
const BLACK = "20272a"
const CHROME = "a4aaab"
const GLASS = "264250"
const N = 48
var bodies = {}
var wheel_mesh
var material = ShaderMaterial.new()
var st
var count = 0

func _init():
	material.shader = preload("res://motor.gdshader")

func start():
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	count = 0

func finish():
	var mesh = st.commit()
	mesh.surface_set_material(0,material)
	st = null
	return mesh

func vertex(p,normal,color,kind):
	st.set_normal(normal)
	st.set_color(color)
	st.set_uv(Vector2(kind,0))
	st.add_vertex(p)
	count += 1

func join_ring(i,n):
	var b = count-1
	var c = b-i+(i+1)%n
	for idx in [b-n,b,c-n,c-n,b,c]: st.add_index(idx)

func curve(x,power):
	return signf(x)*pow(absf(x),power)

# Rows are height, half width, leading and trailing z, corner exponent.
func point(row,i):
	var a = TAU*i/N
	return Vector3(row[1]*curve(sin(a),row[4]),row[0],lerpf(row[2],row[3],.5+.5*curve(cos(a),row[4])))

func shell(rows,c,kind=0):
	for j in rows.size():
		for i in N:
			var along = point(rows[j],(i+1)%N)-point(rows[j],(i+N-1)%N)
			var rise = point(rows[mini(j+1,rows.size()-1)],i)-point(rows[maxi(j-1,0)],i)
			vertex(point(rows[j],i),along.cross(rise).normalized(),Color(c),kind)
			if j: join_ring(i,N)

# Tapered trim, handrails and wheel rims.
func bar(a,b,r,c,kind=1,n=8,end_radius=-1.):
	var axis = a.direction_to(b)
	var ref = Vector3.UP if absf(axis.y)<.91 else Vector3.RIGHT
	var v = axis.cross(ref).normalized()
	var r2 = r if end_radius<0 else end_radius
	for j in 4:
		for i in n:
			var radial = v.rotated(axis,i*TAU/n)
			var normal = -axis if j==0 else axis if j==3 else radial
			var size = [0.,r,r2,0.][j]
			vertex((a if j<2 else b)+radial*size,normal,Color(c),kind)
			if j: join_ring(i,n)

func wheel():
	start()
	for s in [-1,1]:
		var x = s*.741
		bar(Vector3(x-.108,0,0),Vector3(x+.108,0,0),.319,"191b1d",1,28)
		var side = Vector3(s,0,0)
		var p = side*.839
		bar(p,p+side*.039,.313,"28282a",1,28,.283)
		bar(p+side*.036,p+side*.043,.211,CHROME,3,24,.203)
		bar(p+side*.042,p+side*.051,.18,BLACK,1,24)
		for j in 7:
			var v = Vector3.UP.rotated(Vector3.RIGHT,j*TAU/7)
			bar(p+side*.055+v*.046,p+side*.048+v*.184,.029,"9c9d95",3,6,.017)
		bar(p+side*.049,p+side*.083,.078,"6b7375",3,12,.056)
	return finish()

func panels(model,paint,cut=false):
	var k=preload("res://motor75.gd").SHAPE[model]
	start()
	var sedan = k==1
	var van = k==2
	var suv = k==3
	var waist = [.812,.724,.883,.87][k]
	var top = [1.41,1.223,1.825,1.57][k]
	var front = [-.81,-.92,-1.13,-.88][k]
	var rear = [.35,1.183,1.436,1.376][k]
	var a = front+[.32,.57,.355,.386][k]
	var b = rear-[.084,.58,.044,.19][k]
	var width = [.684,.624,.728,.691][k]
	var hood = waist-.072
	var lip = top-.065
	shell([[.174,.62,-1.33,1.32,.35],[.22,.758,-1.45,1.43,.31],[.338,.777,-1.47,1.48,.32]],BLACK,1)
	shell([[.244,.729,-1.409,1.402,.28],[.308,.8,-1.487,1.476,.31],[.426,.811,-1.509,1.506,.31],
		[hood-.082,.823,-1.491,1.471,.32],[hood,.814,-1.442,1.429,.32],[waist-.017,.762,-1.319,1.36,.37],
		[waist,.686,-1.19,1.28,.39],[waist+.022,.004,-.1,.1,.79]],paint)
	shell([[waist-.074,.78,front-.02,rear+.02,.29],[waist+.025,.769,front,rear,.29]],BLACK,1)
	if not cut:
		shell([[waist+.024,.766,front,rear,.29],[lip-.035,width+.008,a-.029,b+.02,.34],[lip,width,a,b,.34]],GLASS,2)
		shell([[lip-.022,width+.009,a-.026,b+.029,.34],[lip+.013,width+.019,a-.015,b+.021,.34],
			[top-.013,width-.035,a+.057,b-.044,.37],[top+.009,width-.131,a+.122,b-.108,.4],
			[top+.031,.001,(a+b)*.5-.002,(a+b)*.5+.002,.5]],paint)
	for s in [-1,1]:
		var x = s*.827
		var bottom = Vector3(s*.738,waist,front+.102)
		var upper = Vector3(s*(width-.027),lip,a+.071)
		bar(bottom,upper,.045,paint,0)
		bar(Vector3(s*.724,waist,rear-.081),Vector3(s*(width-.031),lip,b-.065),.059,paint,0)
		bar(Vector3(s*.765,waist+.019,front+.212),Vector3(s*.765,waist+.019,rear-.17),.014,CHROME,3)
		if k!=0:
			bar(Vector3(s*.77,waist,.052),Vector3(s*width,lip,.069),.045,BLACK)
			if suv: bar(Vector3(s*.766,waist,.733),Vector3(s*width,lip,.698),.041,paint,0)
		bar(bottom+Vector3(0,.064,.113),Vector3(s*.892,waist+.12,front+.186),.026,BLACK)
		bar(Vector3(s*.843,waist+.139,front+.197),Vector3(s*.911,waist+.14,front+.21),.061,paint,0,10,.047)
		for z in ([-.092,.62] if sedan or suv else [-.103]):
			bar(Vector3(x,hood-.063,z),Vector3(x,hood-.063,z+.132),.016,CHROME,3)
			bar(Vector3(x*.979,.361,z+.173),Vector3(x*.993,hood,z+.161),.006,BLACK,1,5)
		# Arches follow the axle radius, with contrasting inset and rolled lip.
		for z in [-.946,.946]:
			for j in 12:
				var u = Vector3.UP.rotated(Vector3.RIGHT,(j-6)*PI/12)
				var v = Vector3.UP.rotated(Vector3.RIGHT,(j-5)*PI/12)
				var pivot = Vector3(x,.31,z)
				bar(pivot+u*.343,pivot+v*.343,.042,BLACK,1,6)
				bar(pivot+u*.389,pivot+v*.389,.025,BLACK if suv else paint,1 if suv else 0,6)
		bar(Vector3(x,.309,-.582),Vector3(x,.309,.582),.045,BLACK)
		bar(Vector3(s*.398,hood+.061,-1.342),Vector3(s*.526,waist+.011,front),.013,paint,0)
		# Separate lens housings, indicator and driving lamps.
		var y = hood-.081
		bar(Vector3(.379*s,y,-1.487),Vector3(.695*s,y+.018,-1.414),.087,BLACK,1,10,.074)
		for j in 2:
			var f = Vector3(s*(.456+j*.129),y+.007*j,-1.521+.024*j)
			bar(f,f+Vector3.FORWARD*.046,.061,"fff0c6",4,14,.052)
		bar(Vector3(.67*s,y,-1.441),Vector3(.699*s,y,-1.452),.055,"ed871c",4)
		bar(Vector3(.485*s,y,1.477),Vector3(.699*s,y+.034,1.414),.083,"ce3021",4)
		bar(Vector3(.488*s,.312,-1.506),Vector3(.693*s,.327,-1.447),.042,CHROME,3)
		if k==0:
			bar(Vector3(s*.706,waist+.09,.343),Vector3(s*.706,waist+.09,1.415),.082,paint,0)
			bar(Vector3(s*.716,waist+.17,.328),Vector3(s*.716,waist+.17,1.431),.033,BLACK)
		if model==2 and not cut:
			for j in 2:
				var sy = waist+.178+j*.456
				bar(Vector3(.78*s,sy,.711-.054),Vector3(.78*s,sy,.711+.054),.033,BLACK)
			bar(Vector3(.825*s,.559,-1.153),Vector3(.825*s,.559,1.204),.045,"b83828",0)
			bar(Vector3(.021*s,top+.101,-.46),Vector3(.578*s,top+.101,-.46),.077,"3885ce" if s<0 else "df392a",4)
		if suv and not cut:
			bar(Vector3(.564*s,top+.109,-.41),Vector3(.564*s,top+.109,1.128),.038,BLACK)
			for z in [-.32,.98]: bar(Vector3(.564*s,top-.008,z),Vector3(.564*s,top+.11,z),.033,CHROME,3)
	for j in 4:
		bar(Vector3(-.365,.393+j*.064,-1.502),Vector3(.365,.393+j*.064,-1.502),.044,BLACK)
		bar(Vector3(-.355,.396+j*.064,-1.547),Vector3(.355,.396+j*.064,-1.547),.011,CHROME,3)
	bar(Vector3(0,.492,-1.549),Vector3(0,.492,-1.57),.068,CHROME,3,6)
	bar(Vector3(-.65,.29,1.47),Vector3(.65,.29,1.47),.059,"676968",3)
	if k==0:
		for j in range(-5,6): bar(Vector3(j*.116,.832,.359),Vector3(j*.116,.832,1.369),.063,"373637" if j%2 else "494746")
		bar(Vector3(-.689,.895,1.365),Vector3(.689,.895,1.365),.096,paint,0)
	if model==2 and not cut:
		shell([[waist-.053,.795,-.105,1.459,.22],[lip,.753,-.091,1.42,.23],[top,.71,-.033,1.38,.24],[top+.013,.03,.6,.7,.5]],paint)
		for i in [-1,0,1]:
			var off = i*.067
			bar(Vector3(off,top+.029,.012),Vector3(off,top+.029,.864),.038,"ae3025",0)
			bar(Vector3(-.426,top+.03,.438+off),Vector3(.426,top+.03,.438+off),.038,"ae3025",0)
			for s in [-1,1]:
				bar(Vector3(s*.795,1.283+off,.368),Vector3(s*.795,1.283+off,1.054),.037,"ae3025",0)
				bar(Vector3(s*.795,.946,.711+off),Vector3(s*.795,1.62,.711+off),.037,"ae3025",0)
	if suv:
		for j in 4:
			bar(Vector3(-.572,top+.094,j*.405-.27),Vector3(.572,top+.094,j*.405-.27),.029,BLACK)
		bar(Vector3(0,1.,1.276),Vector3(0,1.,1.535),.337,BLACK,1,28)
		bar(Vector3(0,1.,1.534),Vector3(0,1.,1.567),.189,CHROME,3,16)
	return finish()

func vehicle(i,paint):
	if not bodies.has(i): bodies[i] = panels(i,paint)
	if wheel_mesh==null: wheel_mesh = wheel()
	var root = MeshInstance3D.new()
	root.mesh = bodies[i]
	for z in [-.946,.946]:
		var axle = MeshInstance3D.new()
		axle.mesh = wheel_mesh
		root.add_child(axle)
		axle.position = Vector3(0,.32,z)
	return root
