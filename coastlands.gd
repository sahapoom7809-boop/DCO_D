extends RefCounted

# Radii at 15 degree intervals. Inland corners stay outside the playable
# coast because the upper floors occupy isolated cells there.
const RADII=[349.,356.,265.,235.,292.,282.,351.,312.,233.,259.,267.,344.,349.,288.,247.,267.,305.,274.,346.,290.,273.,238.,281.,310.]
const SITES=[Vector2(286,79),Vector2(0,288),Vector2(-289,43)]
const NAMES=["ตลาดปลาปลายแหลม","คลินิกอ่าวใต้","สถานีพิทักษ์ป่าตะวันตก"]
const COLOR=["19777b","238264","995b30"]
const ROADS=[
	[Vector2(295,31),Vector2(305,34),Vector2(305,52),Vector2(299,68),Vector2(299,92),Vector2(277,92),Vector2(251,92)],
	[Vector2(-37,226),Vector2(-44,253),Vector2(-44,288),Vector2(-24,300),Vector2(25,300)],
	[Vector2(-300,-18),Vector2(-314,-15),Vector2(-316,6),Vector2(-316,50),Vector2(-295,56),Vector2(-263,56)]]
const HOUSES=[
	[Vector2(263,78),Vector2(310,78),Vector2(264,106)],
	[Vector2(-22,287),Vector2(23,286),Vector2(21,314)],
	[Vector2(-306,42),Vector2(-267,42),Vector2(-291,69)]]
var enabled=false
var found=[]
var radii=PackedFloat32Array()

func setup(w):
	if not enabled: return
	# The terrain shader, collision and map all use the same profile.
	var image=Image.create(240,1,false,Image.FORMAT_RGBA8)
	for i in 240:
		var a=TAU*i/240
		var j=int(i/10)
		var r=lerpf(RADII[j],RADII[(j+1)%24],smoothstep(0.,1.,(i%10)/10.))
		r+=5.*sin(a*13.)+3.*cos(a*23.)+1.6*sin(a*47.)
		radii.append(r)
		var packed=roundi(r*128.)
		image.set_pixel(i,0,Color8(packed>>8,packed&255,0))
	w.asphalt.set_shader_parameter("profile",ImageTexture.create_from_image(image))
	w.asphalt.set_shader_parameter("coastal",true)

func radius(a):
	var k=fposmod(a,TAU)*240./TAU
	var i=floori(k)
	return lerpf(radii[i%240],radii[(i+1)%240],k-i)

func build(w):
	if not enabled: return
	for i in SITES.size():
		var site=SITES[i]
		w.make_road(ROADS[i],false)
		w.city.landmarks[site]=i
		w.city.build(w,site,2,i+1,true)
		for p in HOUSES[i]:
			w.city.build(w,p,0,i+1,true)
		var lane=site+Vector2(0,6)
		w.make_road([lane,lane+Vector2.DOWN*7],false)
		# Wooden forecourt and painted directional board beside the door.
		for step in 8:
			w.prop(w.pos(lane+Vector2(0,step*.44),.16),Vector3(4.8,.09,.422),"937251" if step%2 else "805e44")
		for side in [-1,1]:
			w.prop(w.pos(lane+Vector2(side*2.,1.3),.58),Vector3(.16,1.,.16),"594935")
		var roof=w.city.buildings[site].roof
		w.block(roof,Vector3(0,2.66,5.68),Vector3(6.,.86,.21),COLOR[i])
		w.district_art.sign_text(w,roof,NAMES[i],Vector3(0,2.66,5.81),.0077)
		for j in 12:
			w.block(roof,Vector3(-2.75+j*.5,2.05,5.69),Vector3(.5,.085,1.4),"e4d4a8" if j%2 else COLOR[i]).rotation.x=.15
	beacon(w,Vector2(310,103))
	canopy(w,Vector2(-13,311))
	lookout(w,Vector2(-269,69))

func beacon(w,p):
	w.obstacle(p,1.7)
	for i in 5:
		w.drum(w,w.pos(p,1.+2*i),1.69-.13*i,2.02,"c05b3c" if i%2 else "eae0c9",1.56-.13*i)
	w.drum(w,w.pos(p,10.),1.64,.24,"373f47")
	w.drum(w,w.pos(p,10.82),.88,1.48,"ffde87")
	w.drum(w,w.pos(p,11.83),1.21,.66,"863e33",.18)
	w.drum(w,w.pos(p,12.5),.046,1.2,"393f44")
	w.prop(w.pos(p+Vector2(0,1.65),1.1),Vector3(1.1,2.2,.16),"584639")
	w.prop(w.pos(p+Vector2(0,1.75),1.58),Vector3(.68,.52,.07),"375260")
	w.prop(w.pos(p+Vector2(.37,1.79),.94),Vector3(.09,.14,.11),"cfb06c")
	for y in [3.1,5.9,8.4]:
		w.prop(w.pos(p+Vector2(0,1.72-.065*y),y),Vector3(.46,.71,.11),"3b555c")
	for i in 8:
		var v=Vector2.from_angle(i*TAU/8.)
		w.prop(w.pos(p+v*.9,10.8),Vector3(.1,1.58,.1),"273b42")
		w.prop(w.pos(p+v*1.48,10.46),Vector3(.07,.88,.07),"344650")
		w.prop(w.pos(p+v*1.38,10.9),Vector3(.07,.06,1.16),"344650",Vector3(0,-v.angle(),0))
	var light=OmniLight3D.new()
	w.add_child(light)
	light.position=w.pos(p,10.81)
	light.light_color=Color("ffd582")
	light.light_energy=3.
	light.omni_range=13.

func canopy(w,p):
	for side in [-1,1]:
		var panel=w.block(w,w.pos(p+Vector2(side*1.5,0),3.55),Vector3(3.34,.09,5.5),"d7d0ab")
		panel.rotation.z=-side*.26
		panel.visible=false
		w.upper_cover.append(panel)
		for z in [-2,2]:
			var leg=p+Vector2(side*3,z)
			w.grid.set_point_solid(Vector2i(leg))
			w.prop(w.pos(leg,1.55),Vector3(.12,3.1,.12),"415356")
		w.city.bed(w,p+Vector2(side*2,-1),true)
	for size in [Vector3(.77,.22,.04),Vector3(.22,.77,.04)]:
		w.prop(w.pos(p+Vector2(0,2.54),3.44),size,"188661")

func lookout(w,p):
	w.obstacle(p,1.75)
	for a in [-1,1]:
		for b in [-1,1]:
			w.prop(w.pos(p+Vector2(a*1.14,b*1.14),3.),Vector3(.22,6.,.22),"574634")
		for i in 2:
			w.prop(w.pos(p+Vector2(0,a*1.14),1.5+3*i),Vector3(.15,3.7,.15),"977254",Vector3(0,0,.64*a))
	w.prop(w.pos(p,6.),Vector3(4.6,.3,4.6),"70533b")
	w.prop(w.pos(p,6.77),Vector3(3.2,1.31,3.2),"9c6a40")
	w.prop(w.pos(p,7.88),Vector3(3.12,.92,3.12),"375862")
	w.prop(w.pos(p,8.56),Vector3(4.3,.26,4.3),"34574c")

func interior(w,p,i):
	var c=w.city
	# Two work bays with a clear central aisle and separate storage.
	for side in [-1,1]:
		for x in ([4,5] if i==0 else [2,4,5]): c.divide(w,p,side*x,0,true)
		c.desk(w,p+Vector2(2*side,2),i!=0 and side==1)
		for j in 3:
			w.prop(w.pos(p+Vector2(side*(1.7+.25*j),2),1.04),Vector3(.15,.22,.16),[COLOR[i],"ddd5b7","607785"][j])
	c.fixture(w,p,-5,3,"DRAWERS",{"Alarm":1,"Bandage":1})
	match i:
		0:
			c.fixture(w,p,5,3,"PANTRY",{"Food":3,"Snack":1})
			for side in [-1,1]:
				# Suspended signs above the ice counter.
				var q0=p+Vector2(2*side,-3)
				for dx in [-.62,.62]:
					w.prop(w.pos(q0+Vector2(dx,0),2.94),Vector3(.026,.93,.026),"364344")
				w.prop(w.pos(q0,2.25),Vector3(1.75,.54,.07),"205857")
				w.district_art.sign_text(w,w,"ปลาทะเล" if side<0 else "ปลาน้ำจืด",w.pos(q0+Vector2(0,.05),2.25),.0051)
				c.fixture(w,p,side*5,-4,"FRIDGE",{"Food":4,"Water":2})
				for z in [-3,-2]:
					var q=p+Vector2(2*side,z)
					w.grid.set_point_solid(Vector2i(q))
					w.rig.low[Vector2i(q)]=1.2
					w.prop(w.pos(q,.49),Vector3(1.,.88,.99),"6297a3")
					w.prop(w.pos(q,.95),Vector3(.94,.08,.95),"d6ebea")
					for j in 3:
						var fish=q+Vector2(0,.27*j-.28)
						w.prop(w.pos(fish,1.05),Vector3(.61,.16,.18),"779299",Vector3.ZERO,true)
						w.prop(w.pos(fish+Vector2(.3,0),1.04),Vector3(.14,.08,.21),"536e71")
		1:
			c.fixture(w,p,5,3,"MEDICINE",{"Medkit":2,"Bandage":3})
			for side in [-1,1]:
				c.bed(w,p+Vector2(side*2,-3),true)
				c.fixture(w,p,5*side,-4,"MEDICINE",{"Medkit":2,"Cure":1,"Bandage":1})
				for z in [-3,-2]:
					w.prop(w.pos(p+Vector2(side*1.2,z),1.28),Vector3(.05,2.1,.98),"73a299")
		2:
			c.fixture(w,p,5,3,"TOOLBOX",{"Parts":3,"Axe":1})
			c.fixture(w,p,-5,-4,"GUN LOCKER",{"Rifle":1,"Rifle rounds":10})
			c.fixture(w,p,5,-4,"MEDICINE",{"Bandage":2,"Medkit":1})
			c.desk(w,p+Vector2(-2,-3),true)
			c.desk(w,p+Vector2(2,-3),false)
			for j in 5:
				w.prop(w.pos(p+Vector2(2+j*.11,-3),1.06),Vector3(.1,.27,.35),"bc9b62" if j%2 else "6e4035")

func provision(w):
	if not enabled: return
	# Guarantee a useful local supply before the daily stock is recorded.
	for i in SITES.size():
		var point=SITES[i]+[Vector2(-5,-4),Vector2(5,-4),Vector2(5,3)][i]
		var key=["Food","Cure","Parts"][i]
		var items=w.caches[point].items
		items[key]=maxi(1,items.get(key,0))

func visit(w,p):
	if p not in w.city.landmarks or p in found: return
	found.append(p)
	var text="ค้นพบ "+NAMES[w.city.landmarks[p]]
	w.bonds.news(w,text)
	w.notice=text
	w.notice_time=3.
	if w.auto_save: w.checkpoint()
