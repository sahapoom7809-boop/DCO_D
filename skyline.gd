extends "res://places.gd"

# A single layer per building is parented to its removable roof. Rings,
# handrails and service lines use the local coordinate system of the facade.
const ZINC = "818a87"
const SLATE = "3c484a"
const BONE = "c0b89d"
const WOOD = "795236"
const COVER = ["557b78","ab6339","63805a","54697c"]
const SIDING = ["917961","a49581","927056","807f71","a88e74"]
const ROOF = ["445956","784337","515a64","6d5944","485341"]

func finish_layer(w,parent,origin,casts=true):
	var layer = bake(w,origin)
	if parent!=w: layer.reparent(parent,false)
	if casts: layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func variety(site,n):
	return posmod(int(site.x*.32+site.y*.13)+n*5,5)

func exterior(w,root,k,x,z,floors,n):
	var v = variety(Vector2(root.position.x,root.position.z),n)
	var top = 2.88*floors
	var trim = COVER[n]
	# Deep sills, downpipes, foundation plinths and a service panel.
	for s in [-1,1]:
		var sx = s*(x-.34)
		part(sx,top*.5,z+.29,.099,top,.1,SLATE)
		for j in floors:
			for h in [.38,2.45]: part(sx,j*2.88+h,z+.29,.153,.079,.143,ZINC)
		part(s*(x+1)*.5,.26,z+.184,x-.99,.44,.078,"625b50")
		if s<0 or k not in [0,2]: part(s*(x+.19),.28,-.16,.116,.43,2*z-.32,"625b50")
	part(-1.35,1.37,z+.275,.42,.64,.2,ZINC)
	for j in 4: part(-1.35,1.29+j*.06,z+.382,.31,.023,.022,INK)
	part(-1.4,.739,z+.26,.054,.7,.074,SLATE)
	if k<=2:
		# Rain gutters and a capped flue. The shadow gap under each course
		# is in the siding shader, so it costs no extra draw calls.
		for s in [-1,1]:
			part(0,top-.11,s*(z+.322),x*2+.74,.128,.159,SLATE)
			for j in range(-x,x,2): part(j,top-.19,s*(z+.277),.083,.087,.29,WOOD)
		part(-x*.63,top+1.97,1.64,.94,.14,.96,INK)
		for s in [-1,1]: part(-x*.63+.202*s,top+2.15,1.64,.29,.34,.28,WOOD)
		# Shutters follow the actual glazed bays, clear of the entry.
		for j in range(-x+2,x,3):
			if abs(j)<2: continue
			for s in [-1,1]:
				var a = j+s*1.143
				part(a,1.52,z+.249,.29,1.49,.115,ROOF[v])
				for m in 7: part(a,.962+m*.18,z+.31,.264,.042,.02,SLATE)
		if n==2:
			for j in range(-x+1,x):
				if abs(j)<2: continue
				part(j,2.48,z+.62,.93,.104,.89,"694732")
	elif k==7:
		# A vertical stair window, safety bars and service bays break up the block.
		for level in range(floors):
			var slab = level*2.88
			part(x+.274,slab+1.43,.57,.283,2.88,2.73,SLATE)
			part(x+.437,slab+1.45,.57,.099,2.24,2.24,"648085")
			for j in 4: part(x+.504,slab+1.45,-.531+j*.73,.065,2.29,.054,ZINC)
			part(x+.53,slab+1.24,.57,.066,.062,2.32,BONE)
		if v%2==0:
			var tank = Vector3(3.5,top+1.2,1.3)
			w.drum(root,tank,1.017,2.1,"567276")
			for h in [.25,1.12,2.18]: w.drum(root,Vector3(3.5,top+h,1.3),1.051,.083,SLATE)
			w.drum(root,Vector3(3.5,top+2.34,1.3),1.041,.21,"415453",.31)
		else:
			for j in 4:
				for m in 2:
					part(-3.6+j*1.19,top+.39,1.43+m*1.54,1.16,.112,1.498,"354959")
					for l in 4: part(-3.6+j*1.19,top+.454,.84+l*.39+m*1.54,1.16,.027,.023,ZINC)
		for level in range(1,floors):
			var h = level*2.88
			for j in [-3,3]:
				# Balconies project over the pavement, above the collision plane.
				part(j,h+.04,z+.92,3.87,.194,1.44,"8c8980")
				for s in [-1,1]: part(j+s*1.85,h+.59,z+.93,.083,1.09,1.34,SLATE)
				for m in 10: part(j-1.73+m*.38,h+.61,z+1.58,.045,1.02,.048,INK)
				for y in [.23,1.07]: part(j,h+y,z+1.58,3.83,.062,.076,INK)
				if posmod(j+level+v,3)==0:
					part(j-.4,h+.77,z+1.638,1.03,.67,.058,CLOTH[posmod(v+level,4)])
					part(j-.4,h+.535,z+1.673,1.03,.065,.02,BONE)
				else:
					part(j+.65,h+.312,z+1.16,1.09,.357,.51,WOOD)
					for m in 5: part(j+.26+.19*m,h+.574,z+1.18,.213,.264+.1*sin(m),.288,"4f673d",0,sin(m)*.38)
		# Roof access, coping, cable run and satellite arrays.
		part(2.74,top+1.03,-2.2,3.62,2.06,2.72,"868980")
		part(2.74,top+2.13,-2.2,3.83,.153,2.92,SLATE)
		part(2.66,top+.95,-.79,.96,1.83,.138,INK)
		part(1.86,top+.2,.64,4.8,.186,.25,ZINC)
		for s in [-1,1]:
			var mast = Vector3(s*4.7,top+1.19,2.96)
			part(mast.x,mast.y,mast.z,.074,2.3,.074,INK)
			for y in [1.76,2.03,2.22]: part(mast.x,top+y,mast.z,1.17,.053,.065,ZINC,.48)
	elif k>=13:
		w.district_art.sign_text(w,root,w.city.KINDS[k],Vector3(0,2.61,z+.557),.0073)
		part(0,2.63,z+.37,4.87,.56,.291,INK)
		for s in [-1,1]:
			# Ribbed loading doors and yellow jambs.
			part(s*4,1.33,z+.348,3.97,2.58,.163,SLATE)
			for j in 14: part(s*4,.23+j*.17,z+.454,3.74,.128,.057,ZINC)
			for b in [-1,1]: part(s*4+b*1.95,1.26,z+.46,.122,2.32,.122,BRASS)
			part(s*4,2.73,z+.79,4.47,.141,1.29,trim)
		for j in 3:
			part(2.42,top+.42,j*2.21-2.2,5.1,.566,1.59,SLATE)
			for m in 5: part(.47+m*.976,top+.728,j*2.21-2.2,.887,.067,1.42,"739497")
		if k==13:
			for s in [-1,1]:
				var a = Vector3(-4.51+s,top+2.41,2.5)
				w.drum(root,a,.473,4.82,"884932")
				for h in [3.,3.78,4.67]: w.drum(root,Vector3(a.x,top+h,a.z),.5,.278,BONE if h<4 else INK)
			part(-4.51,top+.63,2.5,3.61,1.16,1.66,SLATE)
	else:
		# Utility parapet with conduit and a surface-mounted vent grille.
		part(-x+.53,top+.26,0,.24,.176,2*z-.5,SLATE)
		for j in 6: part(x+.249,2.13+j*.081,-z+1.355,.14,.042,1.19,ZINC)
	traces(w,root,k,x,z,floors,n)
	finish_layer(w,root,Vector2.ZERO)

func workshop(w,p,k,z):
	var city = w.city
	var back = 1-z
	# Desks and storage occupy the same cells as their collision volumes.
	city.fixture(w,p,-5,back,"TOOLBOX",{"Parts":5,"Crowbar":1})
	city.fixture(w,p,5,back,"DRAWERS",{"Bandage":2,"Water":1})
	city.desk(w,p+Vector2(1,back),true)
	for side in [-1,1]:
		city.fixture(w,p,side*5,2,"TOOLBOX" if k==13 else "ชั้นสินค้า",{"Parts":4,"Pipe":1} if k==13 else {"Food":2,"Water":2})
		for j in range(-z+2,z-1):
			part(side*1.63,.11,j,.069,.018,.93,BRASS)
		if k==13:
			for cx in [3,5]:
				var a = cx*side
				for j in range(-2,1): w.grid.set_point_solid(Vector2i(p+Vector2(a,j)))
				part(a,.59,-1,.85,1.,2.88,"3c6159")
				part(a,1.15,-1,.97,.154,2.91,STEEL)
				for j in [-2,0]: part(a,1.425,j,.92,.548,.619,"405351")
				for b in [-1,1]: part(a+b*.29,1.31,-1,.102,.149,1.38,INK)
				part(a,1.47,-1,.308,.318,1.62,STEEL)
				part(a,1.82,-1.9,.81,.343,.44,INK)
				for m in 4: part(a-.25+m*.165,1.82,-1.66,.081,.093,.054,RED if m==0 else BRASS)
		else:
			for b in [-2,0]:
				for i in range(3,7): w.grid.set_point_solid(Vector2i(p+Vector2(side*i,b)))
				for i in [2.62,4.5,6.38]: part(side*i,1.32,b,.113,2.52,.81,SLATE)
				for h in [.27,1.03,1.79]:
					part(side*4.5,h,b,3.9,.092,.84,"a66137")
					for j in 5:
						if posmod(j+int(h*8)+b,4)==0: continue
						var a = side*(3.1+j*.69)
						part(a,h+.32,b,.62,.531,.68,"9c7a51")
						part(a,h+.32,b+.352,.161,.118,.019,PAPER)
	cork(0,.21-z,"7c5a42",k)
	finish_layer(w,w,p)

func neighborhood(w,hub,n):
	match n:
		0:
			for lot in w.city.LOTS[0]:
				var site = hub+Vector2(lot[0],lot[1])
				if lot[2] not in [7,3,6,5]: continue
				for side in [-1,1]:
					part(side*4.39,.055,6.062,5.38,.027,1.074,"858277")
					for a in 7: part(side*(1.85+a*.77),.073,6.062,.025,.013,1.076,"56574f")
				if lot[2]==7:
					var tree = site+Vector2(-7,3)
					w.grid.set_point_solid(Vector2i(tree))
					part(-7,.232,3,.94,.448,.947,"797365")
					part(-7,1.64,3,.161,3.02,.164,"604536")
					for a in 7:
						var q = tree+Vector2.from_angle(a*2.398)*.704
						w.prop(w.pos(q,2.94+.59*sin(a*1.1)),Vector3(1.86,1.9,1.65),["435738","61713a","798043"][a%3],Vector3(0,a,0),true)
				finish_layer(w,w,site,false)
			for x in [-20,20,60]:
				for z in [-10,10]:
					for side in [-1,1]:
						for j in range(-4,5): part(j*.56,.09,side*4.16,.338,.012,1.59,PAPER)
					finish_layer(w,w,hub+Vector2(x,z),false)
		1:
			# Two rail spurs between the fabrication bays.
			for x in [19,21]:
				for j in range(-22,23):
					if abs(abs(j)-10)<4: continue
					part(x,.093,j,1.69,.073,.199,WOOD)
					for s in [-1,1]: part(x+s*.635,.137,j,.071,.071,1.,STEEL)
			for j in range(-6,7): part(10,.087,-20+j*.85,10.,.023,.105,BRASS,.28)
			finish_layer(w,w,hub,false)
		2:
			for parcel in [Vector2(-10,-21),Vector2(29,-21),Vector2(-28,0),Vector2(11,0),Vector2(-9,20),Vector2(28,20)]:
				var center = hub+parcel
				# Walkable planted rows are low enough to step over.
				for i in range(-5,6):
					part(i*1.13,.073,0,.744,.117,11.5,"664732")
					for j in range(-6,7):
						var h = .22+.11*sin(i*5+j*2+parcel.x)
						var q = center+Vector2(i*1.13,.84*j)
						w.prop(w.pos(q,h),Vector3(.66,h*1.86,.723),"7d924b" if (j+i)%2 else "627842",Vector3(.09,j,.1),true)
				for i in [-1,1]:
					part(i*6.37,.117,0,.124,.127,11.62,"706957")
				finish_layer(w,w,center,false)
		3:
			for x in [-30,-10]:
				var loc = hub+Vector2(x,-37)
				for j in range(-7,8): part(j,.081,2.13,.59,.021,.205,BRASS,.43)
				for j in [-6,0,6]:
					part(j,.09,3.01,3.74,.021,.108,PAPER)
				finish_layer(w,w,loc,false)

# Weathering is attached to the cutaway layer so no exterior dressing
# hangs in the air while the player is inside.
func traces(w,root,k,x,z,floors,n):
	var site = Vector2(root.position.x,root.position.z)
	var v = posmod(int(site.x*31+site.y*47)+w.run_seed,17)
	var top = floors*2.88
	if k in [1,2,7]:
		for level in floors:
			if (level+v)%3==1: continue
			var h = 1.51+2.88*level
			var bay = -x+2
			# Shards radiate from the impact behind the sash.
			for j in 6:
				var a = j*1.04+.21*sin(j)
				part(bay-.24+.182*cos(a),h+.065+.182*sin(a),z+.322,.375,.014,.018,"a6b1a7",0,a)
			if level>0 and (level+v)%2==0:
				for j in 2: part(bay,h+.36*j-.18,z+.35,1.93,.153,.081,"604732",0,.19-j*.35)
	if k in [0,1,2,7,14] and v%3!=0:
		# Vines cascade from the corner ledge. Individual pairs of leaves
		# are oriented along the stem, away from door and window handles.
		var edge = x-.43
		var highest = minf(5.76,top)
		for stem in 3:
			for j in range(5+posmod(stem*3+v,8)):
				var hx = edge-stem*.241+.098*sin(j*.73+stem)
				var y = highest-.19-j*.205
				part(hx,y,z+.384,.035,.231,.037,"524930",0,.32*cos(j*.73+stem))
				for s in [-1,1]:
					part(hx+.075*s,y+.041*s,z+.398+.014*cos(j),.149,.067,.049,["46583c","687342","53663e","818151"][posmod(j+v+s,4)],.31*s,.65*s)
	if k in [3,5,6]:
		# Emergency notices and quarantine tape on fixed wall panels.
		for j in range(3):
			var u = 1.296+.33*j
			part(u,1.414+.18*sin(j*3.),z+.316,.286,.406,.021,"d5cdb3",0,.091*j)
			part(u,1.523+.18*sin(j*3.),z+.334,.213,.048,.021,RED)
			for i in 3: part(u,1.43+.18*sin(j*3.)-.052*i,z+.334,.211,.016,.016,INK)
		for j in range(12):
			part(1.13+j*.331,.69+.066*j,z+.416,.341,.092,.03,BRASS if j%2 else INK,0,.197)
	if k==[8,10,9,11][n]:
		# A matching evacuation route sign at the destination.
		part(-1.82,1.8,z+.639,1.136,.807,.072,"243d36")
		for j in 3: part(-2.115+j*.27,1.8,z+.691,.124,.493,.041,"f1c045",0,-.23)
		for s in [-1,1]:
			part(-1.049,1.65+s*.108,z+.68,.359,.073,.047,PAPER,0,-s*.62)
	if k in [13,14]:
		for s in [-1,1]:
			for j in range(5):
				var h = .23+.21*j
				part(s*(2.36+.56*j),h,z+.509,.61,.046,.018,"725135",0,-.17*s)
