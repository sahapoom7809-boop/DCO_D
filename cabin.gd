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
	var model=w.fleet.kind
	var k=w.fleet.motor.SHAPE[model]
	var shop=w.fleet.shop
	if not shop.bodies.has(model+8): shop.bodies[model+8]=shop.panels(model,w.fleet.PAINT[model],true)
	vehicle.mesh=shop.bodies[model+8]
	root=Node3D.new()
	vehicle.add_child(root)
	roster=crew.duplicate()
	var waist=[.812,.724,.883,.87][k]
	var height=[1.41,1.223,1.825,1.57][k]
	var depth=[.83,1.15,2.25,1.68][k]
	var z=[-.11,.11,.29,.25][k]
	var roof=w.block(root,Vector3(0,height,z),Vector3(1.32,.08,depth),w.fleet.PAINT[model])
	roof.material_override=StandardMaterial3D.new()
	roof.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	roof.material_override.albedo_color=Color(Color(w.fleet.PAINT[model]),.49)
	for s in [-1,1]:
		w.block(root,Vector3(s*.65,height,z),Vector3(.058,.076,depth+.04),w.fleet.PAINT[model])
		w.block(root,Vector3(0,height,z+s*depth*.5),Vector3(1.31,.079,.062),w.fleet.PAINT[model])
	w.block(root,Vector3(0,waist+.026,.21),Vector3(1.44,.055,1.86),"1a2428")
	for door_index in (2 if k==0 else 4):
		var s=1 if door_index%2 else -1
		var hinge=Node3D.new()
		root.add_child(hinge)
		hinge.position=Vector3(s*.812,waist,-.69 if door_index<2 else .09)
		w.block(hinge,Vector3(0,-.204,.377),Vector3(.053,.41,.754),w.fleet.PAINT[model])
		w.block(hinge,Vector3(0,.024,.377),Vector3(.065,.048,.754),"162327")
		w.block(hinge,Vector3(s*.038,-.092,.61),Vector3(.03,.038,.16),"e3dfbf")
		for end in [.02,.734]:
			w.block(hinge,Vector3(0,.22,end),Vector3(.034,.43,.034),"29373a")
		w.block(hinge,Vector3(0,.434,.377),Vector3(.036,.035,.754),w.fleet.PAINT[model])
		doors.append(hinge)
	for i in 4:
		var seat=Vector3(.34 if i%2==0 else -.34,waist+.06,-.22 if i<2 else .57)
		var bed=k==0 and i>=2
		if bed: seat=Vector3(.51 if i==2 else -.51,1.06,1.02)
		seats.append(seat)
		if bed: w.block(root,seat-Vector3(0,.068,0),Vector3(.32,.106,.72),"554838")
		else: w.block(root,seat+Vector3(0,.14,.157),Vector3(.49,.32,.103),"364045")
		if i>=crew.size(): continue
		var body=crew[i]
		var rider=Node3D.new()
		root.add_child(rider)
		riders.append(rider)
		rider.position=seat
		if bed: rider.rotation.y=PI*.5 if i==2 else -PI*.5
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
	var passengers=w.guards.filter(func(g):return g.in_car and not g.life.has("trip") and g.hp>0)
	passengers.sort_custom(func(a,b):return a.get("seat75",a.id+5)<b.get("seat75",b.id+5))
	for g in passengers:
		if crew.size()>=4: break
		g["seat75"]=crew.size()
		crew.append(g.body)
	if vehicle!=w.truck or crew!=roster:
		var boarding=vehicle==w.truck and crew.size()>roster.size()
		build(w,crew)
		if boarding:
			var seat=crew.size()-1
			var rider=riders[seat]
			var sign_x=1 if seat%2==0 else -1
			rider.position=seats[seat]+Vector3(sign_x*.94,.12,0)
			var tween=rider.create_tween()
			if seat>=2 and doors.size()==2:
				rider.position=Vector3(sign_x*1.43,.89,1.34)
				tween.tween_property(rider,"position",Vector3(sign_x*.86,1.33,1.2),.3)
				tween.tween_property(rider,"position",seats[seat],.28)
				return
			tween.tween_property(rider,"position",seats[seat],.32)
			var door=doors[[1,0,3,2][seat]]
			door.rotation.y=sign_x*.98
			door.create_tween().tween_property(door,"rotation:y",0.,.28).set_delay(.16)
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
	rider.position=at.lerp(seats[0],t)+Vector3(0,(.19 if doors.size()==2 else -.115)*sin(PI*t),0)
	rider.rotation.y=side*(1.-t)*PI*.5
	rider.rotation.x=-.32*sin(PI*t)
	w.hero.visible=t<.36
	rider.visible=not w.hero.visible
	if w.hero.visible:
		w.hero.position=w.pos(outside).lerp(w.pos(w.car_pos),t*.67)
		w.hero.position.y=.24*sin(PI*t) if doors.size()==2 else -.27*t
		w.hero.get_node("Coat").rotation.x=-.41*t
		w.motion.stance(w.hero,0,Vector3(-.12,.13+.4*t,-.55*t),-.28*t,0.,-.12)
		w.motion.stance(w.hero,1,Vector3(.12,.13+.22*t,.18*t),0.,0.,.12)
		w.hero.rotation.y=side*PI*.5
		w.bend_arm(w.hero,0,Vector3(-.26,1.16,-.19),Vector3(-.14,1.04,-.47))
	if remaining==0:
		w.hero.visible=not w.driving
		w.hero.position=w.pos(w.player)
		w.stride(w.hero,0.,0.)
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
	for body in roster.slice(1):
		for g in w.guards:
			if g.body==body: labels.append(g.bio.name)
	var base=w.hud.size*.5+Vector2(-132,103)
	for i in 4:
		var point=base+Vector2(134 if i%2==0 else 0,33 if i>=2 else 0)
		w.hud.draw_rect(Rect2(point,Vector2(132,31)),Color("0c1b23ed"))
		var title=(("กระบะ" if doors.size()==2 and i>=2 else ["ขับ","หน้า","หลัง","หลัง"][i])+" • "+labels[i]) if i<labels.size() else "ว่าง"
		w.journey.chat.fit(w,point+Vector2(7,22),title,118,16,Color("ffd189") if i==0 else Color("bde5de"))

var approach=[]
func driver_point(w):
	return w.car_pos+Vector2(1.38,-.09).rotated(-w.truck.rotation.y)

func approach_car(w):
	var end=driver_point(w)
	if w.player.distance_to(end)<.23: return true
	var local=(w.player-w.car_pos).rotated(w.truck.rotation.y)
	for sign_z in ([1.,-1.] if local.y>0 else [-1.,1.]):
		var candidates=[]
		if local.x<1.25:
			if local.x<0 and absf(local.y)<1.96: candidates.append(Vector2(-1.42,sign_z*2.08))
			candidates.append(Vector2(1.42,sign_z*2.08))
		candidates.append(Vector2(1.38,-.09))
		var start=w.player
		var okay=true
		var trail=[]
		for point in candidates:
			var goal=w.car_pos+point.rotated(-w.truck.rotation.y)
			var steps=maxi(1,ceili(start.distance_to(goal)*15.))
			for j in steps:
				var test=start.lerp(goal,float(j+1)/steps)
				if not w.floor_clear(test) or w.occupied_by_actor(test,w.hero):
					okay=false
					break
			if not okay: break
			start=goal
			trail.append(goal)
		if okay:
			approach=trail
			w.fingers.clear()
			w.shooting=false
			return false
	w.notice="ทางไปประตูคนขับถูกขวาง"
	w.notice_time=2.
	return false

func walk_in(w,dt):
	var before=w.player
	var goal=approach.front()
	w.player=w.move_actor(before,before.move_toward(goal,2.55*dt)-before)
	var delta=w.player-before
	if delta.length()<.0001 and goal.distance_to(before)>.04:
		approach.clear()
		return
	w.hero.position=w.pos(w.player)
	if delta.length()>.001: w.hero.rotation.y=atan2(-delta.x,-delta.y)
	w.hero.set_meta("travel_delta",delta)
	w.stride(w.hero,dt,.75)
	w.combat_pose(w.hero,false,dt)
	if w.player.distance_to(goal)<.04:
		approach.pop_front()
		if approach.is_empty() and w.player.distance_to(driver_point(w))<.22: w.interact()
