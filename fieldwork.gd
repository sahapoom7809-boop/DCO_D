extends RefCounted

# Shift equipment is temporary and never occupies an inventory slot.
# All grip positions are body-local. The boots and the stool share the
# floor plane even when the actor leans over a workbench.
func binoculars(w,t):
	w.block(t,Vector3.ZERO,Vector3(.17,.052,.066),"404941")
	for x in [-.07,.07]:
		w.drum(t,Vector3(x,0,-.02),.055,.156,"323936",.047).rotation.x=PI/2
		w.drum(t,Vector3(x,0,.086),.034,.073,"171e21").rotation.x=PI/2
		w.drum(t,Vector3(x,0,-.103),.041,.012,"478b94").rotation.x=PI/2
		w.drum(t,Vector3(x,0,-.073),.056,.012,"958059").rotation.x=PI/2

func radio(w,t):
	w.block(t,Vector3.ZERO,Vector3(.085,.197,.067),"262e30")
	w.block(t,Vector3(.021,.163,0),Vector3(.011,.162,.012),"242827")
	w.block(t,Vector3(.0,.048,.035),Vector3(.061,.034,.012),"9ccb83")
	for j in 4: w.block(t,Vector3(0,.006-j*.015,.034),Vector3(.058,.006,.009),"61615a")

func bag(w,t):
	w.oval(t,Vector3.ZERO,Vector3(.46,.261,.28),"837252")
	w.block(t,Vector3.ZERO,Vector3(.357,.215,.214),"837252")
	for side in [-1,1]:
		var x=side*.122
		w.block(t,Vector3(x,0,0),Vector3(.033,.267,.258),"433f34")
		w.block(t,Vector3(x,.023,-.133),Vector3(.044,.047,.013),"998864")
		w.block(t,Vector3(.192*side,0,0),Vector3(.079,.154,.177),"675e46")
	w.block(t,Vector3(0,.01,-.137),Vector3(.09,.044,.01),"dfc597")

func bench(w,p,k):
	var z=-.61
	for x in [-.38,.38]:
		for dz in [-.15,.15]:
			w.block(p,Vector3(x,.391,z+dz),Vector3(.062,.755,.054),"495054")
	for j in 3: w.block(p,Vector3(0,.756,z+.155*(j-1)),Vector3(.94,.068,.15),"805636" if j==1 else "95704a")
	w.block(p,Vector3(0,.33,z),Vector3(.86,.056,.33),"684935")
	for x in [-.382,.382]:
		w.block(p,Vector3(x,.72,z+.19),Vector3(.119,.094,.03),"626155")
		for dx in [-.038,.038]: w.drum(p,Vector3(x+dx,.726,z+.21),.012,.018,"9c9f98").rotation.x=PI/2
	for i in 4: w.block(p,Vector3(.11,.384+.049*i,z),Vector3(.44-.055*i,.043,.104),"926e4c" if i%2 else "866043")
	if k in [2,9]:
		w.block(p,Vector3(.035,.839,-.57),Vector3(.53,.093,.129),"4f5656" if k==2 else "c99f68")
		for x in [-.185,.139]: w.drum(p,Vector3(x,.884,-.57),.015,.029,"b5b7a8")
	else:
		for side in [-1.,1.]:
			var x=side*.24
			w.block(p,Vector3(x,.821,-.617),Vector3(.34,.055,.29),"434d38" if k==3 else "634839")
			for dz in [-.154,.154]: w.block(p,Vector3(x,.865,-.617+dz),Vector3(.34,.069,.018),"585948")
			for j in 6:
				if k==3: w.drum(p,Vector3(x-.122+j*.045,.898,-.665),.016,.109,"cc9e55").rotation.x=PI/2
				else: w.block(p,Vector3(x-.12+j*.044,.87,-.665),Vector3(.038,.044,.117),"909c96").rotation.y=j*.235

func prepare(w,g):
	var p=g.prop_root
	var t=g.tool
	var k=g.life.job
	if k==9: k=w.activities.equipment(w.construction.job.kind)
	p.scale=g.body.scale
	t.visible=true
	if k==6 or k==0 and (g.body==w.hero or g.hp<84 or w.recovery_team.resting(g)):
		t.add_child(Node3D.new())
		t.hide()
		return
	match k:
		0,6:
			for x in [-.266,.266]:
				for z in [-.181,.181]: w.drum(p,Vector3(x,.185,z),.027,.37,"444842")
			w.block(p,Vector3(0,.387,0),Vector3(.663,.092,.464),"b1b9a8" if k==0 else "88613d")
			if k==0:
				if w.camp==w.HOME or w.level(0)==0:
					w.drum(p,Vector3(.49,.881,-.13),.017,1.76,"acbbb6")
					w.block(p,Vector3(.448,1.728,-.13),Vector3(.124,.023,.023),"bab8a5")
					w.block(p,Vector3(.4,1.57,-.13),Vector3(.145,.258,.075),"a6cdc6")
				w.drum(t,Vector3.ZERO,.057,.104,"ecdfbc").rotation.z=PI/2
				w.drum(t,Vector3.ZERO,.058,.027,"bf5042").rotation.z=PI/2
				w.block(p,Vector3(-.468,.126,0),Vector3(.251,.192,.32),"933934")
				for dim in [Vector3(.045,.014,.139),Vector3(.139,.014,.045)]: w.block(p,Vector3(-.468,.223,0),dim,"eee7d6")
			else:
				for x in [-.245,.245]: w.block(p,Vector3(x,.656,.237),Vector3(.04,.572,.04),"4c4d41")
				for i in 3: w.block(p,Vector3(0,.72+i*.103,.241),Vector3(.62,.089,.056),"97704b")
				bag(w,mount(p,Vector3(.463,.121,-.153)))
		1:
			w.drum(t,Vector3(0,-.276,0),.023,1.109,"ad8558")
			w.drum(t,Vector3(0,-.741,0),.029,.129,"484c42")
			w.block(t,Vector3(0,-.816,0),Vector3(.231,.038,.081),"98958a")
			w.block(t,Vector3(0,-.856,.055),Vector3(.205,.115,.023),"6d7572").rotation.x=-.34
			if w.camp==w.HOME or w.level(1)==0:
				for j in 6:
					var v=Vector3(-.35+j*.14,.026,-.81+.051*sin(j*8.))
					w.oval(p,v,Vector3(.315,.12,.226),"503929")
					if j in [0,1,5]:
						for r in [-1,1]:
							w.oval(p,v+Vector3(r*.044,.101,0),Vector3(.066,.178,.088),"66864b" if j else "8ba353").rotation.z=-r*.73
		2,9:
			if k==9 or w.camp==w.HOME or w.level(k)==0: bench(w,p,k)
			w.drum(t,Vector3(0,.117,0),.023,.406,"bf8b53")
			w.drum(t,Vector3(0,-.021,0),.028,.164,"422f23")
			w.block(t,Vector3(0,.296,0),Vector3(.079,.085,.187),"636c70")
			w.block(t,Vector3(0,.296,-.093),Vector3(.088,.094,.031),"a4a999")
			w.block(t,Vector3(0,.296,.11),Vector3(.073,.053,.054),"434b4c")
			w.drum(t,Vector3(0,.216,0),.031,.067,"7a5135")
			for j in 3: w.drum(t,Vector3(0,-.079+.017*j,0),.029,.005,"b58a61")
		3,4:
			if k==9 or w.camp==w.HOME or w.level(k)==0: bench(w,p,k)
			if k==3: w.drum(t,Vector3.ZERO,.023,.121,"d8a154").rotation.x=PI/2
			else: w.block(t,Vector3.ZERO,Vector3(.11,.067,.128),"818986")
		5: radio(w,t)
		7:
			w.drum(t,Vector3.ZERO,.12,.135,"96533a",.142)
			w.drum(t,Vector3(0,.064,0),.143,.02,"dbd2b2")
			w.drum(t,Vector3(0,.075,0),.122,.008,"b18d4d")
			var spoon=mount(t,Vector3.ZERO)
			spoon.name="Spoon"
			w.drum(spoon,Vector3(.046,.024,0),.007,.183,"b7c4b9").rotation.z=-1.14
			w.oval(spoon,Vector3(-.059,-.022,0),Vector3(.071,.016,.048),"dbdfc8")
		8: binoculars(w,t)

func mount(parent,at):
	var n=Node3D.new()
	parent.add_child(n)
	n.position=at
	return n

func hands(w,b,l,r):
	w.loadout.grip(w,b,0,l)
	w.loadout.grip(w,b,1,r)

func scan(w,b,t,phase):
	var up=smoothstep(.17,.63,sin(phase))
	t.position=Vector3(0,1.16+.489*up,-.329+.044*up)
	t.rotation.x=-.73*(1.-up)
	b.get_node("Head").rotation=Vector3(-.138*(1.-up),.094*sin(phase*2.)*(1.-up),0)
	hands(w,b,t.position+Vector3(-.116,-.023,0),t.position+Vector3(.116,-.023,0))

func animate(w,g):
	var k=g.life.job
	var b=g.body
	var t=g.tool
	var u=g.life.time
	if k==6 or k==0 and (b==w.hero or g.hp<84 or w.recovery_team.resting(g)):
		w.rooms.lie_down(w,g,k==0)
		return
	var phase=u*3.33+g.id*1.42
	var wave=sin(phase)
	var cycle=fposmod(u*(1.13 if k==9 else .85)+.163*g.id,1.)
	if k in [1,2,9] and cycle>=.79 and g.get("work_phase",1.)<.79:
		w.mixer.play(w,"bench" if k!=1 else "earth1",g.p,-10.,11.,.77 if k==1 else .9 if k==9 else 1.08)
	g.work_phase=cycle
	var hit=smoothstep(.03,.58,cycle)-smoothstep(.6,.805,cycle)
	var pick=.5-.5*cos(phase*1.57)
	var sit=k in [0,6]
	var kneel=.35 if sit else .123-.047*wave if k==1 else .048 if k in [2,3,4,9] else .014
	var lean=[.17,.461-.138*wave,.27-.145*hit,.306,.28,.027,.192+.063*sin(phase*.45),.063,0.,.27-.145*hit][k]
	if k==8:
		if g.get("tower",false): b.position.y=2.76
		w.combat_pose(b,false,0.)
		b.rotation.y=PI+.57*sin(phase*.243)
		t.visible=true
		scan(w,b,t,phase*.38)
		return
	if k<6 and is_instance_valid(g.fixture): g.fixture.light_energy=(2.7 if w.night() else .45)+(.65 if k==2 and cycle>.79 and cycle<.84 else 0.)
	b.position.y=.061-kneel*b.scale.y
	b.get_node("Contact").position.y=(.075-b.position.y)/b.scale.y
	for j in 2:
		var s=j*2-1
		var z=-.426+.05*s if sit else .094*s if k in [1,2,9] else .027*s
		w.motion.stance(b,j,Vector3(s*(.157 if sit else .179),.117+kneel,z),0.,-.12*s,.163*s)
	var turn=.16*wave if k in [1,3,4] else -.138*hit if k in [2,9] else .026*wave
	var coat=b.get_node("Coat")
	coat.rotation=Vector3(-lean+.011*wave,turn,.025*wave)
	var pivot=Vector3(0,.91,0)
	coat.position=pivot-coat.basis*pivot
	var face=b.get_node("Head")
	face.position=coat.transform*Vector3(0,1.624,-.052)
	face.rotation=Vector3(-.367 if k in [0,1,2,3,4,6,9] else -.087,turn+.083*wave,.032*wave)
	if b.has_node("Slung"): w.loadout.carrier(b,b.get_node("Slung"))
	var left=Vector3(-.165,.991,-.376)
	var right=Vector3(.167,1.003,-.368)
	match k:
		0:
			left=Vector3(.111,1.086,-.371)
			t.position=Vector3(-.031,1.099+.058*wave,-.328+.073*cos(phase))
			right=t.position+Vector3(.055,0,0)
		1:
			t.position=Vector3(.026,1.021+.093*wave,-.446+.066*cos(phase))
			t.rotation=Vector3(.55+.229*wave,.05,-.18)
			left=t.transform*Vector3(0,-.197,0)
			right=t.position
		2,9:
			right=Vector3(.154+.077*hit,1.093+.313*hit,-.337+.068*hit)
			t.position=right
			t.rotation=Vector3(-2.172+2.52*hit,0.,-.039-.17*hit)
			left=Vector3(-.193,.954+kneel,-.534)
		3,4:
			t.position=Vector3(lerpf(-.191,.194,pick),.979+.147*absf(sin(phase*1.57)),-.517)
			t.rotation.y=.41*wave
			t.visible=sin(phase*1.57)>0
			right=t.position+Vector3(.039,.034,.017)
			left=Vector3(-.24,1.0+.04*wave,-.458)
		5:
			var listen=smoothstep(-.5,.44,sin(phase*.56))
			t.position=Vector3(.142+.059*listen,1.173+.348*listen,-.345+.189*listen)
			t.rotation.z=-.17
			right=t.position
			left=Vector3(.047,1.103,-.272)
		6:
			left.y+=.017*wave
			right.y-=.012*wave
		7:
			var eat=smoothstep(-.75,.79,wave)
			t.position=Vector3(-.055,1.174+.074*eat,-.363)
			left=t.position+Vector3(-.119,-.036,.016)
			var spoon=t.get_node("Spoon")
			spoon.position=Vector3(.086+.042*eat,.105+.211*eat,.012+.141*eat)
			right=t.position+spoon.position+Vector3(.095,.049,0)
	if k==9 and not w.construction.job.is_empty():
		w.activities.build_pose(w,g,w.construction.job.kind)
		return
	hands(w,b,left,right)

# Foreign camps keep their own tools. Do not allocate or remove mesh
# children in the patrol loop. A deployed or fighting guard uses neither.
func kit(w,g,kind):
	if not g.has("kits"): g.kits={}
	if not g.kits.has(kind):
		var root=mount(g.body,Vector3.ZERO)
		g.kits[kind]=root
		match kind:
			"cargo": bag(w,root)
			"scope": binoculars(w,root)
			"set": radio(w,root)
			"log":
				w.block(root,Vector3.ZERO,Vector3(.237,.019,.322),"956f40")
				w.block(root,Vector3(0,.012,0),Vector3(.206,.008,.286),"d5ccab")
				for j in 5: w.block(root,Vector3(-.01,.017,-.066+j*.029),Vector3(.142,.003,.007),"817a60")
				w.block(root,Vector3(0,.021,-.127),Vector3(.079,.021,.037),"696960")
	g.kits[kind].visible=true
	g.in_hand=g.kits[kind]
	return g.in_hand

func stow(g):
	if g.get("in_hand")!=null:
		g.in_hand.visible=false
		g.in_hand=null

func carry(w,g):
	var t=kit(w,g,"cargo")
	t.rotation.x=-.12
	t.position=Vector3(.012,1.067+.014*sin(g.body.get_meta("gait",0.)*2.),-.357)
	hands(w,g.body,t.position+Vector3(-.201,-.04,0),t.position+Vector3(.201,-.04,0))

func post(w,f,g,dt):
	var b=g.body
	g.post_time=g.get("post_time",float(3*f.id+5*g.id))+dt
	var u=g.post_time
	if g.id>=2:
		var s=-1 if g.id==2 else 1
		var i=int(u/9.)%4
		var point=f.base+[Vector2(s*2.6,6.91),Vector2(s*5.74,6.),Vector2(s*4.63,6.83),Vector2(s*3.18,5.85)][i]
		if not w.floor_clear(point): point=g.home
		g.task="เดินตรวจรั้ว"
		if not w.townsfolk.walk(w,g,point,dt,1.66,.27): return
		b.rotation.y=PI+.45*sin(u*.92)+.18*s
		if i==1: b.rotation.y=-PI*.5*s+.34*sin(u*.84)
		if i==3:
			g.task="รายงานเวร"
			call_in(w,g,u)
		else:
			g.task="ส่องดูแนวรั้ว"
			scan(w,b,kit(w,g,"scope"),u*1.06)
		return
	g.task="ต้องการชุดยา" if f.state=="sos" else "ดูแลคลัง"
	if not w.townsfolk.walk(w,g,g.home,dt,2.6,.28): return
	b.rotation.y=PI+.21*sin(u*.57)
	if f.state=="sos" or fmod(u,17.)>=11.:
		if f.state!="sos": g.task="ติดต่อรถส่งของ"
		call_in(w,g,u)
	else:
		g.task="ตรวจรายการเสบียง"
		var t=kit(w,g,"log")
		t.position=Vector3(-.047,1.182,-.359)
		t.rotation.x=-.565
		b.get_node("Head").rotation=Vector3(-.42,.061*sin(u*1.5),.031)
		hands(w,b,t.transform*Vector3(-.115,0.,.041),t.transform*Vector3(.042+.057*sin(u*3.),.046,.108*fmod(u,2.)-.104))

func call_in(w,g,u):
	var t=kit(w,g,"set")
	t.position=Vector3(.178,1.512+.019*sin(u*2.),-.197)
	t.rotation.z=.11
	hands(w,g.body,Vector3(.04,1.064,-.241),t.position)
	g.body.get_node("Head").rotation=Vector3(-.138,-.202,-.086)
