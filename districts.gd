extends RefCounted
const PLAN = [
	[[-12,-6],[-4,-10],[4,10],[13,12]],
	[[-11,-9],[0,-9],[11,-11],[-10,10]],
	[[9,-11],[11,0],[12,11],[-11,4]],
	[[-6,-9],[13,-3],[10,8],[0,12]],
	[[-11,10],[-1,12],[12,12],[10,-10]],
	[[-12,-11],[-12,0],[-11,11],[11,5]]
]
const WALLS = [["78503a","977152"],["d6d4bc","c1ccbe"],["84604b","645b52"],["e4ac70","b96a48"],["983b30","b48751"],["59848b","3f5661"]]
const ACCENT = ["354e43","2e7777","c28136","288681","ebdaad","d7873d"]
const SIGNS = ["d3eeb0","8eefdf","ffbe72","ffe2a4","ffce71","9fdafe"]
const ZONES = ["ชุมชนป่าสน","ศูนย์การแพทย์","เขตโรงงาน","ตลาดใต้ร่มปาล์ม","ทุ่งเกษตร","ท่าขนส่ง"]
const SHOP = [
	["บ้านป่าสน","โรงเลื่อย","กระท่อมริมห้วย","สหกรณ์ไม้"],
	["บ้านพักแพทย์","ฉุกเฉิน","หอพักพยาบาล","คลังเวชภัณฑ์"],
	["บ้านพักคนงาน","โรงหล่อ","บ้านวิศวกร","โรงกลึง"],
	["บ้านต้นปาล์ม","ตลาดสด","เรือนสีส้ม","ร้านอุปกรณ์"],
	["บ้านชาวไร่","โรงสี","เรือนสวน","คลังเมล็ดพันธุ์"],
	["บ้านกะลาสี","คลังสินค้า","บ้านชาวประมง","อู่ซ่อมเรือ"]]

func sign_text(w,parent,title,where,s):
	var label = Label3D.new()
	label.font = w.ui_font
	label.text = title
	label.position = where
	label.font_size = 64
	label.pixel_size = s
	label.outline_size = 7
	label.modulate = Color("ffedbe")
	label.visibility_range_end = 42
	parent.add_child(label)

func architecture(w,roof,i,j):
	var paint = ACCENT[i]
	if i in [0,4]:
		# Sloped tin roof, timber gable and purlins
		var pitch = .47 if i==0 else .32
		var peak = 2.6+3.44*tan(pitch)
		for side in [-1,1]:
			var center = Vector3(side*1.76,(2.6+peak)*.5,0)
			var panel = w.block(roof,center,Vector3(3.59/cos(pitch),.15,7.18),paint if i==0 else "704234")
			panel.rotation.z = -pitch*side
			for r in 18:
				w.block(panel,Vector3(0,.09,r*.402-3.41),Vector3(3.54/cos(pitch),.052,.036),"567263" if i==0 else "b36a4d")
			for z in [-3.55,3.55]:
				w.block(panel,Vector3(0,0,z),Vector3(3.64/cos(pitch),.24,.106),"b79465" if i==0 else "ded0aa")
		for r in range(-8,9):
			var h = (3.46-abs(r)*.38)*tan(pitch)
			for z in [-3.09,3.09]:
				w.block(roof,Vector3(r*.38,2.6+h*.5,z),Vector3(.374,h,.1),WALLS[i][j%2])
		w.block(roof,Vector3(0,peak+.08,0),Vector3(.25,.18,7.24),"544839")
		if i==0:
			w.block(roof,Vector3(-1.64,3.92,-1.48),Vector3(.6,1.83,.64),"864232")
			w.block(roof,Vector3(-1.64,4.83,-1.48),Vector3(.73,.14,.77),"4b443d")
			for n in 10:
				w.block(roof,Vector3(3.24,.27+.23*n,0),Vector3(.1,.18,6.21),"5c3826")
		else:
			for side in [-1,1]:
				w.block(roof,Vector3(side*1.99,1.44,3.45),Vector3(.114,2.12,.08),"e2c493").rotation.z = side*.89
	elif i==1:
		w.block(roof,Vector3(0,2.7,0),Vector3(6.8,.25,6.9),"d1cdc1")
		for z in [-3.33,3.33]: w.block(roof,Vector3(0,2.96,z),Vector3(6.78,.29,.12),paint)
		for x in [-3.31,3.31]: w.block(roof,Vector3(x,2.96,0),Vector3(.15,.29,6.66),paint)
		for n in 3:
			var rack = w.block(roof,Vector3(-1.83+n*1.85,3.11,-1.76),Vector3(1.72,.14,2.24),"234354")
			rack.rotation.x = .21
			for c in 6: w.block(rack,Vector3(-.77+c*.31,.08,0),Vector3(.019,.015,2.19),"7c969b")
		if j%2==1:
			for dims in [Vector3(2.53,.06,.68),Vector3(.68,.06,2.53)]:
				w.block(roof,Vector3(0,2.88,1.61),dims,"bd3937")
		for x in [-2.94,2.94]: w.block(roof,Vector3(x,1.34,3.35),Vector3(.25,2.68,.35),paint)
	elif i==2:
		for n in 3:
			var shed = w.block(roof,Vector3(0,3.13,n*2.16-2.22),Vector3(6.71,.175,2.44),"726757")
			shed.rotation.x = -.4
			w.block(roof,Vector3(0,3.12,n*2.16-1.16),Vector3(6.64,.88,.08),"37555c")
			for x in range(-3,4):
				w.block(roof,Vector3(x,3.12,n*2.16-1.1),Vector3(.088,.98,.07),"5c4834")
		for n in 2:
			var x = -2.4+n*.93
			w.drum(roof,Vector3(x,4.09,-2),.29,3.1,"9c4e35",.205)
			for k in 3: w.drum(roof,Vector3(x,5.42-.45*k,-2),.241,.16,"cec4a3")
		for n in 14: w.block(roof,Vector3(3.27,1.4,n*.46-2.98),Vector3(.09,2.8,.09),"463d34")
	elif i==3:
		for side in [-1,1]:
			var cover = w.block(roof,Vector3(0,3.03,side*1.72),Vector3(7.01,.23,3.72),"b96037")
			cover.rotation.x = .27*side
			for n in 23:
				w.block(cover,Vector3(n*.304-3.35,.115,0),Vector3(.115,.064,3.71),"dc8754" if n%3 else "9e432c")
		for n in 11:
			var awn = w.block(roof,Vector3(n*.54-2.7,2.25,3.77),Vector3(.545,.088,1.48),paint if n%2 else "e9c790")
			awn.rotation.x = .29
			w.block(roof,Vector3(n*.54-2.7,1.96,4.45),Vector3(.544,.2,.076),paint if n%2 else "e9c790")
	elif i==5:
		for n in 16:
			var a = (n+.5)*PI/16
			w.block(roof,Vector3(3.38*cos(a),2.6+1.69*sin(a),0),Vector3(.72,.14,7.11),"436675" if n%4 else "69848c").rotation.z = atan2(.5*cos(a),-sin(a))
			var h = 1.72*sqrt(1.0-pow((n-7.5)/8,2))
			w.block(roof,Vector3((n-7.5)*.42,2.59+h*.5,3.11),Vector3(.415,h,.11),"3c5863")
		for n in 3:
			var porthole = w.drum(roof,Vector3((n-1)*.87,3.56,3.24),.24,.12,"c3965e")
			porthole.rotation.x = PI/2
			w.drum(porthole,Vector3(0,.09,0),.19,.08,"1a3743")
	var board = w.block(roof,Vector3(0,2.73,3.63),Vector3(3.68,.62,.15),"293a38" if i!=1 else "1a625e")
	w.block(board,Vector3(0,.31,0),Vector3(3.8,.064,.21),paint)
	sign_text(w,board,SHOP[i][j],Vector3(0,-.005,.086),.0058)

func anchor(w,pt):
	var node = Node3D.new()
	w.add_child(node)
	node.position = w.pos(pt,.04)
	return node

func occupy(w,pt):
	if w.clear_at(pt) and w.room_at(pt)==null: w.grid.set_point_solid(Vector2i(pt.round()))

func pine(w,pt,h):
	var t = anchor(w,pt)
	occupy(w,pt)
	w.drum(t,Vector3(0,h*.33,0),.19,h*.66,"574332",.085)
	for i in 6:
		var y = h*(.36+i*.112)
		var r = h*(.235-.029*i)
		w.drum(t,Vector3(0,y,0),r,h*.318,"293f35" if i%2 else "355746",0)
		for j in 7:
			var a = j*TAU/7+i*.45
			var at = Vector3(cos(a)*r*.41,y-h*.062,sin(a)*r*.41)
			var branch = w.block(t,at,Vector3(r*1.38,.105,r*.4),"3b5440" if j%2 else "2a4937")
			branch.rotation = Vector3(0,-a,-.42)

func palm(w,pt,h):
	var t = anchor(w,pt)
	occupy(w,pt)
	w.drum(t,Vector3(0,h*.5,0),.185,h,"856040",.1)
	for j in 11:
		var a = j*2.4
		for m in 5:
			var r = .22+.423*m
			var y = h+.34+sin(m*.89)*.52-m*.112-j*.045
			var leaf = w.block(t,Vector3(r*cos(a),y,r*sin(a)),Vector3(.59,.081,.16+sin((m+1)*.6)*.36),"577431" if j%2 else "375f3d")
			leaf.rotation = Vector3(.16,-a,.76-.46*m)
	for j in 3: w.oval(t,Vector3(.18*j-.23,h-.13,.12),Vector3(.28,.35,.29),"89662d")

func decorate(w,i,t):
	var p = w.district_sites[i]
	match i:
		0:
			for n in 8:
				pine(w,t+Vector2(-15+2*n,-14-abs(n-4)*.54),4.8+sin(n*15)*.87)
			for offset in [Vector2(-16,-7),Vector2(-8,-9),Vector2(-8,-4),Vector2(7,8),Vector2(14,7)]:
				pine(w,t+offset,5.4)
			var yard = anchor(w,p[1]+Vector2(4.5,1.4))
			for j in 6:
				var timber = w.drum(yard,Vector3((j%3-1)*.59,.32+(j/3)*.55,0),.28,3.9,"593728")
				timber.rotation.x = PI/2
				w.drum(timber,Vector3(0,1.96,0),.226,.05,"d4a369")
			for j in 5: occupy(w,p[1]+Vector2(5,j))
		1:
			var pad = anchor(w,t+Vector2(11,-2))
			w.drum(pad,Vector3.ZERO,3.16,.019,"455859")
			for j in 32:
				var a = j*TAU/32
				w.block(pad,Vector3(cos(a)*2.72,.018,sin(a)*2.72),Vector3(.18,.015,.53),"e6d4a1").rotation.y=-a
			for x in [-.79,.79]:w.block(pad,Vector3(x,.019,0),Vector3(.36,.017,3.17),"efdfb6")
			w.block(pad,Vector3(0,.02,0),Vector3(1.59,.017,.37),"efdfb6")
			var van = anchor(w,t+Vector2(-5,-7))
			w.block(van,Vector3(0,1.27,0),Vector3(1.92,1.89,3.64),"e2dfcb")
			w.block(van,Vector3(0,.78,2.02),Vector3(1.84,.87,1.54),"dddccc")
			w.block(van,Vector3(0,1.59,1.85),Vector3(1.75,.72,.056),"173544")
			for size in [Vector3(.36,.065,1.43),Vector3(1.43,.065,.36)]:
				w.block(van,Vector3(0,2.24,-.51),size,"b72d2d")
			w.block(van,Vector3(0,2.29,1.48),Vector3(1.43,.18,.33),"3267b4")
			for x in [-1,1]:
				w.block(van,Vector3(x,.92,0),Vector3(.09,.23,3.7),"bd4433")
				for z in [-1.1,1.77]:w.drum(van,Vector3(.93*x,.42,z),.42,.25,"282727").rotation.z=PI/2
			for x in range(-1,2):
				for z in range(-1,3):occupy(w,t+Vector2(x-5,z-7))
		2:
			for n in 3:
				var pt = t+Vector2(16,-9+n*4)
				var silo = anchor(w,pt)
				w.drum(silo,Vector3(0,2.4,0),1.46,4.8,"776458")
				w.drum(silo,Vector3(0,5.23,0),1.56,.91,"784432",.31)
				for j in 4:w.drum(silo,Vector3(0,.71+j*1.28,0),1.49,.104,"393837")
				for x in range(-1,2):
					for z in range(-1,2):occupy(w,pt+Vector2(x,z))
			for n in 11:
				var pt=t+Vector2(7+cos(n*2.4)*1.76,6+sin(n*2.4)*.76)
				w.prop(w.pos(pt,.43),Vector3(1.18,.8+n*.097,1.13),"74695d",Vector3(.3,n,.64),true)
				occupy(w,pt)
		3:
			for pt in [Vector2(8,-6),Vector2(9,1),Vector2(14,5),Vector2(15,11),Vector2(6,12),Vector2(-7,13),Vector2(-11,-10)]:
				palm(w,t+pt,3.86+sin(pt.x)*.44)
			for n in 3:
				var pt=t+Vector2(6+n*3,15)
				var stall = anchor(w,pt)
				for x in [-1,1]:
					w.block(stall,Vector3(x,1,0),Vector3(.09,2,.1),"694831")
					occupy(w,pt+Vector2(x,0))
				occupy(w,pt)
				w.block(stall,Vector3(0,.71,0),Vector3(2.54,.23,.99),"966139")
				for j in 7:
					w.block(stall,Vector3(-1.11+j*.37,2,0),Vector3(.372,.12,1.66),"eed4ac" if j%2 else ["b8422b","e69a28","328573"][n]).rotation.x=.23
					w.oval(stall,Vector3(-.99+j*.33,.96,.28),Vector3(.32,.34,.31),["ac452c","7f9a36","e6ab3a"][j%3])
		4:
			var mill = anchor(w,t+Vector2(-6,11))
			w.drum(mill,Vector3(0,2.6,0),1.12,5.2,"b6a07d",.51)
			w.drum(mill,Vector3(0,5.5,0),.87,.81,"964432",.035)
			for x in [-1,0,1]:occupy(w,t+Vector2(x-6,11))
			var rotor = Node3D.new()
			mill.add_child(rotor)
			rotor.position = Vector3(0,4.38,1.15)
			w.oval(rotor,Vector3.ZERO,Vector3(.44,.44,.38),"564131")
			for n in 4:
				var arm = w.block(rotor,Vector3.ZERO,Vector3(.11,.11,.11),"4f3523")
				arm.rotation.z = n*PI/2
				w.block(arm,Vector3(0,1.35,0),Vector3(.117,2.7,.11),"684730")
				w.block(arm,Vector3(.24,1.61,0),Vector3(.44,1.83,.063),"e0c899")
			w.windmill = rotor
			for row in 8:
				for n in 30:
					var pt = t+Vector2(3.46+row*.65,9.52+n*.29)
					w.prop(w.pos(pt,.42),Vector3(.23,.79+.25*sin(n*row),.28),"b89b49" if row%2 else "c7a354",Vector3(.15,.1,.1))
		5:
			var crane = anchor(w,t+Vector2(-7,-6))
			for x in [-1,1]:
				for z in [-1,1]:
					w.block(crane,Vector3(x*.76,3,z*.76),Vector3(.22,6,.21),"ba7128")
					occupy(w,t+Vector2(x-7,z-6))
			for j in 5:
				w.block(crane,Vector3(0,1+j, .77),Vector3(1.96,.12,.11),"d09242").rotation.z = .59 if j%2 else -.59
			w.block(crane,Vector3(0,6,0),Vector3(2.19,.47,2.13),"453e37")
			w.block(crane,Vector3(1.6,6.9,0),Vector3(8.43,.43,.51),"db9839").rotation.z=.28
			w.block(crane,Vector3(5.5,6.35,0),Vector3(.05,3.37,.052),"2c3433")
			w.block(crane,Vector3(5.5,4.66,0),Vector3(.43,.5,.42),"dba63e")
			for n in 4:
				var pt = t+Vector2(-17,-9+4.85*n)
				var box = anchor(w,pt)
				w.block(box,Vector3(0,1,0),Vector3(2.15,2,4.41),["9c4a33","39616b","b8843e","486c71"][n])
				for j in 15:w.block(box,Vector3(1.09,1,-2+j*.28),Vector3(.043,1.85,.056),"3b4744")
				for a in range(-1,2):
					for b in range(-2,3):occupy(w,pt+Vector2(a,b))

func street_details(w,i,p):
	var lamp_color = Color(["ffab5d","b0ebff","ff9241","ffd873","ffe39a","88daff"][i])
	var light = OmniLight3D.new()
	w.add_child(light)
	light.position = w.pos(p+Vector2(0,4.18),2.33)
	light.light_color = lamp_color
	light.light_energy = 1.68
	light.omni_range = 5.3
	light.distance_fade_enabled = true
	light.distance_fade_begin = 33
	light.distance_fade_length = 10
	var lamp = w.block(w.roofs[p],Vector3(0,2.35,3.48),Vector3(1.12,.064,.095),"ffeabd")
	var mat = StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = lamp_color
	lamp.material_override = mat
	for j in 6:
		var curb = p+Vector2((j-2.5)*.94,3.75)
		w.prop(w.pos(curb,.029),Vector3(.926,.049,.85),["61513a","989888","73685c","c3a575","8d7556","687572"][i])
	if i==1:
		for s in [Vector3(.27,.03,1.42),Vector3(1.42,.03,.27)]:
			w.prop(w.pos(p,.118),s,"b0463b")
	elif i in [2,5]:
		for j in 9:
			w.prop(w.pos(p+Vector2(-1.72+j*.43,2.45),.086),Vector3(.21,.035,.39),"bb893e",Vector3(0,.49,0))
	elif i==3:
		for n in 8:
			var loc=Vector3(-2.51+n*.72,2.53,4.22)
			w.oval(w.roofs[p],loc,Vector3(.21,.27,.21),["c43b23","f3be5f"][n%2])
