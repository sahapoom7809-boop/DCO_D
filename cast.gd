extends RefCounted

const ATLAS = preload("res://survivors.jpg")
# Centre line, eyes, chin and cheek radius in a 362 px photograph.
const MARKS = [
	[185,134,277,88],[547,146,272,79],[908,129,272,86],[1274,142,269,78],
	[188,477,620,85],[550,479,613,82],[907,469,615,84],[1278,481,617,85],
	[188,863,990,84],[548,854,997,84],[915,862,990,82],[1276,840,1006,89]]
const HAIR = ["665e55","241e1c","1e1b1b","744129","2a211d","1e1b1b","493731","ada392","211b19","604b39","211c1b","201c1b"]
const SKIN = ["a07660","80533a","ae7e62","c3947a","98674c","b18a69","6c4536","b48970","945e45","bb886e","ad7958","8e634b"]
const WOMEN = [1,3,5,7,8,10]
const NAMES = [
	["โคล","อีธาน","โนอาห์","ลูคัส","เจค","แจ็ค","เรย์","ลีโอ","ไมลส์","โลแกน","เวส","ไคล์","เอริค","เคน","โอเวน","ดีแลน","เฮนรี","เลียม"],
	["ไอวี่","มีอา","โซอี้","สกาย","เคท","ฮาร์เปอร์","มอร์แกน","ลูซี่","แอช","โนรา","อีฟ","ซาราห์","เอวา","คลารา","อเล็กซ์","ไมล่า","ลิลลี่","เกรซ"]]

static func assign(people,run_seed):
	var rng = RandomNumberGenerator.new()
	rng.seed = run_seed+678
	var names = NAMES.duplicate(true)
	var pool = range(12)
	for role in people.size():
		var bio = people[role]
		var i = pool.pop_at(rng.randi_range(0,pool.size()-1))
		bio.face = i
		bio.job = [5,4,1,2,3,0][bio.perk] if role==0 or role>=8 else [0,3,5,2,0,1,4][role-1]
		bio.roll = posmod(run_seed*31+i*43+role*17,997)
		bio.keen = bio.roll%5
		bio.weak = (bio.keen+1+int(bio.roll/5)%4)%5
		bio.height = SHAPE[i][0]
		var available = names[int(i in WOMEN)]
		bio.name = available.pop_at(rng.randi_range(0,available.size()-1))

static func picture(canvas,i,r):
	var dim = minf(r.size.x,r.size.y)
	var dest = Rect2(r.get_center()-Vector2.ONE*dim*.5,Vector2.ONE*dim)
	canvas.draw_rect(r,Color("131c1e"))
	canvas.draw_texture_rect_region(ATLAS,dest,Rect2(Vector2(i%4,int(i/4))*362+Vector2.ONE,Vector2(360,360)))
	for s in [-1,1]:
		var fade = mini(28,int(dim*.14))
		for j in fade:
			var x = dest.position.x+j if s==-1 else dest.end.x-j-1
			canvas.draw_rect(Rect2(Vector2(x,dest.position.y),Vector2(1,dim)),Color("131c1e")*Color(1,1,1,1-float(j)/fade))

# The same landmarks drive the 3-D mesh and the portraits. Blend temples into
# the scalp so the photo never wraps its backdrop around the back of the head.
var cache = {}
var material = ShaderMaterial.new()
func _init():
	material.shader = preload("res://skin.gdshader")
	material.set_shader_parameter("faces",ATLAS)

# Per-person widths in source pixels at chin, jaw, mouth, cheek,
# eyes, temple, hairline, crown and apex. This projection keeps the
# spacing of features constant instead of stretching the face to fit.
const OUTLINES = [
	[0,43,71,83,88,91,96,75,0], [0,37,64,75,81,83,88,73,0],
	[0,39,71,81,87,91,89,69,0], [0,33,58,71,78,81,87,68,0],
	[0,48,73,82,86,93,94,76,0], [0,38,66,78,84,90,99,78,0],
	[0,46,72,83,86,88,78,59,0], [0,38,64,79,84,88,85,65,0],
	[0,37,68,79,84,86,90,68,0], [0,43,70,79,85,92,89,64,0],
	[0,34,65,77,83,87,89,65,0], [0,49,74,86,85,92,93,78,0]]
const JAW = [282,272,273,268,622,615,615,619,990,998,990,1007]
const CROWN = [143,161,139,151,126,142,106,130,149,131,148,131]
const NOSE = [1.03,.83,.94,.89,1.07,.91,.9,1.04,.96,1.0,.87,1.14]
const CUT = ["wave","bun","crop","loose","curl","bob","bare","silver","tied","buzz","tail","curl"]
# Heights and independent measurements for the skeleton and garment surfaces.
# Stature, shoulders, waist, hips, torso depth, arm and leg girth.
const SHAPE = [
	[1.00,1.07,1.17,1.04,1.12,1.01,1.06],
	[.971,.90,.85,1.02,.92,.85,.99],
	[1.03,1.01,.92,.91,.97,.98,.91],
	[.927,.82,.76,.91,.84,.76,.86],
	[.984,1.12,1.21,1.10,1.17,1.15,1.12],
	[.942,.87,1.01,1.06,1.04,.92,1.02],
	[1.09,1.16,.96,1.01,1.13,1.21,1.1],
	[.913,.80,.92,.95,.91,.75,.89],
	[.966,.91,.92,1.10,.99,.89,1.06],
	[1.054,1.06,.88,.93,.94,1.06,.91],
	[.948,.84,.80,.92,.86,.8,.88],
	[1.028,1.1,1.09,1.05,1.09,1.11,1.05]]
const FRAME = ["ไหล่กว้าง","คล่องตัว","สูงโปร่ง","ตัวเล็ก","ล่ำสัน","สมส่วน","สูงล่ำ","เล็กบาง","สันทัด","สูงกระชับ","เพรียว","กำยำ"]

func section(i,h):
	# Round off the chin and crown with elliptical end caps. A spline
	# driven by zero-width end rings would otherwise produce sharp tips.
	if absf(h)>.75:
		var near = OUTLINES[i][1 if h<0 else 7]
		var u = (absf(h)-.75)*4.
		return near*sqrt(maxf(0.,1.-pow(u,1.27 if h<0 else 1.62)))
	var t = clampf((h+1.)*4.,0.,8.)
	var j = mini(7,int(t))
	var a = OUTLINES[i]
	return cubic_interpolate(float(a[j]),float(a[j+1]),float(a[maxi(0,j-1)]),float(a[mini(8,j+2)]),t-j)

func unit(i):
	return .00096*clampf(135./(JAW[i]-MARKS[i][1]),.89,1.08)

func sculpt(i,alive):
	var key = i if alive else i+12
	if cache.has(key): return cache[key]
	var m = MARKS[i]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var scale_px = unit(i)
	var segments = 48
	var rows = 40
	for j in rows+1:
		var h = sin((float(j)/rows-.5)*PI)
		var radial = sqrt(maxf(0.,1.-h*h))
		var span = section(i,h)
		var py = h*(CROWN[i] if h>0 else JAW[i]-m[1])
		for k in segments:
			var theta = TAU*k/segments
			var front = cos(theta)
			var lateral = sin(theta)
			var u = lateral*span/m[3]
			var x = lateral*span*scale_px
			var y = py*scale_px*(.955 if h<0 else .97)
			var jaw = smoothstep(.32,1.,-h)
			var z = .014-.068*jaw-.104*radial*front
			var mask = smoothstep(.08,.77,front)
			var nose = exp(-u*u*44.-pow((h+.31)*5.3,2.))
			var bridge = exp(-u*u*65.-pow((h+.10)*3.8,2.))
			var socket = exp(-pow((absf(u)-.4)*5.,2.)-h*h*110.)
			var lips = exp(-u*u*10.-pow((h+.59)*9.,2.))
			var chin = exp(-u*u*5.-pow((h+.84)*6.,2.))
			z -= mask*(NOSE[i]*(.022*nose+.011*bridge)-.006*socket+.006*lips+.012*chin+.009*jaw)
			var cheeks = exp(-pow((absf(u)-.56)*4.6,2.)-pow((h+.21)*5.2,2.))
			var ridge = exp(-pow((absf(u)-.39)*4.,2.)-pow((h-.132)*11.,2.))
			z -= mask*(.006*cheeks+.0045*ridge)*(1.0 if i in WOMEN else 1.23)
			var hairline = .65-.89*(1.-maxf(0,front))-.28*maxf(0,-front)+.04*sin(6*theta+i)
			var hair = smoothstep(hairline-.06,hairline+.06,h)
			if i==6: hair = 0.
			if i in [0,4,6,11]:
				var beard = smoothstep(.34,.79,-h+absf(u)*.37)*smoothstep(-.28,.3,front)
				hair = maxf(hair,beard)
				z -= .009*beard*maxf(front,0.)*radial
			if i not in [6,9]:
				var curl = (.004+.002*cos(19*theta+10*h))*(1.6 if i in [0,1,4,11] else 1.)
				z -= front*radial*hair*curl
			var col = Color(SKIN[i]).lerp(Color(HAIR[i])*(.92+.07*cos(theta*37+h*14)),hair)
			var rim = smoothstep(-.05,.43,front)*(1.-smoothstep(.982,1.,absf(h)))
			var top = int(i/4)*362+18
			var v = m[1]-py
			col.a = rim*smoothstep(top,top+17,v)
			st.set_color(col)
			st.set_uv(Vector2(m[0]-lateral*span,maxf(v,top))/ATLAS.get_size())
			st.set_uv2(Vector2(1 if alive else 0,h))
			st.add_vertex(Vector3(x,y,z))
			if j:
				var b = j*segments+k
				var c = j*segments+(k+1)%segments
				for q in [b-segments,c-segments,b,c-segments,c,b]: st.add_index(q)
	st.generate_normals()
	var mesh = st.commit()
	mesh.surface_set_material(0,material)
	cache[key] = mesh
	return mesh
