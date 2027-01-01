extends RefCounted

const DURATION=.86
var remaining=0.
var outside=Vector2.ZERO
var root
var doors=[]
var seats=[]
var riders=[]
var steering=0.
var side=1
var vehicle
var roster=[]

func free_seat(w):
	return w.guards.filter(func(g):return g.in_car and not g.life.has("trip") and g.hp>0).size()<3

func start(w,point):
	outside=point
	side=1 if (point-w.car_pos).rotated(w.truck.rotation.y).x>=0 else -1
	remaining=DURATION
	w.frontier.release()
	w.fingers.clear()
	w.shooting=false
	tick(w,0.)

func clear_all(w):
	if is_instance_valid(root): root.queue_free()
	if is_instance_valid(vehicle): vehicle.mesh=w.fleet.shop.bodies[w.fleet.kind]
	root=null
	vehicle=null
	doors.clear()
	seats.clear()
	riders.clear()
	roster.clear()

func build(w,crew):
	clear_all(w)
	vehicle=w.truck
	var k=w.fleet.kind
	var shop=w.fleet.shop
	if not shop.bodies.has(k+4): shop.bodies[k+4]=shop.panels(k,w.fleet.PAINT[k],true)
	vehicle.mesh=shop.bodies[k+4]
	root=Node3D.new()
	vehicle.add_child(root)
	roster=crew.duplicate()
	var waist=[.812,.724,.883,.87][k]
	w.block(root,Vector3(0,waist+.026,.21),Vector3(1.44,.055,1.86),"1a2428")
	for s in [-1,1]:
		var hinge=Node3D.new()
		root.add_child(hinge)
		hinge.position=Vector3(s*.812,waist,-.69)
		w.block(hinge,Vector3(0,-.204,.377),Vector3(.053,.41,.754),w.fleet.PAINT[k])
		w.block(hinge,Vector3(0,.024,.377),Vector3(.065,.048,.754),"162327")
		w.block(hinge,Vector3(s*.038,-.092,.61),Vector3(.03,.038,.16),"e3dfbf")
		for end in [.02,.734]:
			w.block(hinge,Vector3(0,.22,end),Vector3(.034,.43,.034),"29373a")
		w.block(hinge,Vector3(0,.434,.377),Vector3(.036,.035,.754),w.fleet.PAINT[k])
		doors.append(hinge)
	for i in 4:
		var seat=Vector3(.34 if i%2==0 else -.34,waist+.06,-.22 if i<2 else .57)
		seats.append(seat)
		w.block(root,seat+Vector3(0,.14,.157),Vector3(.49,.32,.103),"364045")
		if i>=crew.size(): continue
		var body=crew[i]
		var rider=Node3D.new()
		root.add_child(rider)
		riders.append(rider)
		rider.position=seat
		rider.scale=Vector3.ONE*.74
		for part in ["Coat","Head"]:
			var src=body.get_node(part)
			var copy=MeshInstance3D.new()
			copy.mesh=src.mesh
			copy.material_override=src.material_override
			copy.scale=src.scale
			copy.position=Vector3(0,-.96,0) if part=="Coat" else Vector3(0,.66,-.055)
			rider.add_child(copy)
		for s in [-1,1]:
			var arm=w.block(rider,Vector3(s*.227,.29,-.15),Vector3(.102,.106,.42),"363f43")
			arm.rotation.x=-.34 if i==0 else -.88
			w.block(rider,Vector3(s*.21,.23 if i==0 else .13,-.37 if i==0 else -.29),Vector3(.093,.094,.112),"c49571")

func tick(w,dt):
	if remaining<=0 and not w.driving:
		if is_instance_valid(root): clear_all(w)
		return
	var crew=[w.hero]
	for g in w.guards:
		if g.in_car and not g.life.has("trip") and g.hp>0 and crew.size()<4: crew.append(g.body)
	if vehicle!=w.truck or crew!=roster: build(w,crew)
	if remaining<=0: return
	remaining=maxf(0.,remaining-dt)
	var phase=1.-remaining/DURATION
	var opening=smoothstep(0.,.28,phase)*(1.-smoothstep(.67,1.,phase))
	var t=smoothstep(.23,.75,phase)
	if not w.driving: t=1.-t
	var local=(outside-w.car_pos).rotated(w.truck.rotation.y)
	var at=Vector3(local.x,1.,local.y)
	var door=doors[1 if side>0 else 0]
	door.rotation.y=side*opening*1.12
	var rider=riders[0]
	rider.position=at.lerp(seats[0],t)+Vector3(0,-.115*sin(PI*t),0)
	rider.rotation.y=side*(1.-t)*PI*.5
	rider.rotation.x=-.32*sin(PI*t)
	w.hero.visible=t<.36
	rider.visible=not w.hero.visible
	if w.hero.visible:
		w.hero.position=w.pos(outside).lerp(w.pos(w.car_pos),t*.67)
		w.hero.rotation.y=side*PI*.5
		w.bend_arm(w.hero,0,Vector3(-.26,1.16,-.19),Vector3(-.14,1.04,-.47))
	if remaining==0:
		w.hero.visible=not w.driving
		w.hero.position=w.pos(w.player)
		w.mixer.play(w,"slam",w.player,-7.,6.,.78)
		if not w.driving: clear_all(w)

func wheel(w,anchor):
	var hud=w.hud
	hud.draw_circle(anchor,82,Color("09171ec5"))
	hud.draw_arc(anchor,73,0,TAU,72,Color("b7c7c9"),14,true)
	hud.draw_arc(anchor,73,0,TAU,72,Color("283f49"),9,true)
	var angle=steering*1.45
	for a in [0.,PI,PI*.5]:
		var v=Vector2.RIGHT.rotated(angle+a)
		hud.draw_line(anchor,anchor+v*69,Color("9bafb4"),12,true)
	hud.draw_circle(anchor,27,Color("a8b9bc"))
	hud.draw_circle(anchor,23,Color("23363f"))
	hud.draw_circle(anchor,8,Color("ffbd62"))
	hud.draw_arc(anchor,73,angle-1.66,angle-1.48,8,Color("ffbd62"),13,true)

# Show positions while stopped, leaving the road unobstructed at speed.
func seating(w):
	if remaining>0 or w.velocity.length()>1. or roster.is_empty(): return
	var labels=[w.people[0].name]
	for g in w.guards:
		if g.body in roster: labels.append(g.bio.name)
	var base=w.hud.size*.5+Vector2(-132,103)
	for i in 4:
		var point=base+Vector2(134 if i%2==0 else 0,33 if i>=2 else 0)
		w.hud.draw_rect(Rect2(point,Vector2(132,31)),Color("0c1b23ed"))
		var title=(["ขับ","หน้า","หลัง","หลัง"][i]+" • "+labels[i]) if i<labels.size() else "ว่าง"
		w.journey.chat.fit(w,point+Vector2(7,22),title,118,16,Color("ffd189") if i==0 else Color("bde5de"))
