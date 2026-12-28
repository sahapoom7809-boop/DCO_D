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
const BUILD = [.99,.92,1.02,.88,1.06,.94,1.09,.91,.96,1.01,.9,1.07]
const NAMES = [
	["โคล","อีธาน","โนอาห์","ลูคัส","เจค","แจ็ค","เรย์","ลีโอ","ไมลส์","โลแกน","เวส","ไคล์","เอริค","เคน","โอเวน","ดีแลน","เฮนรี","เลียม"],
	["ไอวี่","มีอา","โซอี้","สกาย","เคท","ฮาร์เปอร์","มอร์แกน","ลูซี่","แอช","โนรา","อีฟ","ซาราห์","เอวา","คลารา","อเล็กซ์","ไมล่า","ลิลลี่","เกรซ"]]

static func assign(people,run_seed):
	var rng = RandomNumberGenerator.new()
	rng.seed = run_seed+678
	var names = NAMES.duplicate(true)
	var pool = range(12)
	for bio in people:
		var i = pool.pop_at(rng.randi_range(0,pool.size()-1))
		bio.face = i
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

func sculpt(i,alive):
	var key = i if alive else i+12
	if cache.has(key): return cache[key]
	var m = MARKS[i]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width = .084*BUILD[i]
	var length = .123*clampf((m[2]-m[1])/135.0,.94,1.11)
	var short = i in [6,9]
	var segments = 40
	var rows = 30
	for j in rows+1:
		var a = (float(j)/rows-.5)*PI
		var h = sin(a)
		var girth = pow(maxf(0,cos(a)),.77)
		for k in segments:
			var theta = TAU*k/segments
			var front = cos(theta)
			var lateral = sin(theta)
			var jaw = smoothstep(.22,.99,-h)
			var u = lateral*girth*(1.-jaw*(.22 if i in WOMEN else .105))
			var y = length*h
			var x = width*u
			var z = -.104*front*girth+.018+.052*minf(0,h)-.024*jaw
			var mask = smoothstep(.32,.82,front)
			var nose = exp(-u*u*43.-pow((h+.26)*3.9,2.))
			var socket = exp(-pow((absf(u)-.39)*5.,2.)-h*h*130.)
			var lips = exp(-u*u*11.-pow((h+.58)*8.,2.))
			z -= mask*(.025*nose-.008*socket+.007*lips+.016*jaw)
			var line = (.61 if short else .56)-.91*(1.-maxf(0,front))-.27*maxf(0,-front)+.04*sin(6*theta+i)
			var hair = smoothstep(line-.06,line+.08,h)
			if not short:
				var locks = .013+.003*cos(22*theta+9*h)+.006*sin(4*theta+i)
				if i in [1,4,5,11]: locks += .009
				x += lateral*girth*hair*locks
				z -= front*girth*hair*locks
				y += maxf(h,0)*hair*locks*girth+.015*maxf(h,0)*hair
			var col = Color(SKIN[i]).lerp(Color(HAIR[i])*(.91+.07*cos(theta*39+h*14)+.042*sin(theta*11-h*7)),hair)
			col.a = smoothstep(.04,.55,front)*(1.-smoothstep(.56,.88,h))*(1.-smoothstep(.89,1.,-h))
			st.set_color(col)
			# Some crops have less forehead than chin. Keep mip samples in
			# this portrait even near the crown where the hair fades in.
			var reach = (m[2]-m[1])*.97
			var top = int(i/4)*362+19
			var v = m[1]-h*reach
			if h>.44:
				var brow = m[1]-.44*reach
				v = lerpf(brow,maxf(top,m[1]-reach),(h-.44)/.56)
			st.set_uv(Vector2(m[0]-u*m[3],v)/ATLAS.get_size())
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
