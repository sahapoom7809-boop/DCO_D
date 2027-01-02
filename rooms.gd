extends RefCounted

# The command room shares three walls with the wings. Room coordinates are
# relative to its map table. Workstations always face the rear wall.
const INDOOR=[0,2,3,5]
const LOCATION=["ปีกซ้าย","สวนด้านหน้า","ห้องด้านหลัง","ปีกขวา","ลานคัดแยก","ห้องหลังขวา"]
const WALL=["907453","acbfb9","86827a","626e61","c09360","688388"]
const ROOF=["754732","9eb3a5","77533e","4a6259","a68350","426574"]
const WOOD=["814f30","736555","5a4639","595441","956038","564c41"]
const IRON="414948"
const TRIM="443a32"

func style(i):
	return [3,1,1,2,5,3][i-6] if i>=6 else i

func extents(i):
	i=style(i)
	return [7,8,8,7,6,8][i]

func anchor(w,site,k):
	return position(w,site,w.forts[site].layout.find(k))

func position(w,site,k):
	var i=style(w.SITES.find(site))
	var side=extents(i)-1
	var garden=[Vector2(3,4),Vector2(2,5),Vector2(4,6),Vector2(3,6),Vector2(4,4),Vector2(3,4)]
	var salvage=[Vector2(-2,4),Vector2(-2,4),Vector2(-4,5),Vector2(-4,5),Vector2(-2,4),Vector2(-3,4)]
	return site+[Vector2(-side,-1),garden[i],Vector2(0,-4),Vector2(side,-1),salvage[i],Vector2(4,-5)][k]

func footprint(w,site,k):
	var origin=anchor(w,site,k)
	var slot=w.forts[site].layout.find(k)
	var offsets=[Vector2.ZERO]
	if slot==0: offsets.append(Vector2.RIGHT)
	if slot==3: offsets.append(Vector2.LEFT)
	if slot in [2,5] and k!=5: offsets+=[Vector2.LEFT,Vector2.RIGHT]
	if slot==1: offsets.append(Vector2.RIGHT)
	if slot==4: offsets.append(Vector2.LEFT)
	return offsets.map(func(q):return origin+q)

func blocked(w,site,k):
	for p in footprint(w,site,k):
		if (w.player-p).abs().x<.82 and (w.player-p).abs().y<.82 or w.inside_car(p,.68): return true
	return false

func expose(w,site):
	var f=w.forts[site]
	var q=w.player-site
	var reveal=absf(q.x)<extents(w.SITES.find(site))+1.25 and q.y>=-7.1 and q.y<3.55
	if not reveal and site==w.camp:
		for g in w.guards:
			if g.active and g.life.job in INDOOR and g.p.distance_to(w.player)<8.5:
				reveal=true
				break
	if w.shoulder: reveal=false
	f.roof.visible=not reveal
	for k in f.models:
		if k in INDOOR and f.models[k].has_meta("antenna"):
			f.models[k].get_meta("antenna").visible=not reveal

func inside(w,p):
	if w.camp==w.HOME: return -1
	var d=p-w.camp
	if d.x>2 and d.x<6 and d.y< -2 and d.y> -6: return 5
	if absf(d.x)<2 and d.y< -2 and d.y> -5: return 2
	if absf(d.y)>=2 or absf(d.x)>=extents(w.SITES.find(w.camp)): return -1
	if absf(d.x)<w.forts[w.camp].width: return -1
	return 0 if d.x<0 else 3

func geometry(w,i):
	var site=w.SITES[i]
	i=style(i)
	var f=w.forts[site]
	var edge=extents(i)
	var span=f.width
	var roof=f.roof
	# Long eaves, drip edges and shallow seams continue the existing building.
	for side in [-1,1]:
		var size=float(edge-span)
		var cx=side*(span+size*.5)
		var pitch=.105 if i in [0,4] else .052
		var cover=w.block(roof,Vector3(cx,2.22+size*pitch*.5,0),Vector3(size+.54,.13,4.69),ROOF[i])
		cover.rotation.z=-side*pitch
		for z in 12:
			w.block(cover,Vector3(0,.077,z*.397-2.19),Vector3(size+.56,.043,.046),"4d4c44")
		w.block(cover,Vector3(side*(size*.5+.21),-.049,0),Vector3(.12,.18,4.72),TRIM)
		for z in [-1,1]:
			w.block(cover,Vector3(0,-.052,z*2.32),Vector3(size+.55,.18,.095),TRIM)
		var shade="80634a" if i in [0,4] else "8e9082"
		for end in [-1,1]:
			w.block(roof,Vector3(cx,2.081,end*2.027),Vector3(size,.298,.137),WALL[i])
			for plank in 6:
				var dx=(plank+.5)*size/6.
				var h=(size-dx)*pitch
				w.block(roof,Vector3(side*(span+dx),2.181+h*.5,end*2.027),Vector3(size/6.+.018,h+.041,.124),WALL[i])
		for row in 15:
			w.prop(w.pos(site+Vector2(cx,(row-7)*.26),.059),Vector3(size,.055,.254),shade if row%4 else WOOD[i])
		for x in [-1,1]:
			for z in [-1,1]:
				w.prop(w.pos(site+Vector2(cx+x*(size*.5-.14),z*1.86),1.09),Vector3(.14,2.04,.14),TRIM)
		# A front window with sill and an exterior jamb visible from the yard.
		var glass=site+Vector2(cx+side*.49,2.12)
		w.block(f.front,w.pos(glass,1.31),Vector3(1.21,.73,.05),"3b5455")
		for z in [-1,1]:
			w.block(f.front,w.pos(glass+Vector2(0,.05),1.31+z*.39),Vector3(1.39,.078,.145),WOOD[i])
		for x in [-.61,0,.61]:
			w.block(f.front,w.pos(glass+Vector2(x,.052),1.31),Vector3(.065,.78,.065),"c6b895")
		w.block(f.front,w.pos(glass+Vector2(0,.08),.86),Vector3(1.49,.089,.32),TRIM)
	var east=w.block(roof,Vector3(4,2.294,-4.08),Vector3(4.52,.15,4.56),ROOF[i])
	east.rotation.x=.079
	for n in 12: w.block(east,Vector3(-2.09+n*.38,.08,0),Vector3(.04,.05,4.57),IRON)
	w.prop(w.pos(site+Vector2(4,-4),.063),Vector3(4,.059,4),"756d60")
	for z in 7: w.prop(w.pos(site+Vector2(4,-5.5+.5*z),.095),Vector3(3.8,.006,.02),TRIM)
	var back=w.block(roof,Vector3(0,2.32,-3.6),Vector3(4.45,.14,3.53),ROOF[i])
	back.rotation.x=.104
	for x in 12: w.block(back,Vector3(-2.12+x*.38,.082,0),Vector3(.037,.04,3.55),IRON)
	w.block(back,Vector3(0,0,-1.76),Vector3(4.54,.19,.13),TRIM)
	w.prop(w.pos(site+Vector2(0,-3.5),.058),Vector3(4,.064,3),"746e60")
	for z in [-3.4,-4.2]:
		w.prop(w.pos(site+Vector2(0,z),.092),Vector3(3.8,.006,.019),"413d35")
	# Worn carpets and thresholds remain visible when the room is not yet fitted.
	for offset in [Vector2(-span-1,0),Vector2(span+1,0),Vector2(0,1)]:
		var col=["7b4032","627e75","726145","5e5948","9b663d","4f686e"][i]
		w.prop(w.pos(site+offset,.099),Vector3(1.38,.018,1.28),col)
		for x in [-.6,.6]: w.prop(w.pos(site+offset+Vector2(x,0),.111),Vector3(.037,.006,1.24),"bf9d70")

	domestic(w,w.SITES.find(site))

func table(w,t,x,z,width,wood):
	w.block(t,Vector3(x,.769,z),Vector3(width,.084,.72),wood)
	for dx in [-1,1]:
		for dz in [-1,1]:
			w.block(t,Vector3(x+dx*(width*.5-.082),.365,z+dz*.265),Vector3(.072,.73,.073),IRON)
	w.block(t,Vector3(x,.286,z-.20),Vector3(width-.13,.078,.094),TRIM)
	w.block(t,Vector3(x,.676,z+.29),Vector3(width-.09,.117,.046),"613e2b")

func casework(w,t,x,z,width,tone):
	w.block(t,Vector3(x,.44,z),Vector3(width,.86,.57),tone)
	w.block(t,Vector3(x,.881,z),Vector3(width+.054,.05,.616),"acaa92")
	for j in 3:
		var y=.185+j*.262
		w.block(t,Vector3(x,y,z+.308),Vector3(width-.046,.231,.055),"697771")
		w.block(t,Vector3(x,y+.032,z+.356),Vector3(.198,.028,.045),"d9c7a3")

func bottle(w,t,x,y,z,tone):
	w.drum(t,Vector3(x,y+.078,z),.047,.153,tone)
	w.drum(t,Vector3(x,y+.084,z),.049,.06,"e1dbc3")
	w.drum(t,Vector3(x,y+.167,z),.038,.034,"eee9d7")

func ward(w,t,n):
	if n==1:
		# Upholstered examination couch, rolled linen and a wall-mounted pharmacy.
		for x in [-.34,1.33]:
			for z in [-.34,.23]:
				w.drum(t,Vector3(x,.27,z),.032,.48,IRON)
				w.drum(t,Vector3(x,.067,z),.059,.044,"323b40").rotation.z=PI/2
		w.block(t,Vector3(.5,.461,-.052),Vector3(1.92,.068,.812),IRON)
		w.block(t,Vector3(.5,.565,-.05),Vector3(1.9,.167,.78),"d8d3bd")
		w.oval(t,Vector3(-.15,.694,-.05),Vector3(.55,.18,.654),"fff3da")
		for j in 8:
			w.block(t,Vector3(.68+j*.094,.663+.009*sin(j*2.),-.05),Vector3(.103,.057,.81),"577d76" if j%4 else "6c9488")
		w.block(t,Vector3(.68,.509,.349),Vector3(.139,.32,.031),"719c90")
		w.block(t,Vector3(.86,1.402,-.733),Vector3(1.08,.75,.243),"dae0ce")
		for x in [.613,1.116]:
			w.block(t,Vector3(x,1.41,-.598),Vector3(.466,.666,.051),"719897")
			w.block(t,Vector3(x,1.41,-.565),Vector3(.035,.25,.023),"f2ecdb")
		w.block(t,Vector3(.614,1.406,-.551),Vector3(.239,.052,.012),"f2ecdb")
		w.drum(t,Vector3(-.307,.983,-.49),.025,1.944,"adb8ad")
		w.block(t,Vector3(-.194,1.94,-.49),Vector3(.246,.023,.021),IRON)
		w.block(t,Vector3(-.07,1.756,-.49),Vector3(.151,.306,.093),"a8d0ca")
	elif n==2:
		w.block(t,Vector3(.82,1.001,-.60),Vector3(1.22,.052,.36),"d3d6c4")
		for i in 6: bottle(w,t,.332+.164*i,1.03,-.56,["b66e34","728879","9b593a"][i%3])
	else:
		w.block(t,Vector3(-.174,1.363,-.668),Vector3(.534,.415,.227),IRON)
		w.block(t,Vector3(-.174,1.363,-.549),Vector3(.46,.322,.023),"122623")
		for j in 8:
			w.block(t,Vector3(-.345+j*.049,1.36+[0.,0.,.07,-.06,0.,0.,.026,0.][j],-.531),Vector3(.064,.017,.009),"89e0a4").rotation.z=[0.,0.,1.11,-1.24,.69,0.,.49,-.49][j]

func workshop(w,t,n,wood):
	if n==1:
		table(w,t,0,-.02,2.81,wood)
		w.block(t,Vector3(0,1.384,-.76),Vector3(2.68,.923,.082),"664936")
		for z in [.966,1.81]: w.block(t,Vector3(0,z,-.701),Vector3(2.68,.045,.076),TRIM)
		for j in 8:
			var x=-1.12+j*.21
			var y=1.36+sin(j*1.31)*.094
			w.block(t,Vector3(x,y,-.668),Vector3(.043,.397,.053),"abb4af")
			w.block(t,Vector3(x,y+.17,-.665),Vector3(.109,.076,.067),"9caca8")
			w.block(t,Vector3(x,y-.158,-.663),Vector3(.07,.149,.07),"b46438" if j%2 else IRON)
		w.block(t,Vector3(.98,.942,.122),Vector3(.386,.25,.269),"345964")
		w.block(t,Vector3(.98,1.091,.122),Vector3(.419,.046,.286),"99a29c")
		w.drum(t,Vector3(.98,.948,.304),.026,.45,"bbbbab").rotation.z=PI/2
		w.block(t,Vector3(.06,.85,.17),Vector3(.455,.077,.13),IRON)
	elif n==2:
		casework(w,t,-.937,0,.658,"7c412e")
		w.drum(t,Vector3(-.947,1.153,.012),.207,.196,"848577").rotation.z=PI/2
		w.block(t,Vector3(-.951,1.061,-.124),Vector3(.362,.332,.26),"405d59")
	else:
		w.block(t,Vector3(.518,1.29,-.232),Vector3(.114,.926,.128),IRON)
		w.block(t,Vector3(.518,1.668,-.056),Vector3(.293,.259,.519),"b18a41")
		w.drum(t,Vector3(.518,1.346,.1),.032,.426,"c5b9a0")
		w.block(t,Vector3(.518,.884,.021),Vector3(.384,.123,.397),"424b49")

func locker(w,t,n):
	if n==1:
		table(w,t,-.5,0,1.89,"6b6944")
		w.block(t,Vector3(-.5,1.255,-.72),Vector3(1.89,1.22,.145),"363f3b")
		for h in [1.02,1.53]:
			w.block(t,Vector3(-.5,h,-.594),Vector3(1.85,.08,.14),"7a886b")
		for j in 3:
			var x=-.23+j*.264
			w.block(t,Vector3(x,1.112,-.453),Vector3(.117,.46,.112),"78533c").rotation.z=-.1
			w.block(t,Vector3(x,1.398,-.44),Vector3(.109,.309,.134),"202928")
			w.drum(t,Vector3(x,1.697,-.445),.022,.39,IRON)
			w.block(t,Vector3(x-.049,1.32,-.353),Vector3(.068,.136,.073),"252a29").rotation.z=.41
		for j in 7:
			w.drum(t,Vector3(.005+j*.048,.871,.133),.019,.106,"c7a566")
		w.block(t,Vector3(-.902,.934,-.036),Vector3(.572,.242,.411),"687148")
		w.block(t,Vector3(-.902,1.063,-.036),Vector3(.602,.05,.424),"798451")
		w.block(t,Vector3(-.902,.936,.181),Vector3(.159,.117,.022),"c3ae73")
	elif n==2:
		w.block(t,Vector3(-1.018,1.452,-.45),Vector3(.673,.829,.37),"536153")
		for j in 4:
			w.block(t,Vector3(-1.018,1.669-j*.066,-.256),Vector3(.46,.024,.042),"222f31")
		w.drum(t,Vector3(-.91,1.262,-.217),.059,.061,"c2af7c").rotation.x=PI/2
	else:
		for j in 2:
			w.block(t,Vector3(-.965,.217+j*.265,0),Vector3(.76,.237,.52),"676d4a")
			for x in [-1.18,-.747]:
				w.block(t,Vector3(x,.217+j*.265,.267),Vector3(.045,.236,.023),"383e35")

func communications(w,t,n):
	if n==1:
		table(w,t,.293,.04,.933,"6b5241")
		w.block(t,Vector3(.29,1.01,.07),Vector3(.691,.359,.343),"36423f")
		w.block(t,Vector3(.132,1.061,.252),Vector3(.284,.109,.022),"91c5ac")
		for j in 4:
			w.drum(t,Vector3(.036+j*.134,.922,.27),.039,.06,"bdae87").rotation.x=PI/2
		for j in 5: w.block(t,Vector3(.486,1.013+j*.029,.249),Vector3(.183,.013,.025),"172324")
		w.drum(t,Vector3(.568,1.441,-.076),.014,.719,IRON)
		var aerial=Node3D.new()
		t.add_child(aerial)
		t.set_meta("antenna",aerial)
		w.drum(aerial,Vector3(.15,3.383,.04),.043,2.51,"b2b2a5")
		for j in 3:
			w.block(aerial,Vector3(.15,4.566-.19*j,.04),Vector3(.839+j*.195,.032,.032),IRON)
	elif n==2:
		w.block(t,Vector3(.136,1.267,.051),Vector3(.351,.168,.28),"4c4c40")
		for j in 4: w.block(t,Vector3(.084,1.319-j*.028,.198),Vector3(.177,.012,.015),"252725")
		w.drum(t.get_meta("antenna"),Vector3(.15,3.972,.22),.096,.308,"d0d1bd",.497).rotation.x=1.07
	else:
		w.block(t,Vector3(.155,1.511,-.039),Vector3(.497,.302,.154),IRON)
		w.block(t,Vector3(.155,1.522,.049),Vector3(.43,.237,.034),"578b84")
		for j in 3: w.block(t,Vector3(.171,1.47+.041*j,.071),Vector3(.342,.013,.007),"abd6a8")
		w.drum(t.get_meta("antenna"),Vector3(.15,4.71,.04),.076,.146,"e87042")

func yard(w,t,k,n,small):
	if k==1:
		if n==1:
			w.block(t,Vector3(.5,.109,0),Vector3(1.82,.206,.827),"533c29")
			for s in [-1,1]:
				w.block(t,Vector3(.5,.133,s*.435),Vector3(1.96,.264,.066),"936442")
				w.block(t,Vector3(.5+.93*s,.133,0),Vector3(.076,.264,.835),"775136")
			for i in 6:
				for j in [-1,1]:
					var x=-.257+i*.299
					for l in 4:
						var a=l*PI/2+i
						w.oval(t,Vector3(x+cos(a)*.061,.304+.027*j,j*.178+sin(a)*.061),Vector3(.131,.258,.122),"618644" if l%2 else "96a953").rotation=Vector3(.816,-a,0)
		elif n==2:
			w.drum(t,Vector3(.5,.364,-.331),.028,1.827,"52594b").rotation.z=PI/2
			for i in 4: w.drum(t,Vector3(-.27+i*.498,.444,-.331),.022,.164,IRON)
		else:
			for x in [-.286,1.29]: w.block(t,Vector3(x,.82,-.31),Vector3(.052,1.64,.052),"826446")
			for j in 4:
				w.block(t,Vector3(.5,.668+j*.291,-.31),Vector3(1.645,.023,.023),"ad9e78")
				for i in 5:
					w.oval(t,Vector3(-.224+.327*i,.679+j*.29,-.302),Vector3(.14,.216,.082),"587b49").rotation.z=sin(j+i)
	elif n==1:
		table(w,t,-.45 if not small else 0,0,1.81 if not small else .89,"75644f")
		for i in 6:
			w.block(t,Vector3(-.211+i*.089,.861,-.04),Vector3(.054,.087,.39),"a3875b" if i%2 else IRON).rotation.y=i*.05
		w.drum(t,Vector3(-.975 if not small else -.197,.331,-.031),.239,.633,"8c4c35")
	elif n==2:
		w.block(t,Vector3(.017,1.12,-.362),Vector3(.854,.593,.055),"657970")
		for j in 4: w.block(t,Vector3(-.24+j*.147,1.159,-.313),Vector3(.08,.368,.051),"967353").rotation.z=-.08
	else:
		w.block(t,Vector3(.224,1.203,.122),Vector3(.219,.781,.237),IRON)
		w.drum(t,Vector3(.15,1.54,.129),.037,.671,"bd8b4f").rotation.z=1.26

func fit(w,site,k,t,n):
	if t.get_meta("tier",0)>=n: return
	t.set_meta("tier",n)
	var i=style(w.SITES.find(site))
	match k:
		0:
			if n==1: ward(w,t,n)
			else: bunk(w,t,n,.5,true)
		2:
			for x in ([0.] if n==3 else [-.96,.96]):
				var frame=Node3D.new()
				t.add_child(frame)
				frame.rotation.y=-PI*.5
				frame.position.x=x
				if n!=2: bunk(w,frame,1,0.,false)
				if n==1: continue
				bunk(w,frame,2,0.,false)
				for a in [-1,1]:
					for b in [-1,1]:
						w.block(frame,Vector3(.89*a,1.,.37*b),Vector3(.069,1.92,.069),IRON)
					w.block(frame,Vector3(0,1.87,.37*a),Vector3(1.74,.08,.05),IRON)
				for rung in 4:
					w.block(frame,Vector3(.91,.32+rung*.32,0),Vector3(.06,.06,.71),IRON)
		3: locker(w,t,n)
		5: communications(w,t,n)
		_: yard(w,t,k,n,false)
	if k in INDOOR and n==1:
		var x=[.5,0.,0.,-.5,0.,.27][k]
		var z=-.345 if k!=5 else -.185
		w.block(t,Vector3(x,2.95,z),Vector3(.81,.051,.145),"ded5b1")
		w.block(t,Vector3(x,2.99,z),Vector3(.87,.041,.16),IRON)

# Service fixtures are mounted inside wall depth, leaving the entire passage
# usable. Static crockery, rails and linen share the world's material batches.
func domestic(w,i):
	var site=w.SITES[i]
	i=style(i)
	var f=w.forts[site]
	var outer=extents(i)
	var timber=WOOD[i]
	var accent=WALL[i]
	var x=f.width*.5+.24
	var z=1.748
	var length=f.width-.83
	# A compact galley on the inner face of the front wall.
	w.prop(w.pos(site+Vector2(x,z),.436),Vector3(length,.723,.30),timber)
	w.prop(w.pos(site+Vector2(x,z),.833),Vector3(length+.048,.071,.392),"c4bca4")
	for side in [-1,1]:
		var door=site+Vector2(x+side*length*.244,z-.159)
		w.prop(w.pos(door,.479),Vector3(length*.456,.561,.041),accent)
		w.prop(w.pos(door+Vector2(-side*.13,-.039),.655),Vector3(.103,.032,.032),"c6ab75")
	var sink=site+Vector2(x-.233,1.74)
	w.prop(w.pos(sink,.876),Vector3(.49,.022,.31),"a4aea4")
	w.prop(w.pos(sink,.891),Vector3(.428,.014,.253),"445459")
	w.prop(w.pos(sink+Vector2(0,.128),1.01),Vector3(.032,.271,.034),"b6b8b4")
	w.prop(w.pos(sink+Vector2(0,.053),1.146),Vector3(.039,.035,.189),"b6b8b4")
	var stove=site+Vector2(x+.292,1.729)
	w.prop(w.pos(stove,.885),Vector3(.386,.054,.319),"353734")
	w.prop(w.pos(stove,.988),Vector3(.26,.233,.244),"535f5a",Vector3.ZERO,true)
	w.prop(w.pos(stove,1.08),Vector3(.221,.042,.221),"97988a",Vector3.ZERO,true)
	w.prop(w.pos(stove,1.125),Vector3(.072,.083,.073),TRIM)
	for side in [-1,1]:
		w.prop(w.pos(stove+Vector2(.143*side,0),1.02),Vector3(.083,.041,.037),TRIM)
	# Rest and mess areas share the same joinery as the fitted rooms.
	for side in [-1,1]:
		var cx=side*(outer+f.width)*.5
		var p=site+Vector2(cx,1.75)
		w.prop(w.pos(p,.517),Vector3(1.85,.098,.349),timber)
		for dx in [-.747,.747]:
			w.prop(w.pos(p+Vector2(dx,0),.286),Vector3(.101,.415,.281),TRIM)
		if side<0:
			w.prop(w.pos(p,.611),Vector3(1.81,.118,.347),"746c54")
			for j in 3:
				w.prop(w.pos(p+Vector2(-.563,.017),.731+j*.082),Vector3(.48,.083,.30),"e4d8b4" if j%2 else "718789")
		else:
			for j in 4:
				w.prop(w.pos(p+Vector2(.554,0),.593+j*.036),Vector3(.331,.06,.28),"d9d2b9",Vector3.ZERO,true)
			for j in 3:
				w.prop(w.pos(p+Vector2(-.661+j*.143,.018),.669),Vector3(.103,.204,.109),["975a3e","b9984c","537175"][j])
	# A distinct wall finish for each compound, with a continuous skirting.
	for side in [-1,1]:
		var size=outer-f.width
		var center=side*(outer+f.width)*.5
		var material="c4ccbd" if i==1 else "997358" if i in [0,4] else "687571"
		for j in 5:
			w.prop(w.pos(site+Vector2(center,-1.871),.246+j*.174),Vector3(size-.14,.163,.046),material)
		w.prop(w.pos(site+Vector2(center,-1.823),1.056),Vector3(size-.19,.084,.092),timber)
		if i in [2,3,5]:
			for n in 4:
				w.prop(w.pos(site+Vector2(center-.295+.2*n,-1.819),1.464),Vector3(.092,.393,.058),"b19557",Vector3(0,0,-.44))

func save(w):
	var result={}
	for site in w.forts:
		if w.forts[site].layout!=range(6): result[site]=w.forts[site].layout.duplicate()
	return result

func valid(layout):
	if not layout is Array or layout.size()!=6: return false
	for n in 6:
		if not layout[n] is int or layout.count(n)!=1 or layout[n] not in range(6) or (n in INDOOR)!=(layout[n] in INDOOR): return false
	return true

func mount(w,site,k,t):
	var slot=w.forts[site].layout.find(k)
	var center=[.5,.5,0.,-.5,-.45,.29]
	var scale_x=.65 if k==2 and slot in [0,3] else 1.
	var mid=center[slot] if slot in [0,1,3,4] else 0.
	t.position=w.pos(anchor(w,site,k)+Vector2(mid-center[k]*scale_x,0),.105 if k in INDOOR else .063)
	t.scale.x=scale_x

func bunk(w,t,n,x,medical):
	var y=.31+(n-1)*(.69 if medical else 1.12)
	var fabric="6ba6a2" if medical else "829058"
	for side in [-1,1]:
		for edge in [-1,1]:
			w.block(t,Vector3(x+side*.89,y-.05,edge*.37),Vector3(.064,.71,.06),IRON)
	w.block(t,Vector3(x,y,0),Vector3(1.91,.08,.85),"6b5540")
	w.block(t,Vector3(x,y+.107,0),Vector3(1.83,.15,.78),"e7ddc8")
	w.block(t,Vector3(x+.25,y+.195,0),Vector3(1.22,.062,.79),fabric)
	w.oval(t,Vector3(x-.64,y+.205,0),Vector3(.42,.16,.63),"faf0d5")
	if medical:
		for size in [Vector3(.18,.047,.02),Vector3(.046,.18,.02)]:
			w.block(t,Vector3(x+.42,y+.1,.414),size,"cd5146")

func at_station(w,p,k):
	if k==2 and w.loft.at_bed(w,p): return true
	if w.camp==w.HOME or w.level(k)<=0: return false
	var d=p-anchor(w,w.camp,k)
	return absf(d.x)<=.82 and d.y>=.66 and d.y<=1.54 and w.clear_line(p,p-Vector2.DOWN*maxf(0.,d.y-.85))

func lie_down(w,g,medical):
	var b=g.body
	var k=0 if medical else 2
	var number=0
	if b==w.hero:
		number=w.recovery_team.used(w) if medical else w.guards.filter(func(a):return a.joined and a.life.job==6).size()
	else:
		for a in w.guards:
			if a==g: break
			if a.joined and (a.life.job==0 and (a.hp<84 or w.recovery_team.resting(a)) if medical else a.life.job==6): number+=1
	var center=w.pos(w.recovery_team.ward(w),.9)
	var yaw=-PI*.5
	var upstairs=false
	if not medical and w.camp in w.loft.rooms:
		var hero_up=w.activities.active==7 and w.loft.at_bed(w,w.player)
		var lower=w.daily.beds(w)-2-int(w.activities.active==7 and not hero_up and b!=w.hero)
		if b==w.hero and hero_up or number>=lower or g.get("upstairs_rest",false):
			upstairs=true
			var slot=0 if b==w.hero and hero_up else 1 if hero_up else maxi(0,number-lower)
			center=w.pos(w.loft.rooms[w.camp]+Vector2(2.86,-1),.78+1.12*slot)
			yaw=PI*.5
	if not upstairs and w.camp!=w.HOME and k in w.forts[w.camp].models:
		var model=w.forts[w.camp].models[k]
		var capacity=w.level(k)*(1 if medical else 2)
		if number>=capacity:
			var remaining=number-capacity
			for j in w.daily.yard_nodes.size():
				if w.daily.addons(w)[j]!=(w.daily.MEDICAL if medical else w.daily.BUNK): continue
				if not medical and remaining>=2:
					remaining-=2
					continue
				center=w.daily.yard_nodes[j].position+Vector3(0. if medical else -.4+.8*remaining,.51,0)
				yaw=PI
				break
		elif medical:
			center=model.position+Vector3(.5,.865 if number==0 else .73+.69*number,-.05)
		else:
			center=model.position+Vector3([-.96,.96,-.96,.96,0.,0.][number]*model.scale.x,.735+1.12*int(number in [2,3,5]),0)
			yaw=PI
	b.rotation=Vector3(PI*.5,yaw,0)
	b.position=center-b.basis*Vector3(0,.9,0)
	b.get_node("Contact").hide()
	g.tool.hide()
	w.motion.reset_ankles(b)
	b.get_node("Coat").transform=Transform3D.IDENTITY
	b.get_node("Head").position=Vector3(0,1.624,-.052)
	for i in 2:
		var s=i*2-1
		w.bend_arm(b,i,Vector3(.26*s,1.1,-.07),Vector3(.11*s,.96,-.2))
