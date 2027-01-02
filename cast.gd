extends RefCounted

const STYLE = ["แสกข้างเป็นคลื่น","มวยสูง","สั้นเก็บข้าง","ลอนปล่อย","หยิกหนา","บ๊อบสั้น","โกนเกรียน","รวบต่ำสีเงิน","มัดปลาย","สั้นติดหนังศีรษะ","หางม้า","หยิกแน่น",
	"เปียเดี่ยวถักต่ำ","หยิกสั้นไล่ข้าง","พิกซีปัดข้าง","ลอนหนาปัดข้าง","เกรียนแซมเทา","เปียติดหนังศีรษะเกล้ามวย","เถิกขาวบาง","บ๊อบระดับคาง","รวบต่ำแซมช่อเงิน","หยิกสีน้ำตาลแดง","ลอนยาวคลุมไหล่","เปิดข้างยกด้านบน"]
const ARRIVALS = preload("res://arrivals.png")
const ATLAS = preload("res://survivors.jpg")
# Centre line, eyes, chin and cheek radius in a 362 px photograph.
const MARKS = [
	[185,134,277,88],[547,146,272,79],[908,129,272,86],[1274,142,269,78],
	[188,477,620,85],[550,479,613,82],[907,469,615,84],[1278,481,617,85],
	[188,863,990,84],[548,854,997,84],[915,862,990,82],[1276,840,1006,89],
	[185, 164, 303, 88], [545, 151, 309, 96], [908, 154, 301, 86], [1276, 153, 304, 92], [182, 506, 656, 91], [545, 521, 664, 90], [906, 499, 646, 99], [1275, 508, 651, 92], [184, 878, 1018, 84], [546, 874, 1024, 86], [909, 875, 1018, 84], [1275, 880, 1021, 92]]
const HAIR = ["665e55","241e1c","1e1b1b","744129","2a211d","1e1b1b","493731","ada392","211b19","604b39","211c1b","201c1b",
	"211c19", "241e1b", "b8a995", "231b19", "68615a", "221b19", "b2aaa0", "251b19", "2b2927", "784530", "34221c", "211e1d"]
const SKIN = ["a07660","80533a","ae7e62","c3947a","98674c","b18a69","6c4536","b48970","945e45","bb886e","ad7958","8e634b",
	"b67f5e", "784732", "bc9077", "996347", "a5775c", "804d36", "c59170", "b27a58", "b9886a", "c88d6d", "aa7156", "ad7553"]
const WOMEN = [1,3,5,7,8,10,
	12, 14, 17, 19, 20, 22]
const NAMES = [
	["โคล","อีธาน","โนอาห์","ลูคัส","เจค","แจ็ค","เรย์","ลีโอ","ไมลส์","โลแกน","เวส","ไคล์","เอริค","เคน","โอเวน","ดีแลน","เฮนรี","เลียม"],
	["ไอวี่","มีอา","โซอี้","สกาย","เคท","ฮาร์เปอร์","มอร์แกน","ลูซี่","แอช","โนรา","อีฟ","ซาราห์","เอวา","คลารา","อเล็กซ์","ไมล่า","ลิลลี่","เกรซ"]]

static func assign(people,run_seed,legacy=false):
	var rng = RandomNumberGenerator.new()
	rng.seed = run_seed+678
	var names = NAMES.duplicate(true)
	var pool = range(12 if legacy else SKIN.size())
	for role in people.size():
		var bio = people[role]
		var i = pool.pop_at(rng.randi_range(12 if role==0 and not legacy else 0,pool.size()-1))
		bio.face = i
		bio.job = [5,4,1,2,3,0][bio.perk] if role==0 or role>=8 else [0,3,5,2,0,1,4][role-1]
		bio.roll = posmod(run_seed*31+i*43+role*17,997)
		bio.keen = bio.roll%5
		bio.weak = (bio.keen+1+int(bio.roll/5)%4)%5
		preload("res://character79.gd").reconcile(bio,role==0 or role>=8)
		bio.height = SHAPE[i][0]
		var available = names[int(i in WOMEN)]
		bio.name = available.pop_at(rng.randi_range(0,available.size()-1))

static func atlas(i):
	return ATLAS if i<12 else ARRIVALS

static func picture(canvas,i,r):
	var dim = minf(r.size.x,r.size.y)
	var dest = Rect2(r.get_center()-Vector2.ONE*dim*.5,Vector2.ONE*dim)
	canvas.draw_rect(r,Color("131c1e"))
	canvas.draw_texture_rect_region(atlas(i),dest,Rect2(Vector2(i%4,int((i%12)/4))*362+Vector2.ONE,Vector2(360,360)))
	for s in [-1,1]:
		var fade = mini(28,int(dim*.14))
		for j in fade:
			var x = dest.position.x+j if s==-1 else dest.end.x-j-1
			canvas.draw_rect(Rect2(Vector2(x,dest.position.y),Vector2(1,dim)),Color("131c1e")*Color(1,1,1,1-float(j)/fade))

# The same landmarks drive the 3-D mesh and the portraits. Blend temples into
# the scalp so the photo never wraps its backdrop around the back of the head.
var cache = {}
var second = ShaderMaterial.new()
var material = ShaderMaterial.new()
func _init():
	material.shader = preload("res://skin.gdshader")
	material.set_shader_parameter("faces",ATLAS)
	second.shader = material.shader
	second.set_shader_parameter("faces",ARRIVALS)

# Per-person widths in source pixels at chin, jaw, mouth, cheek,
# eyes, temple, hairline, crown and apex. This projection keeps the
# spacing of features constant instead of stretching the face to fit.
const OUTLINES = [
	[0,43,71,83,88,91,96,75,0], [0,37,64,75,81,83,88,73,0],
	[0,39,71,81,87,91,89,69,0], [0,33,58,71,78,81,87,68,0],
	[0,48,73,82,86,93,94,76,0], [0,38,66,78,84,90,99,78,0],
	[0,46,72,83,86,88,78,59,0], [0,38,64,79,84,88,85,65,0],
	[0,37,68,79,84,86,90,68,0], [0,43,70,79,85,92,89,64,0],
	[0,34,65,77,83,87,89,65,0], [0,49,74,86,85,92,93,78,0],
	[0, 38, 65, 81, 88, 91, 95, 75, 0], [0, 60, 83, 94, 96, 98, 97, 78, 0], [0, 39, 67, 82, 86, 87, 90, 69, 0], [0, 51, 77, 89, 92, 95, 96, 71, 0], [0, 50, 74, 89, 91, 94, 90, 72, 0], [0, 42, 69, 87, 90, 93, 98, 74, 0], [0, 62, 88, 99, 99, 101, 95, 73, 0], [0, 51, 76, 88, 92, 95, 98, 73, 0], [0, 36, 66, 80, 84, 86, 93, 73, 0], [0, 43, 67, 80, 86, 89, 95, 72, 0], [0, 39, 64, 78, 84, 90, 94, 75, 0], [0, 50, 79, 89, 92, 96, 97, 80, 0]]
const JAW = [282,272,273,268,622,615,615,619,990,998,990,1007,
	303, 309, 301, 304, 656, 664, 646, 651, 1018, 1024, 1018, 1021]
const CROWN = [143,161,139,151,126,142,106,130,149,131,148,131,
	150, 134, 143, 141, 127, 141, 120, 131, 141, 132, 139, 133]
const NOSE = [1.03,.83,.94,.89,1.07,.91,.9,1.04,.96,1.0,.87,1.14,
	0.91, 1.14, 1.03, 1.16, 1.04, 0.95, 1.12, 0.95, 0.89, 0.99, 1.07, 0.91]
const CUT = ["wave","bun","crop","loose","curl","bob","bare","silver","tied","buzz","tail","curl",
	"braid", "fade", "pixie", "wave", "crew", "rows", "bare", "bob", "streak", "curl", "long", "undercut"]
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
	[1.028,1.1,1.09,1.05,1.09,1.11,1.05],
	[0.921, 0.83, 0.84, 0.98, 0.88, 0.8, 0.92], [1.076, 1.18, 1.02, 1.04, 1.15, 1.22, 1.12], [0.955, 0.84, 0.89, 0.94, 0.87, 0.77, 0.9], [1.041, 1.02, 0.89, 0.95, 0.93, 0.97, 0.94], [0.966, 1.08, 1.15, 1.05, 1.14, 1.08, 1.09], [1.005, 0.98, 0.84, 1.11, 1, 0.98, 1.13], [1.014, 1.15, 1.24, 1.16, 1.21, 1.14, 1.16], [0.932, 0.95, 1.06, 1.14, 1.07, 0.99, 1.07], [0.905, 0.81, 0.82, 0.93, 0.85, 0.78, 0.9], [1.09, 1.05, 0.92, 0.91, 0.96, 0.96, 0.9], [0.987, 0.92, 0.96, 1.06, 1.03, 0.92, 0.98], [0.972, 0.98, 0.86, 0.95, 0.91, 0.96, 1.04]]
const FRAME = ["ไหล่กว้าง","คล่องตัว","สูงโปร่ง","ตัวเล็ก","ล่ำสัน","สมส่วน","สูงล่ำ","เล็กบาง","สันทัด","สูงกระชับ","เพรียว","กำยำ",
	"เล็กกระชับ", "สูงไหล่กว้าง", "บางสมส่วน", "สูงเอวสอบ", "อกหนา", "ต้นขาแข็งแรง", "ท้วมไหล่ใหญ่", "สะโพกผาย", "เล็กเพรียว", "สูงผอม", "สมส่วนอกเต็ม", "สันทัดขาแข็งแรง"]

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
	var key = i if alive else i+SKIN.size()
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
			var wings = exp(-pow((absf(u)-.17)*11.,2.)-pow((h+.34)*13.,2.))
			z -= mask*(wings*.006*NOSE[i]+(SHAPE[i][2]-.9)*.016*cheeks+(OUTLINES[i][1]-43)*.00028*chin)
			var hairline = .65-.89*(1.-maxf(0,front))-.28*maxf(0,-front)+.04*sin(6*theta+i)
			var hair = smoothstep(hairline-.06,hairline+.06,h)
			if i in [6,18]: hair = 0.
			if i in [0,4,6,11,15,21]:
				var beard = smoothstep(.34,.79,-h+absf(u)*.37)*smoothstep(-.28,.3,front)
				hair = maxf(hair,beard)
				z -= .009*beard*maxf(front,0.)*radial
			if i not in [6,9,16,18]:
				var curl = (.004+.002*cos(19*theta+10*h))*(1.6 if i in [0,1,4,11] else 1.)
				z -= front*radial*hair*curl
			var col = Color(SKIN[i]).lerp(Color(HAIR[i])*(.92+.07*cos(theta*37+h*14)),hair)
			var rim = smoothstep(-.05,.43,front)*(1.-smoothstep(.982,1.,absf(h)))
			var top = int((i%12)/4)*362+18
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
	mesh.surface_set_material(0,material if i<12 else second)
	cache[key] = mesh
	return mesh
