extends RefCounted

const SITES=[Vector2(-126,-187),Vector2(190,-116),Vector2(121,176),Vector2(-171,137)]
const LINKS=[Vector2(-88,-70),Vector2(156,-30),Vector2(93,186),Vector2(-156,30)]
var connections={}
var equipment={}

func move_services(w,site):
	if w.camp in w.forts:
		connections[w.camp]=int(w.ops.plan.power)+2*int(w.ops.plan.water)
	var flags=connections.get(site,0)
	w.ops.plan.power=bool(flags&1)
	w.ops.plan.water=bool(flags&2)
	w.ops.outage=0.

func height(w):
	if w.driving or w.camp not in w.forts: return 0.
	var v=w.player-w.gate(w.camp)
	if absf(absf(v.x)-3.)>1.1 or v.y>-.65 or v.y< -2.68: return 0.
	return clampf((v.y+2.77)*.76,.0,1.36)

func build(w,i):
	var p=w.SITES[i]
	var f=w.forts[p]
	var roof=f.roof
	var tank=Node3D.new()
	var panel=Node3D.new()
	roof.add_child(tank)
	roof.add_child(panel)
	tank.position=Vector3(2,2.9,-.5)
	w.drum(tank,Vector3(0,.76,0),.73,1.55,"457b90")
	for y in [.1,.79,1.53]: w.drum(tank,Vector3(0,y,0),.76,.06,"aac9c3")
	w.block(tank,Vector3(.78,-.24,0),Vector3(.09,1.9,.09),"b79565")
	panel.position=Vector3(0,3.06,1.)
	panel.rotation.x=.29
	for j in range(-3,4):
		for k in [-1,1]:
			w.block(panel,Vector3(j*.52,0,.36*k),Vector3(.50,.07,.69),"29466a")
			w.block(panel,Vector3(j*.52,.04,.36*k),Vector3(.023,.01,.69),"b2c3d2")
	panel.visible=false
	tank.visible=false
	equipment[p]=[panel,tank]
	if i<8: return
	var n=i-8
	f.bonus=[0,3,1,4][n]
	var gate=w.gate(p)
	w.make_road([gate+Vector2(0,4),gate+Vector2(0,22),LINKS[n]],false)
	var tone=["267d76","535965","b45538","386688"][n]
	w.block(roof,Vector3(0,2.06,2.65),Vector3(6.7,.65,.2),tone)
	w.district_art.sign_text(w,roof,w.NAMES[i],Vector3(0,2.06,2.79),.006)
	match n:
		0:
			for side in [-1,1]:
				for shape in [Vector3(.22,1.,.14),Vector3(1.,.22,.14)]:
					w.block(roof,Vector3(3.86*side,2.18,2.65),shape,"d04739")
			for j in 2:
				w.prop(w.pos(gate+Vector2(0,9),.12),Vector3(4 if j else 1,.035,1 if j else 4),"f3efdc")
		1:
			for side in [-1,1]:
				for k in 10:
					w.block(roof,Vector3(side*(2.3+.38*k),1.23,2.4),Vector3(.055,1.55,.08),"333c42")
				for h in [.47,1.92]:
					w.block(roof,Vector3(side*4,h,2.4),Vector3(3.8,.085,.1),"5b6362")
		2:
			for k in 22:
				w.block(roof,Vector3(-5.25+k*.5,2.37,2.92),Vector3(.50,.09,1.48),"f2d9a4" if k%2 else tone).rotation.x=.24
			for side in [-1,1]:
				for k in 3:
					w.block(roof,Vector3(side*(2.5+k),1.18,2.2),Vector3(.94,1.43,.08),"37666d")
		3:
			var tower=p+Vector2(6,-10)
			w.drum(w,w.pos(tower,4.5),.8,9.,"a8a496")
			for y in [8.,10.]: w.drum(w,w.pos(tower,y),2.5,.3,"dedab8")
			w.drum(w,w.pos(tower,9.),2.14,1.84,"36556a")
			w.drum(w,w.pos(tower,11.),.061,2.,"b83e38")
			for j in 32:
				var q=gate+Vector2(j-16,15)
				w.prop(w.pos(q,.15),Vector3(1.,.06,6.),"454d50")
				if j%2: w.prop(w.pos(q,.191),Vector3(.96,.02,.16),"e2ddbc")
				for side in [-1,1]: w.prop(w.pos(q+Vector2(0,2.7*side),.19),Vector3(.99,.02,.11),"e3be76")

func update(w):
	for p in equipment:
		var active=p==w.camp
		equipment[p][0].visible=w.ops.plan.power if active else bool(connections.get(p,0)&1)
		equipment[p][1].visible=w.ops.plan.water if active else bool(connections.get(p,0)&2)
