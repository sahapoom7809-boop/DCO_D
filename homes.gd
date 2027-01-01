extends RefCounted

# Rooms flank a through hall. A door is always on a traversable path.
# Rectangles also mask interaction rays so cabinets can't be opened through a wall.
var walls = {}
var layouts = {}
var old_keys = {}
var origin
var side
var wood
var cloth
var paint
const CHINA = "ddd9c4"
const IRON = "384445"

func put(w,x,y,z,s,c,rounded=false,angle=0.):
	w.prop(w.pos(origin+Vector2(x*side,z),y),s,c,Vector3(0,angle*side,0),rounded)

func wall(w,x,z,width,depth):
	var pt = origin+Vector2(side*x,z)
	var rect = Rect2(pt-Vector2(width,depth)/2,Vector2(width,depth))
	walls[origin].append(rect)
	put(w,x,.32,z,Vector3(width,.54,depth),paint)
	put(w,x,.60,z,Vector3(width+.02,.05,depth+.02),wood)
	put(w,x,.135,z,Vector3(width+.02,.12,depth+.02),wood)
	var top = Node3D.new()
	w.add_child(top)
	var span = Vector2(width,0) if width>depth else Vector2(0,depth)
	w.interior_walls.append([pt-span/2,top,pt+span/2])
	w.block(top,w.pos(pt,1.52),Vector3(width,1.8,depth),paint)
	w.block(top,w.pos(pt,2.38),Vector3(width+.04,.08,depth+.04),wood)
	for end in [-1,1]:
		w.block(top,w.pos(pt+span*.48*end,1.5),Vector3(.15,1.89,.15),wood)
	for x0 in range(-2,3):
		for z0 in range(-2,3):
			var cell = origin+Vector2(x0,z0)
			if rect.grow(.83).has_point(cell):
				var index = Vector2i(cell)
				if not local_walls.has(index): local_walls[index] = []
				local_walls[index].append(rect)
			if rect.grow(.31).has_point(cell): blocked[Vector2i(cell)] = true

func unobstructed(site,a,b):
	if not walls.has(site): return true
	for r in walls[site]:
		if Geometry2D.segment_intersects_segment(a,b,r.position,r.end)!=null or Geometry2D.segment_intersects_segment(a,b,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y))!=null:
			return false
	return true

func build(w,site):
	origin = site
	walls[site] = []
	var id = layouts.size()
	var plan = posmod(id*5+w.run_seed,8)
	layouts[site] = plan
	wood = ["885736","674839","744e38","654431"][plan%4]
	cloth = ["376563","843f3a","434f68","936d3f"][id%4]
	paint = ["d0c6a7","869e94","bb9767","c7bda5"][id%4]
	w.furnish(site,Vector2(0,-2),"POWER BANK" if site in w.CELL_ROOMS else "DRAWERS")
	for dir in [-1,1]:
		side = dir
		var bath = side==(1 if plan%2==0 else -1)
		var cook = side==(1 if plan&2 else -1)
		# Alternate between a bedroom at the rear and one off the foyer.
		var front_bed = plan>=4 and not bath
		var front_door = plan%4>=2 and bath
		if front_door:
			wall(w,.52,-.22,.13,.42)
			wall(w,.52,-2.15,.13,1.3)
			wall(w,2.15,0,1.3,.14)
			blocked[Vector2i(site+Vector2(side,0))] = true
			put(w,1,.073,0,Vector3(.96,.025,.26),wood)
		else:
			wall(w,1.66,0,2.29,.14)
			wall(w,.53,-.245,.13,.49)
			wall(w,.53,-2.16,.13,1.27)
			put(w,.53,.073,-1,Vector3(.24,.025,1.02),wood)
		if front_bed:
			wall(w,.53,2.14,.13,1.32)
			wall(w,.53,.24,.13,.48)
		var back_kind = "bath" if bath else ("kitchen" if cook else "lounge") if front_bed else "bed"
		var front_kind = "bed" if front_bed else "kitchen" if cook else "lounge"
		for zone in [back_kind,front_kind]:
			var rear = zone==back_kind
			var z = -1 if rear else 1
			var offset = Vector2(side*2,z*2)
			for row in [1,2]: w.grid.set_point_solid(Vector2i(site+Vector2(side*2,z*row)))
			match zone:
				"bed":
					bed(w,z)
					var key = Vector2(side,z*2)
					w.furnish(site,key,"NIGHTSTAND")
					old_keys[site+key] = site+Vector2(-2,1)
				"bath":
					bathroom(w,plan%3)
					w.furnish(site,offset,"VANITY")
					old_keys[site+offset] = site+Vector2(2,-2)
				"kitchen":
					kitchen(w,z)
					w.furnish(site,offset,"FRIDGE")
					old_keys[site+offset] = site+Vector2(-2,-2)
					w.furnish(site,Vector2(2*side,z),"PANTRY")
				"lounge":
					lounge(w,z,plan%3)
					w.furnish(site,Vector2(side,z*2),"ENDTABLE")

func bed(w,z):
	put(w,1.28,.094,z*.83,Vector3(.65,.023,1.29),cloth)
	for j in [-1,1]:
		put(w,1.28,.109,z*.83+.52*j,Vector3(.64,.01,.046),CHINA)
	# Reading lamp fixed to the side wall above the pillow.
	put(w,2.61,1.3,2*z,Vector3(.33,.06,.08),IRON)
	put(w,2.43,1.45,2*z,Vector3(.24,.27,.24),"e4c591",true)
	for j in 3: put(w,2.1,.743,z*(.65+.082*j),Vector3(1.16,.03,.032),CHINA if j==1 else cloth)
	put(w,2.1,.245,z*1.46,Vector3(1.23,.34,2.26),wood)
	put(w,2.1,.55,z*2.56,Vector3(1.24,.99,.14),wood)
	put(w,2.1,.51,z*1.44,Vector3(1.19,.23,2.12),CHINA)
	for x in [1.81,2.36]:
		put(w,x,.695,z*2.16,Vector3(.56,.19,.42),"f2e8cd",true,.1*x*z)
	put(w,2.08,.656,z*1.1,Vector3(1.23,.119,1.44),cloth)
	for stripe in [.51,.61,1.64]:
		put(w,2.08,.72,z*stripe,Vector3(1.24,.018,.044),"cdad7d")
	put(w,1.5,.49,z*1.14,Vector3(.075,.36,1.38),cloth)
	put(w,1,.086,z*1.04,Vector3(.74,.02,1.31),cloth)
	# Reading lamp, alarm clock and framed print.
	put(w,1,.78,z*2.21,Vector3(.035,.39,.035),IRON)
	put(w,1,.977,z*2.21,Vector3(.32,.29,.32),"eabc72",true)
	put(w,.79,.664,z*1.82,Vector3(.21,.13,.12),IRON)
	put(w,.79,.67,z*1.82-.067,Vector3(.16,.076,.02),"e2c886")
	if z<0:
		put(w,2.04,1.7,-2.68,Vector3(.91,.72,.05),wood)
		put(w,2.04,1.7,-2.64,Vector3(.82,.64,.03),CHINA)
		put(w,2.04,1.7,-2.62,Vector3(.69,.52,.02),cloth)

func bathroom(w,style):
	# Wall-mounted towel rail, folded towel and a small bath mat.
	put(w,2.68,1.52,-1.23,Vector3(.095,.05,.69),IRON)
	put(w,2.62,1.26,-1.23,Vector3(.06,.55,.43),cloth)
	put(w,2.58,1.06,-1.23,Vector3(.028,.046,.435),CHINA)
	put(w,1.04,.116,-1.27,Vector3(.75,.022,.51),cloth)
	for i in 5:
		for j in 6:
			put(w,.784+.44*i,.077,-.29-j*.44,Vector3(.433,.03,.432),"82a49e" if (i+j+style)%3 else "6d918c")
	# Cistern, porcelain bowl, dark water and raised seat rim.
	put(w,2.53,.6,-.68,Vector3(.24,.82,.54),CHINA)
	put(w,2.52,1.03,-.68,Vector3(.26,.05,.57),"ece5ce")
	put(w,2.44,.91,-.54,Vector3(.08,.037,.14),IRON)
	put(w,2.1,.31,-.68,Vector3(.67,.52,.48),CHINA,true)
	put(w,2.1,.524,-.68,Vector3(.74,.12,.57),"f9f4e2",true)
	put(w,2.09,.56,-.68,Vector3(.5,.073,.34),"677f81",true)
	# Tiled shower with drain and a rail along the back wall.
	put(w,1.03,.112,-2.18,Vector3(.89,.09,1.),"d2cdb6")
	put(w,1.03,.161,-2.18,Vector3(.13,.014,.13),IRON)
	put(w,1.04,1.24,-2.59,Vector3(.047,1.54,.047),IRON)
	put(w,1.04,2.,-2.43,Vector3(.05,.05,.36),IRON)
	put(w,1.04,1.96,-2.23,Vector3(.28,.06,.28),IRON,true)
	for i in range(3):
		put(w,1.74+i*.12,1.01,-2.27,Vector3(.09,.2,.09),[cloth,CHINA,"946437"][i])
	put(w,2.,1.61,-2.68,Vector3(.88,.99,.061),wood)
	put(w,2.,1.61,-2.64,Vector3(.77,.87,.04),"96b2b2")
	put(w,2.,.94,-2.,Vector3(.78,.19,.51),CHINA,true)
	put(w,2.,.986,-2.,Vector3(.56,.124,.34),"56777a",true)
	put(w,2.14,1.066,-2.29,Vector3(.048,.32,.05),IRON)
	put(w,2.14,1.21,-2.2,Vector3(.049,.05,.24),IRON)

func kitchen(w,z):
	# Two cupboards and the extractor above the hob, outside the aisle.
	for j in [-1,1]:
		put(w,2.52,1.99,z+.267*j,Vector3(.42,.54,.51),wood)
		put(w,2.29,1.98,z+.267*j,Vector3(.04,.47,.457),paint)
		put(w,2.24,1.86,z+.11*j,Vector3(.049,.12,.036),IRON)
	put(w,2.25,1.64,z,Vector3(.99,.13,1.02),IRON)
	put(w,2.13,1.56,z,Vector3(.43,.025,.71),CHINA)
	for i in 4:
		for j in 5:
			put(w,.86+i*.54,.073,z*(.32+.526*j),Vector3(.534,.022,.52),"b7a88e" if (i+j)%2 else "928673")
	put(w,2,.95,z,Vector3(1.05,.065,.846),"363b3e")
	for i in [1.77,2.23]:
		for k in [-.19,.19]:
			put(w,i,1.,z+k,Vector3(.32,.045,.32),"141e21",true)
			put(w,i,1.013,z+k,Vector3(.21,.041,.21),"70756e",true)
	put(w,2.23,1.095,z-.19,Vector3(.345,.18,.35),"a9855f",true)
	put(w,2.03,1.117,z-.19,Vector3(.39,.054,.056),IRON)
	for i in 3: put(w,1.64,.85,z+(.18*i-.18),Vector3(.09,.07,.09),IRON,true)
	# Breakfast table against the window. Its actual footprint is smaller than a path cell.
	var table = Rect2(origin+Vector2(1.08*side,2.36*z)-Vector2(.36,.34),Vector2(.72,.68))
	for i in [0,1,2]:
		for j in [1,2]:
			var k = Vector2i(origin+Vector2(i*side,j*z))
			if not local_walls.has(k): local_walls[k] = []
			local_walls[k].append(table)
	blocked[Vector2i(origin+Vector2(side,2*z))] = true
	put(w,1.08,.75,z*2.36,Vector3(.72,.089,.68),wood)
	for x in [.83,1.33]:
		for t in [2.11,2.61]: put(w,x,.39,z*t,Vector3(.078,.72,.078),wood)
	put(w,1.12,.808,z*2.24,Vector3(.36,.04,.36),CHINA,true)
	put(w,1.12,.838,z*2.24,Vector3(.25,.024,.25),"ac7249",true)
	put(w,.9,.88,z*2.53,Vector3(.14,.18,.14),cloth)
	put(w,1.23,.806,z*2.53,Vector3(.26,.013,.18),"dad2b5",false,.14)
	put(w,1.07,.32,z*2.4,Vector3(.47,.46,.42),cloth)

func lounge(w,z,style):
	put(w,1.39,.067,z*1.35,Vector3(1.78,.019,2.29),cloth)
	for i in range(3): put(w,1.32,.081,z*(.56+i*.102),Vector3(1.61,.012,.048),"d4ab74")
	put(w,2.19,.32,z*1.43,Vector3(.98,.46,2.16),wood)
	put(w,2.58,.68,z*1.43,Vector3(.27,.89,2.21),cloth)
	for t in [.44,2.42]: put(w,2.14,.555,z*t,Vector3(1.01,.55,.18),cloth)
	for t in [.972,1.89]:
		put(w,2.09,.555,z*t,Vector3(.91,.19,.893),cloth)
		put(w,2.38,.836,z*t,Vector3(.22,.61,.89),cloth)
	put(w,2.16,.86,z*(.87 if style else 1.98),Vector3(.33,.54,.515),"c9a477",true,.23)
	for i in range(3):
		put(w,1,.62+i*.042,z*2.08,Vector3(.36,.04,.28),[cloth,CHINA,wood][i],false,.16*i)
	put(w,1.22,.69,z*1.81,Vector3(.13,.19,.13),"985336")

var blocked = {}
var local_walls = {}
func hits(p,r):
	var cell = Vector2i(p.round())
	if not local_walls.has(cell): return false
	for rect in local_walls[cell]:
		var q = p.clamp(rect.position,rect.end)
		if p==q or p.distance_squared_to(q)<r*r: return true
	return false

func porch(w,root,x,z,top,style):
	# A projecting cross-gable over a timber gallery with a recessed entry.
	var span = minf(x-.32,2.21+style*.47)
	var center = -.38*span
	var depth = 1.23+style*.21
	var eave = minf(top-.09,2.44)
	var tone = ["4c685c","714a38","49596a"][style]
	for j in 6:
		w.prop(root.position+Vector3(center,.07,z+.12+j*depth/6.),Vector3(2*span,.12,depth/6.-.012),"86583c" if j%2 else "986946")
	for sign_x in [-1,1]:
		var beam = center+sign_x*(span-.12)
		var post = Vector2(root.position.x+beam,root.position.z+z+depth-.11)
		var rect = Rect2(post-Vector2(.14,.14),Vector2(.28,.28))
		for ix in range(-1,2):
			for iz in range(-1,2):
				var cell = Vector2i(post.round())+Vector2i(ix,iz)
				if not local_walls.has(cell): local_walls[cell] = []
				local_walls[cell].append(rect)
				if rect.grow(.34).has_point(Vector2(cell)): blocked[cell] = true
		w.block(root,Vector3(beam,eave*.49,z+depth-.11),Vector3(.134,eave,.142),"ded1ab")
		w.block(root,Vector3(beam,.32,z+depth-.11),Vector3(.28,.64,.28),"745643")
		w.block(root,Vector3(beam-sign_x*.245,eave-.31,z+depth-.11),Vector3(.105,.81,.09),"d1bf95").rotation.z = sign_x*.73
		var pitch = .46 if style!=1 else .33
		var mid = eave+span*tan(pitch)*.5
		w.block(root,Vector3(center+sign_x*span*.5,mid,z+depth*.35),Vector3((span+.2)/cos(pitch),.142,depth+1.01),tone).rotation.z = -sign_x*pitch
		for j in 6:
			var h = (1.-(j+.5)/6)*span*tan(pitch)
			w.block(root,Vector3(center+sign_x*span*(j+.5)/6,eave+h*.5,z+depth*.84),Vector3(span/6+.01,h,.11),"b19572")
	w.block(root,Vector3(center,eave-.07,z+depth-.11),Vector3(span*2+.15,.17,.19),"c9c2aa")
	w.oval(root,Vector3(center,eave+.29,z+depth*.84+.08),Vector3(.47,.47,.068),"344245")
	w.block(root,Vector3(0,2.05,z+.34),Vector3(.24,.18,.17),"edca89")

func detailing(w,unit,kind,h,tone):
	# Tops, legs, doors and fittings are part of the furniture, not loot markers.
	if kind in ["NIGHTSTAND","ENDTABLE","DRAWERS"]:
		for a in [-1,1]:
			for b in [-1,1]:
				w.block(unit,Vector3(.34*a,.12,.264*b),Vector3(.068,.24,.071),"503d32")
		if kind=="NIGHTSTAND":
			w.drum(unit,Vector3(.21,h+.09,.03),.107,.14,"967151")
			w.drum(unit,Vector3(.21,h+.205,.03),.023,.24,"323b3c")
			w.drum(unit,Vector3(.21,h+.348,.03),.167,.178,"c2a984",.115)
		if kind=="DRAWERS":
			for i in 3: w.block(unit,Vector3(-.27,h+.09+i*.053,-.08),Vector3(.34,.05,.26),["794537","a99a79","445860"][i]).rotation.y = .23*i
			w.oval(unit,Vector3(.274,h+.13,-.136),Vector3(.16,.23,.16),"789085")
	elif kind=="FRIDGE":
		for j in 2:
			w.block(unit,Vector3(0,h*(.36 if j==0 else .854),.426),Vector3(.94,h*(.688 if j==0 else .264),.063),tone)
			w.block(unit,Vector3(-.334,h*(.55 if j==0 else .87),.498),Vector3(.047,.281,.076),"46504a")
		w.block(unit,Vector3(.162,1.431,.469),Vector3(.193,.137,.016),"d4b883").rotation.z = -.24
	elif kind=="TOOLBOX":
		w.block(unit,Vector3(0,h+.214,0),Vector3(.77,.32,.47),"903f32")
		w.block(unit,Vector3(0,h+.405,0),Vector3(.82,.061,.5),"622f2a")
		w.block(unit,Vector3(0,h+.473,0),Vector3(.29,.087,.067),IRON)
		for x in [-.21,.21]: w.block(unit,Vector3(x,h+.335,.244),Vector3(.071,.134,.045),"bba578")
	elif kind in ["AMMO","GUN LOCKER","MEDICINE"]:
		for i in 4:
			w.block(unit,Vector3(-.23,h-.108-i*.058,.462),Vector3(.271,.024,.02),"293433")
		w.block(unit,Vector3(.34,h*.51,.465),Vector3(.065,.21,.045),"afab92")
		if kind=="AMMO":
			for i in 3: w.block(unit,Vector3(.29-.29*i,h+.136,-.051),Vector3(.246,.185,.34),["666647","877445","55594c"][i])
