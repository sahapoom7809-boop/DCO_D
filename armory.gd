extends RefCounted
# Local -Z points along the weapon. Each profile has a rolled bevel and a
# separate polished edge. The same meshes are used in hand, on the pack and in inspection.
var library = {}
var finish = {}
const STEEL = "606b70"
const BLUE = "303a40"
const BLACK = "20282c"
const STOCK = "895034"
const EDGE = "c1c5bb"

func material(key):
	if finish.has(key): return finish[key]
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://gunmetal.gdshader")
	mat.set_shader_parameter("tone",Color(key))
	mat.set_shader_parameter("timber",key in [STOCK,"a66a43"])
	finish[key] = mat
	return mat

func profile(parent,points,width,shade,across=false,offset=0.):
	var key = str([points,width,shade,across,offset])
	var part = MeshInstance3D.new()
	parent.add_child(part)
	if library.has(key):
		part.mesh = library[key]
		return part
	var poly = PackedVector2Array()
	var center = Vector2.ZERO
	for v in points:
		var p = Vector2(v[0],v[1])
		poly.append(p)
		center += p
	center /= points.size()
	var triangles = Geometry2D.triangulate_polygon(poly)
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loops = []
	for step in [-1.,-.7,.7,1.]:
		var ring = []
		for p in poly:
			var q = p.move_toward(center,minf(.004,width*.16)) if absf(step)>.9 else p
			var depth = offset+step*width*.5
			ring.append(Vector3(q.y,depth,-q.x) if across else Vector3(depth,q.y,-q.x))
		loops.append(ring)
	for side in [0,3]:
		for idx in triangles:
			surface.add_vertex(loops[side][idx])
	for a in 3:
		for i in poly.size():
			var j = (i+1)%poly.size()
			for v in [loops[a][i],loops[a+1][i],loops[a+1][j],loops[a][i],loops[a+1][j],loops[a][j]]:
				surface.add_vertex(v)
	surface.generate_normals()
	surface.set_material(material(shade))
	part.mesh = surface.commit()
	library[key] = part.mesh
	return part

func tube(w,t,at,r,h,shade,rot=Vector3(PI/2,0,0)):
	var obj = w.drum(t,at,r,h,shade)
	obj.rotation = rot
	obj.material_override = material(shade)
	return obj

func gun(w,t,k):
	var long = k in ["Shotgun","Rifle","SMG","DMR"]
	var wheel = k=="Revolver"
	var grip = STOCK if wheel or k=="Shotgun" else BLACK
	profile(t,[[-.047,.073],[.033,.065],[.021,.013],[-.008,-.083],[-.062,-.078],[-.068,-.065],[-.032,.022]],.045,grip)
	for i in 7:
		var y = .014-i*.012
		w.block(t,Vector3(0,y,.006+i*.004),Vector3(.047,.003,.045),"66412e" if grip==STOCK else "495052")
	# Rounded guard and curved trigger.
	for i in 8:
		var a = PI*(i+.5)/8.
		w.block(t,Vector3(0,.041-.041*sin(a),-.054+.045*cos(a)),Vector3(.016,.007,.021),BLUE).rotation.x = -a+PI/2
	profile(t,[[.032,.052],[.046,.046],[.047,.026],[.058,.017],[.05,.014],[.038,.021]],.012,STEEL)
	if long:
		if k=="SMG":
			w.block(t,Vector3(0,.085,-.09),Vector3(.08,.106,.36),BLUE)
			w.block(t,Vector3(0,-.05,-.14),Vector3(.05,.23,.062),BLACK)
			w.block(t,Vector3(0,.076,.175),Vector3(.047,.042,.2),STEEL)
			w.block(t,Vector3(0,.027,.27),Vector3(.052,.14,.04),BLACK)
			tube(w,t,Vector3(0,.082,-.322),.021,.175,BLACK)
		elif k in ["Rifle","DMR"]:
			if k=="DMR":
				tube(w,t,Vector3(0,.082,-.713),.023,.21,BLACK)
				tube(w,t,Vector3(0,.161,-.16),.046,.12,STEEL)
			profile(t,[[-.068,.117],[.185,.119],[.207,.082],[.177,.037],[.108,.018],[.079,.042],[-.041,.048]],.067,BLUE)
			profile(t,[[-.068,.1],[-.32,.11],[-.34,.083],[-.338,-.042],[-.268,-.026],[-.204,.034],[-.089,.055]],.061,STOCK)
			profile(t,[[.092,.05],[.155,.048],[.15,-.042],[.179,-.138],[.114,-.151],[.09,-.059]],.044,BLACK)
			for i in 3:
				w.block(t,Vector3(0,-.055,-.109-.014*i),Vector3(.047,.116,.004),STEEL).rotation.x = .09
			profile(t,[[.18,.11],[.37,.105],[.41,.079],[.391,.038],[.27,.023],[.195,.033]],.066,STOCK)
			for j in 7: tube(w,t,Vector3(.0,.082,-.215-.022*j),.006,.068,BLACK,Vector3(0,0,PI/2))
			for j in 2:
				w.block(t,Vector3(0,.13,.013-j*.111),Vector3(.035,.04,.037),STEEL)
			tube(w,t,Vector3(0,.161,-.047),.022,.235,BLACK)
			for j in [-.142,-.108,.039,.062]: tube(w,t,Vector3(0,.161,j),.029,.022,BLUE)
			tube(w,t,Vector3(0,.082,-.422),.014,.43,BLUE)
			tube(w,t,Vector3(0,.082,-.609),.022,.078,BLACK)
			for j in 4: tube(w,t,Vector3(0,.082,-.596-.011*j),.023,.003,STEEL)
		else:
			profile(t,[[-.078,.12],[.164,.109],[.189,.058],[.141,.033],[-.012,.035],[-.077,.068]],.071,STEEL)
			profile(t,[[-.065,.117],[-.151,.087],[-.311,.084],[-.348,.07],[-.343,-.063],[-.213,-.009],[-.13,.034],[-.055,.043]],.067,STOCK)
			for i in 2: tube(w,t,Vector3(0,.086-i*.046,-.393+i*.064),.023,.508-.129*i,BLUE)
			for i in 12: tube(w,t,Vector3(0,.036,-.211-i*.016),.049 if i%2 else .046,.0165,STOCK if i%2 else "a66a43")
			tube(w,t,Vector3(0,.086,-.625),.025,.05,STEEL)
			w.oval(t,Vector3(.0,.115,-.62),Vector3(.012,.014,.012),"c95a2d")
		tube(w,t,Vector3(0,.083,-.65),.014,.006,"0a0c0c")
		w.block(t,Vector3(0,.021,.346),Vector3(.074,.15,.022),BLACK)
		for s in [-1,1]:
			w.block(t,Vector3(s*.035,.092,-.059),Vector3(.006,.032,.094),BLACK)
			w.block(t,Vector3(s*.039,.094,-.047),Vector3(.006,.013,.057),STEEL)
			tube(w,t,Vector3(s*.047,.087,-.029),.011,.027,STEEL,Vector3(0,0,PI/2))
	else:
		if wheel:
			profile(t,[[-.055,.083],[.012,.12],[.085,.118],[.192,.102],[.19,.062],[.092,.064],[.081,.029],[-.029,.041]],.04,STEEL)
			tube(w,t,Vector3(0,.066,-.042),.046,.083,BLUE)
			for j in 6:
				var a = j*TAU/6.
				tube(w,t,Vector3(.042*cos(a),.066+.042*sin(a),-.049),.007,.053,STEEL)
			tube(w,t,Vector3(0,.085,-.146),.019,.11,STEEL)
			w.block(t,Vector3(0,.119,.035),Vector3(.018,.039,.022),BLUE).rotation.x = -.56
		else:
			profile(t,[[-.049,.041],[.119,.037],[.167,.055],[.164,.084],[-.051,.08]],.046,BLACK)
			profile(t,[[-.054,.072],[-.049,.112],[.16,.112],[.186,.102],[.186,.067]],.051,STEEL)
			for j in 7:
				w.block(t,Vector3(.0,.091,.044-j*.006),Vector3(.053,.031,.003),BLUE).rotation.x = -.24
			w.block(t,Vector3(0,.115,.034),Vector3(.039,.015,.02),BLACK)
			w.block(t,Vector3(.026,.099,-.052),Vector3(.002,.022,.041),BLACK)
		tube(w,t,Vector3(0,.084,-.192),.016,.021,BLACK)
		tube(w,t,Vector3(0,.084,-.204),.01,.004,"080a0b")
		w.block(t,Vector3(0,.116,-.17),Vector3(.011,.014,.014),"c68442")
	for z in [-.018,-.05]:
		tube(w,t,Vector3(0,.054,z),.005,.074,STEEL,Vector3(0,0,PI/2))

func blade(w,t,key):
	if key=="Axe":
		profile(t,[[.76,.111],[.86,.111],[.881,-.002],[.862,-.138],[.94,-.264],[.83,-.291],[.709,-.267],[.775,-.128]],.091,"8b3926",true)
		profile(t,[[.914,-.227],[.945,-.27],[.842,-.303],[.7,-.283],[.724,-.229],[.836,-.251]],.067,EDGE,true)
	elif key=="Spade":
		profile(t,[[.804,.033],[.83,.12],[1.024,.112],[1.148,.054],[1.19,0],[1.148,-.054],[1.024,-.112],[.83,-.12],[.804,-.033]],.026,STEEL,true)
		tube(w,t,Vector3(0,0,-.86),.037,.242,BLUE)
	elif key=="Hammer":
		profile(t,[[.34,-.125],[.46,-.125],[.43,-.057],[.432,.043],[.375,.123],[.336,.14],[.387,.035],[.377,-.064]],.082,STEEL,true)
		tube(w,t,Vector3(-.141,0,-.398),.061,.054,EDGE,Vector3(0,0,PI/2))
	elif key=="Machete":
		profile(t,[[.132,-.028],[.55,-.052],[.67,-.027],[.615,.039],[.52,.068],[.131,.027]],.017,STEEL,true)
		profile(t,[[.132,.016],[.525,.05],[.605,.028],[.67,-.027],[.623,.044],[.521,.073],[.132,.03]],.019,EDGE,true)
	else:
		profile(t,[[.12,-.028],[.358,-.027],[.466,-.01],[.393,.031],[.318,.04],[.12,.028]],.016,STEEL,true)
		profile(t,[[.12,.018],[.324,.025],[.389,.018],[.466,-.01],[.398,.031],[.318,.04],[.12,.029]],.017,EDGE,true)
		w.block(t,Vector3(0,0,-.127),Vector3(.138,.035,.021),STOCK)

# Render an enlarged side view on selection. No continuous offscreen pass.
var preview
var camera
var specimen
var current = ""

func inspect(w,key):
	if DisplayServer.get_name()=="headless" or key==current: return
	if preview==null:
		preview = SubViewport.new()
		preview.size = Vector2i(640,414)
		preview.transparent_bg = true
		preview.own_world_3d = true
		preview.msaa_3d = Viewport.MSAA_2X
		w.add_child(preview)
		camera = Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		preview.add_child(camera)
		camera.current = true
		var env = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("e0e6eb")
		env.ambient_light_energy = 1.24
		camera.environment = env
		for j in 2:
			var light = DirectionalLight3D.new()
			preview.add_child(light)
			light.rotation_degrees = Vector3(-38,37 if j else -118,0.)
			light.light_color = Color("ffd6a8") if j==0 else Color("bfdcfe")
			light.light_energy = 1.75
	if specimen!=null: specimen.queue_free()
	current = key
	var ranged = key in w.stock.GUNS
	var model = w.hero.get_node("Gun").get_node(key) if ranged else w.hand_models[key]
	specimen = model.duplicate()
	preview.add_child(specimen)
	specimen.visible = true
	specimen.transform = Transform3D.IDENTITY
	var bounds = AABB()
	for node in specimen.get_children():
		if node is MeshInstance3D: bounds = bounds.merge(node.transform*node.get_aabb())
	var pivot = bounds.get_center()
	camera.position = pivot+Vector3(2.,.54,.54) if ranged else pivot+Vector3(.44,2.,.23)
	camera.look_at(pivot,Vector3.UP if ranged else Vector3.LEFT)
	camera.rotate_object_local(Vector3.BACK,-.27)
	camera.size = maxf(.226,maxf(bounds.size.z*.755,bounds.size.y*1.32))
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	w.hud.queue_redraw()

func panel(w,at,key):
	var ui = w.hud
	var gold = Color("f2c174")
	var ink = Color("18292e")
	var pale = Color("bcd2c9")
	ui.draw_rect(Rect2(at,Vector2(328,378)),ink)
	ui.draw_rect(Rect2(at,Vector2(328,4)),gold)
	w.label_at(at+Vector2(14,41),w.thai(key),23,gold)
	if preview!=null and current==key:
		ui.draw_texture_rect(preview.get_texture(),Rect2(at+Vector2(4,51),Vector2(320,207)),false)
	var i = w.stock.GUNS.find(key)
	var lines
	if i>=0:
		lines = ["ระยะพื้นฐาน   %d ม."%[ [10,14,12,7,9,21][i] ],"ความจุ   %d นัด"%w.stock.CAP[i],w.thai(["Pistol rounds","Rifle rounds","Pistol rounds","Shells","Pistol rounds","Rifle rounds"][i])]
	else:
		var s = w.CLOSE[key]
		lines = ["ระยะ   %.2f ม."%s[0],"ความเสียหาย   %d"%s[1],"ใช้กำลัง   %d"%w.swing_cost(s)]
	for j in 3: w.label_at(at+Vector2(16,282+34*j),lines[j],19,pale)
