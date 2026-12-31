extends RefCounted

const THEMES = ["ย่านสถานีเก่า","ย่านโรงงาน","ชุมชนเกษตร","ย่านการค้า"]
const SIGNS = ["มูนไลต์ ไดเนอร์","เรดโอ๊ก ไฮสกูล","ซันเรย์ ออยล์","แกรนด์ อาร์เคด"]
const GROUPS = ["กลุ่มแสงเหนือ","แก๊งสนิมแดง","สหกรณ์ริมน้ำ","กลุ่มเงาท่าเรือ"]
const COLORS = ["4dd6b0","d96542","eed067","699bca"]
const SHOPS = [[9,8],[11,10],[10,9],[8,11]]
var camps = []
var stops = []
var additions = []
var ruin = {}

func expand(w,c):
	for n in 4:
		var hub = c.HUBS[n]
		var s = -1 if n<2 else 1
		var lane = hub+Vector2(50*s,0)
		w.make_road([lane+Vector2(s*10,-30),lane+Vector2(s*10,9 if n==3 else 30)],false)
		for z in [-30,-10,10,30]:
			if n==3 and z>=10: continue
			w.make_road([lane+Vector2(-10*s,z),lane+Vector2(10*s,z)],false)
		for j in 3:
			var site = lane+Vector2(0,j*20-20)
			var kind = 12 if j==0 else SHOPS[n][j-1]
			additions.append(site)
			c.build(w,site,kind,n)
			if j==0:
				camps.append(site)
				perimeter(w,site,n)
			if j==2: stops.append(site)
			# Each district has a different edge beyond the service road.
			for k in 5:
				var p = site+Vector2(15*s,-6+3*k)
				if n==2:
					for i in 4:
						w.prop(w.pos(p+Vector2(i*1.28,0),.12),Vector3(.9,.16,2.89),"665039")
						for row in 4:
							w.prop(w.pos(p+Vector2(i*1.28,row*.68-.99),.36),Vector3(.75,.54,.71),"7d924b" if i%2 else "81985e",Vector3.ZERO,true)
				elif n==1 and k%2==0 and (j!=1 or k!=2):
					for t in 2:
						var at = p+Vector2(t*4,0)
						w.obstacle(at,1.41)
						w.drum(w,w.pos(at,2.47),1.45,4.94,"9a8266")
						for y in [.31,2.,4.76]: w.drum(w,w.pos(at,y),1.48,.1,"504f4a")
						w.oval(w,w.pos(at,4.95),Vector3(2.86,.62,2.86),"b3a494")
				elif n==3:
					for m in 2:
						var q = hub+Vector2(41-j*24-k*4.85,-37-m*4).round()
						w.grid.fill_solid_region(Rect2i(Vector2i(q)-Vector2i(2,1),Vector2i(5,3)))
						w.prop(w.pos(q,1.23),Vector3(4.7,2.46,2.55),"4a7172" if (k+m)%2 else "a55232")
						for a in 13: w.prop(w.pos(q+Vector2(a*.35-2.1,1.31),1.23),Vector3(.062,2.36,.08),"704e37")
				elif n==0:
					w.grid.set_point_solid(Vector2i(p))
					w.prop(w.pos(p,1.7),Vector3(.43,3.4,.43),"534534")
					for a in 3: w.prop(w.pos(p,2.4+a*.9),Vector3(3.3-a*.7,2.33,3.3-a*.7),"395c49",Vector3.ZERO,true)
	# Ruined homes remain searchable and keep the addresses of old furniture.
	for p in c.buildings:
		var b = c.buildings[p]
		if b.kind!=0 or not p in c.wings: continue
		ruin[p] = true
		for j in 3:
			var board = w.block(b.roof,Vector3(-2,1.14+j*.34,b.z+.33),Vector3(2.26,.19,.08),"66503c" if j%2 else "967449")
			board.rotation.z = -.23 if j%2 else .13
		for j in 22:
			var offset = Vector2.from_angle(j*2.4)*(.32+j*.115)
			w.prop(w.pos(p+offset,.121),Vector3(.13+j%4*.084,.03,.13),"715949" if j%2 else "a79c86",Vector3(0,j*1.5,0))

func perimeter(w,p,n):
	for x in range(-7,8):
		for z in range(-6,9):
			if abs(x)<7 and z not in [-6,8]: continue
			if (z==8 and abs(x)<=1) or (abs(x)==7 and z in [5,6]): continue
			var q = p+Vector2(x,z)
			w.grid.set_point_solid(Vector2i(q))
			var angle = PI*.5 if abs(x)==7 else 0.
			for j in 3:
				w.prop(w.pos(q,.21+j*.29),Vector3(1.01,.33,.65),"766951" if j%2 else "978664",Vector3(0,angle,0),true)
			if (x+z)%3==0:
				w.prop(w.pos(q,1.18),Vector3(.13,2.36,.13),"534336")
				w.prop(w.pos(q,1.92),Vector3(.87,.62,.087),COLORS[n],Vector3(0,angle,0))
	for dir in [-1,1]:
		w.prop(w.pos(p+Vector2(2*dir,8),1.58),Vector3(.18,3.17,.19),"51453d")
	w.prop(w.pos(p+Vector2(0,8),3.04),Vector3(4.53,.69,.18),"263432")
	w.district_art.sign_text(w,w,GROUPS[n],w.pos(p+Vector2(0,8.14),3.05),.0067)

func facade(w,root,kind,x,z,top,n):
	var paint = w.city.TRIM[kind]
	var title = SIGNS[kind-8] if kind<12 else GROUPS[n]
	var cream = "f2d7ac"
	var ink = "253537"
	var glow = "efb952" if kind==10 else "8bc5be"
	var face = Vector3(0,0,z)
	if kind==8:
		# Rounded corner canopy, luminous fascia and stainless trim.
		for j in 3:
			var h = 2.52+j*.16
			var tint = cream if j==1 else "b43427"
			w.block(root,face+Vector3(0,h,.59),Vector3(2*x,.16,1.74),tint)
			for s in [-1,1]: w.drum(root,face+Vector3(x*s,h,.59),.87,.16,tint)
		for s in [-1,1]:
			for j in 5: w.block(root,face+Vector3(s*(x+.82)*.5,.24+j*.104,.22),Vector3(x-.82,.059,.065),"889c98" if j%2 else "a6aba5")
		for s in [-1,1]:
			for j in 6:
				w.block(root,face+Vector3(s*(1.41+j*.778),1.62,.26),Vector3(.738,1.44,.064),"2d4d53" if j%3 else "486264")
				w.block(root,face+Vector3(s*(1.41+j*.778),1.03,.31),Vector3(.738,.18,.05),"8b3427")
			w.block(root,face+Vector3(s*3.24,2.18,.32),Vector3(4.72,.06,.054),cream)
		for j in 3:
			w.block(root,face+Vector3(-4.04+j*.25,3.79,.32),Vector3(.142,2.54-j*.42,.29),"c44a33")
		w.oval(root,face+Vector3(0,3.67,.6),Vector3(8.3,1.75,.45),"8d332b")
		w.oval(root,face+Vector3(0,3.67,.72),Vector3(7.91,1.54,.42),ink)
		w.district_art.sign_text(w,root,title,face+Vector3(0,3.68,1.),.011)
		for j in range(-4,5): w.block(root,Vector3(1.17*j,top+.11,0),Vector3(.052,.13,2*z),"707f79")
		return
	if kind==9:
		for s in [-1,1]:
			w.block(root,face+Vector3(s*2.64,1.81,.54),Vector3(.47,3.6,.57),cream)
			w.block(root,face+Vector3(s*1.59,4.1,.4),Vector3(3.72,.21,1.76),cream).rotation.z = -.32*s
		w.block(root,face+Vector3(0,3.37,.23),Vector3(6.31,1.38,.86),paint)
		w.drum(root,face+Vector3(0,4.27,.93),.52,.18,cream).rotation.x = PI/2
		w.block(root,face+Vector3(.117,4.42,1.05),Vector3(.044,.398,.05),ink).rotation.z = -.66
		w.block(root,face+Vector3(-.103,4.25,1.05),Vector3(.246,.055,.05),ink)
	if kind==10:
		for s in [-1,1]:
			var a = Vector3(s*3.5,0,z+2.23)
			w.grid.set_point_solid(Vector2i(Vector2(root.position.x,root.position.z)+Vector2(s*4,z+2)))
			w.block(root,a+Vector3(0,1.75,0),Vector3(.25,3.5,.25),"eae3c9")
			w.block(root,a+Vector3(0,.79,.22),Vector3(.79,1.49,.57),paint)
			w.block(root,a+Vector3(0,1.19,.54),Vector3(.58,.4,.09),ink)
			w.block(root,a+Vector3(0,1.22,.604),Vector3(.43,.13,.04),"8ec29c")
			for step in 8:
				w.block(root,a+Vector3(.55+.115*sin(step*.5),.46+.134*step,.25),Vector3(.073,.158,.09),ink)
		for j in 3: w.block(root,face+Vector3(0,3.29+j*.216,2.05),Vector3(12.88,.22,4.58),[cream,"df8928","ab4033"][j])
	if kind==11:
		for j in range(-6,7):
			if j==0: continue
			w.block(root,face+Vector3(j,1.46,.32),Vector3(.94,2.21,.14),["284753","416476","355657"][posmod(j,3)])
			w.block(root,face+Vector3(j,2.63,.52),Vector3(.99,.15,.69),glow)
			w.block(root,face+Vector3(j,1.48,.43),Vector3(.95,.08,.09),"779da0")
		for s in [-1,1]:
			w.block(root,Vector3(0,top+.57,s*1.16),Vector3(8.6,.13,2.69),"4d6c76").rotation.x = s*.4
			for a in range(-4,5): w.block(root,Vector3(a,top+.65,s*1.16),Vector3(.075,.07,2.71),"c4c5b2").rotation.x = s*.4
	if kind==12:
		for j in 9:
			w.block(root,Vector3(1.18*j-4.72,top+.21,0),Vector3(1.14,.12,z*2+.52),"555a51" if j%2 else "6c6153")
		for j in 3: w.block(root,Vector3(-2.8+j*1.5,top+.71,1.55),Vector3(1.42,.085,2.68),"344a57").rotation.x = -.24
		w.block(root,Vector3(3.42,4.23,0),Vector3(.122,4.55,.14),ink)
		w.block(root,Vector3(4.1,5.88,0),Vector3(1.32,.81,.073),COLORS[n])
	var at = face+Vector3(0,3.53,4.41) if kind==10 else face+Vector3(0,3.19,1.1)
	w.block(root,at,Vector3(6.26,.94,.22),paint)
	w.district_art.sign_text(w,root,title,at+Vector3(0,0,.133),.0094)
	if kind!=10: w.block(root,face+Vector3(0,2.57,.61),Vector3(6.99,.15,1.78),cream)

func interior(w,p,kind,x,z):
	var c = w.city
	var back = 1-z
	match kind:
		8:
			# Vinyl booths, tiled floor, service counter and kitchen pass.
			kitchen(w,p)
			for i in range(1-x,x):
				for j in range(back,z):
					w.prop(w.pos(p+Vector2(i,j),.101),Vector3(.997,.014,.997),"c8b99c" if (i+j)%2 else "455150")
			for i in [-4,4]:
				for j in [-1,2]:
					c.desk(w,p+Vector2(i,j),false)
					for s in [-1,1]:
						var q = p+Vector2(i,j+s)
						w.grid.set_point_solid(Vector2i(q))
						w.prop(w.pos(q,.41),Vector3(1.84,.58,.66),"9d3931")
						w.prop(w.pos(q+Vector2(0,s*.286),.81),Vector3(1.84,.89,.17),"b44b38")
					w.prop(w.pos(p+Vector2(i+.18,j),.99),Vector3(.31,.048,.31),"eae0c4",Vector3.ZERO,true)
			for i in range(-3,4):
				if i==0: continue
				w.grid.set_point_solid(Vector2i(p+Vector2(i,-2)))
				w.prop(w.pos(p+Vector2(i,-2),.59),Vector3(1.,1.1,.71),"a3422b")
				w.prop(w.pos(p+Vector2(i,-2),1.16),Vector3(1.,.085,.94),"cdc2a7")
			for i in [-4,4]: c.fixture(w,p,i,back,"FRIDGE",{"Food":3,"Water":2})
			c.fixture(w,p,-1,back,"PANTRY",{"Coffee":2,"Snack":3})
		9:
			emergency_room(w,p,z)
			for i in [-5,-3,2,4]:
				for j in [-1,2]:
					c.desk(w,p+Vector2(i,j),false)
					var q = p+Vector2(i,j+1)
					w.grid.set_point_solid(Vector2i(q))
					w.prop(w.pos(q,.343),Vector3(.52,.58,.48),"85512d")
					w.prop(w.pos(q+Vector2(0,.23),.71),Vector3(.56,.48,.064),"975b39")
			for j in range(-3,4):
				if j!=1: c.divide(w,p,-1,j,false)
			for i in [-3,3]:
				w.prop(w.pos(p+Vector2(i,-z+.25),1.53),Vector3(3.4,1.39,.11),"264942")
				w.prop(w.pos(p+Vector2(i,-z+.31),.8),Vector3(3.48,.076,.23),"ac895c")
			c.fixture(w,p,-5,back,"MEDICINE",{"Bandage":3,"Medkit":1})
			c.fixture(w,p,4,back,"DRAWERS",{"Alarm":1,"Snack":2})
		10:
			for i in [-3,3]:
				for j in [-1,0]: c.desk(w,p+Vector2(i,j),true)
				c.fixture(w,p,i,back,"TOOLBOX",{"Parts":4,"Crowbar":1})
			c.fixture(w,p,0,back,"FRIDGE",{"Coffee":1,"Water":2})
		11:
			for i in [-4,4]:
				for j in [-2,2]:
					for a in [-1,0,1]: c.divide(w,p,i+a,j,true)
					c.fixture(w,p,i,j-1,"ชั้นสินค้า",{"Food":2,"Water":2} if i<0 else {"Parts":2,"Pipe":1})
				c.fixture(w,p,i,back,"DRAWERS",{"Bandage":2,"Coffee":1})
			for j in range(-3,4):
				w.prop(w.pos(p+Vector2(0,j),.11),Vector3(3.9,.018,.99),"56817e")
		12:
			for i in [-1,0,1]:
				var q = p+Vector2(i,back)
				w.grid.set_point_solid(Vector2i(q))
				w.prop(w.pos(q,.55),Vector3(.99,.9,.81),"71563e")
				w.prop(w.pos(q,1.04),Vector3(.99,.083,.86),"c2b798")
				w.prop(w.pos(q+Vector2(0,.42),.83),Vector3(.35,.043,.045),"dbcca9")
				if i==0:
					w.prop(w.pos(q,1.09),Vector3(.71,.04,.57),"425e63")
					w.prop(w.pos(q+Vector2(0,-.29),1.24),Vector3(.052,.34,.054),"a9b3ae")
				else:
					for j in 3: w.prop(w.pos(q+Vector2(.23*j-.22,0),1.21),Vector3(.17,.25,.17),"ae623c" if i>0 else "7c9476")
			w.prop(w.pos(p+Vector2(0,-1),.113),Vector3(2.66,.018,1.57),"78543e")
			for i in [-4,3]:
				c.bed(w,p+Vector2(i,back),false)
				c.desk(w,p+Vector2(i,2),true)
				c.fixture(w,p,i,0,"TOOLBOX",{"Parts":2,"Bandage":1})
			for i in [-2,2]:
				for j in range(back,1): c.divide(w,p,i,j,false)

# Small details use the existing batched geometry and sit on furniture or walls.
# Nothing added on the floor narrows the escape route through the classroom.
func emergency_room(w,p,z):
	var slate = "264942"
	var chalk = "dfd3b6"
	for side in [-1,1]:
		for i in 8:
			var q = p+Vector2(side*3-1.32+(i%4)*.74,-z+.322)
			w.prop(w.pos(q,1.79-int(i/4)*.28),Vector3(.35+.09*(i%3),.022,.02),chalk,Vector3(0,0,.11*sin(i)))
		w.prop(w.pos(p+Vector2(5.73*side,0),1.42),Vector3(.121,1.72,3.65),"896344")
		for i in 7:
			var card = p+Vector2(5.648*side,-1.42+i*.47)
			w.prop(w.pos(card,1.68 if i%2 else 1.21),Vector3(.022,.56,.406),["dfd3b6","bebe9c","b8986a"][i%3],Vector3(.12*sin(i*3),0,0))
	for x in [-5,-3,2,4]:
		for y in [-1,2]:
			var xy = p+Vector2(x,y)
			if x==2 and y==-1: continue
			for i in range(1,posmod(x+y,3)+2):
				w.prop(w.pos(xy+Vector2(.26,-.13),.9+.069*i),Vector3(.34,.065,.43),[slate,"8b3427","b89b60"][i%3],Vector3(0,.16*i,0))
			w.prop(w.pos(xy+Vector2(-.36,-.14),.946),Vector3(.235,.03,.026),"d9a54b",Vector3(0,.39*x,0))
	# Battery radio, whip antenna, speaker grille and a map under the receiver.
	var a = w.pos(p+Vector2(2,-1),.92)
	w.prop(a+Vector3(0,.177,0),Vector3(.81,.353,.42),"243334")
	for i in 7: w.prop(a+Vector3(-.338+i*.047,.18,.219),Vector3(.022,.24,.025),"79888a")
	w.prop(a+Vector3(.18,.215,.224),Vector3(.3,.11,.016),"edbe6a")
	w.prop(a+Vector3(-.28,.847,0),Vector3(.023,1.07,.024),"a6aba5",Vector3(0,0,-.13))
	for x in [.08,.24]:
		w.prop(a+Vector3(x,.083,.24),Vector3(.094,.094,.078),"c5c3a2",Vector3.ZERO,true)
	for i in 24:
		var spot = p+Vector2(cos(i*2.4)*(1.+i*.11),sin(i*2.4)*(1.1+i*.08))
		w.prop(w.pos(spot,.123),Vector3(.237,.012,.33),chalk if i%4 else "b8986a",Vector3(0,i*1.39,0))

func kitchen(w,p):
	for x in [-4,4]:
		for z in [-1,2]:
			var table = w.pos(p+Vector2(x,z),.92)
			for i in 2:
				var at = table+Vector3(.12+.18*i,0,-.24)
				w.prop(at+Vector3(0,.107,0),Vector3(.11,.214,.11),"cb9c3c" if i else "a3422b")
				w.prop(at+Vector3(0,.238,0),Vector3(.067,.06,.068),"eae0c4")
			for s in [-1,1]:
				var bench = table+Vector3(0,0,s)
				w.prop(bench+Vector3(0,-.167,s*.245),Vector3(1.83,.082,.248),"e9bc90")
				w.prop(bench+Vector3(0,-.168,-s*.1),Vector3(1.84,.082,.52),"b44b38")
				for i in 6:
					w.prop(bench+Vector3(-.75+.3*i,-.015,s*.194),Vector3(.03,.61,.034),"9d3931")
	var stove = w.pos(p+Vector2(2,-2),1.2)
	w.prop(stove+Vector3(0,.058,0),Vector3(1.76,.112,.67),"354448")
	for i in 4:
		w.prop(stove+Vector3(-.66+i*.44,.123,0),Vector3(.354,.04,.4),"1c2526",Vector3.ZERO,true)
	for i in 2:
		var cup = w.pos(p+Vector2(-2+i*.37,-2),1.26)
		w.prop(cup,Vector3(.24,.27,.24),"eae0c4",Vector3.ZERO,true)
		w.prop(cup+Vector3(0,.1,0),Vector3(.18,.02,.18),"443530",Vector3.ZERO,true)
	for s in [-1,1]:
		w.prop(w.pos(p+Vector2(s*5.8,.16),1.65),Vector3(.13,.98,6.88),"354448")
		for i in 6: w.prop(w.pos(p+Vector2(s*5.7,-3.21+i*1.32),1.65),Vector3(.058,1.04,.077),"b8986a")
