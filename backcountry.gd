extends RefCounted

# One mesh per botanical family. Flexible tips are encoded in vertex alpha.
var cache = {}
var wind = ShaderMaterial.new()
var st
var rng = RandomNumberGenerator.new()

func _init():
	wind.shader = preload("res://wind.gdshader")

func begin():
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish():
	var m = st.commit()
	m.surface_set_material(0,wind)
	return m

func blade(root,tip,side,c,bend=.0,flutter=1.0):
	var heart = root.lerp(tip,.46)+Vector3.UP*bend
	var normal = (Vector3.UP+side).normalized()
	for sign_v in [-1,1]:
		var edge = heart+side*sign_v-Vector3.UP*side.length()*.24
		for q in [root,edge,tip]:
			var tint = c*(.57 if q==root else 1.28 if q==tip else .92+.08*sign_v)
			tint.a = .0 if q==root else flutter
			st.set_normal(normal)
			st.set_color(tint)
			st.add_vertex(q)

func foliage(hex):
	if cache.has(hex): return cache[hex]
	begin()
	rng.seed = hex.hex_to_int()
	var base = Color(hex).srgb_to_linear()
	for i in 72:
		var a = i*2.39996
		var v = Vector3(cos(a),rng.randf_range(-.77,1.0),sin(a)).normalized()
		var start = v*rng.randf_range(.12,.399)
		var tangent = v.cross(Vector3.UP).normalized()
		for j in [-1,0,1]:
			var ray = v.rotated(Vector3.UP,j*.72)
			var c = base*(1.02+.48*v.y+rng.randf_range(-.31,.4))
			var end = start+ray*rng.randf_range(.132,.229)
			blade(start,end,tangent*.061,c,.022,.37)
	cache[hex] = finish()
	return cache[hex]

func tree(parent,h,palm):
	var m = MeshInstance3D.new()
	parent.add_child(m)
	m.scale = Vector3.ONE*h
	if not cache.has(palm):
		begin()
		rng.seed = 802
		if palm: fronds()
		else: needles()
		cache[palm] = finish()
	m.mesh = cache[palm]

func needles():
	for ring in 11:
		for branch in 9:
			var a = ring*1.98+branch*.698
			var axis = Vector3(cos(a),0,sin(a))
			var side = axis.cross(Vector3.UP)
			var p = Vector3.UP*(.32+ring*.065)
			var span = (.262-ring*.019)*rng.randf_range(.77,1.12)
			var c = Color(["345344","486642","23473c"][branch%3]).srgb_to_linear()*(.74+ring*.047)
			for j in 8:
				var t = j/8.
				var o = p+axis*t*span-Vector3.UP*.091*t
				var end = o+axis*(.051-t*.017)+Vector3.UP*(.043-.063*t)
				blade(o,end,side*.031,c,.018,.13)
				for s in [-1,1]:
					blade(o,end+side*s*(.065-.039*t),side*.017,c*1.28,.013,.19)

func fronds():
	for j in 17:
		var a = j*2.4
		var axis = Vector3(cos(a),0,sin(a))
		var side = axis.cross(Vector3.UP)
		var c = Color(["668034","376136","4b7a3d"][j%3]).srgb_to_linear()
		var prev = Vector3.UP
		for k in range(1,22):
			var t = k/21.
			var p = axis*t*(.34+j*.012)+Vector3.UP*(1.+t*(.75-j*.029)-.567*t*t)
			blade(prev,p+axis*.023,side*.009,c*1.72,0,.14)
			for s in [-1,1]:
				var edge = side*s*(.092*sin(t*2.91)+.01)
				var tip = p+axis*.067+edge-Vector3.UP*(.046+rng.randf()*.039)
				blade(prev,tip,axis*.015,c*rng.randf_range(.69,1.41),.016,.23)
			prev = p

func verge(w,origin,roof):
	rng.seed = int(origin.x*1127+origin.y*873)
	var green = Color("537435").srgb_to_linear()
	begin()
	for sign_x in [-1,1]:
		for k in 12:
			var x = sign_x*rng.randf_range(2.41,3.148)
			var end = rng.randi_range(4,23)
			for j in end:
				var p = Vector3(x+.066*sin(j*.73+k),2.58-.079*j,3.382+.026*sin(k))
				var c = green*rng.randf_range(.45,1.29)
				for s in [-1,1]:
					var d = Vector3(s*.111,-.13,.037)
					blade(p,p+d,Vector3(.069,s*.041,.011),c,.017,.25)
	var ivy = MeshInstance3D.new()
	roof.add_child(ivy)
	ivy.mesh = finish()
	begin()
	for k in 125:
		var point = Vector3(rng.randf_range(-4.8,4.8),.019,rng.randf_range(-4.46,4.5))
		if abs(point.x)<3.22 and (abs(point.z)<3.24 or abs(point.x)<.95): continue
		if w.highway.has(Vector2i((origin+Vector2(point.x,point.z)).round())) and abs(point.x)>3.6: continue
		for j in 13:
			var ray = Vector3(cos(j*2.4),0,sin(j*2.4))
			var root = point+ray*rng.randf_range(.01,.33)
			var h = rng.randf_range(.114,.44)
			var c = Color(["8f9b48","697d3c","a09147","627542"][k%4]).srgb_to_linear()
			blade(root,root+ray*.157+Vector3.UP*h,ray.cross(Vector3.UP)*.023,c,.055,.97)
	var tuft = MeshInstance3D.new()
	tuft.mesh = finish()
	tuft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(tuft)
	tuft.position = w.pos(origin,.01)
