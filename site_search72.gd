extends RefCounted

# Weights include containers. Ammo is counted per round, including loaded weapons.
const KG={"Food":.56,"Parts":.85,"Medkit":.42,"Cure":.18,"Water":.7,"Coffee":.28,"Snack":.16,"Vest":3.6,"Helmet":1.3,"Bandage":.08,"Pistol rounds":.012,"Rifle rounds":.023,"Shells":.04,"Axe":1.8,"Rifle":3.4,"Pistol":.9,"DMR":4.1,"SMG":2.6,"Shotgun":3.5,"Revolver":1.1,"Knife":.28,"Bat":.95,"Crowbar":1.7,"Spade":1.6,"Hammer":.78}
const GOODS=[["Pistol rounds","Rifle rounds","Shells"],["Cure","Medkit","Bandage"],["Food","Water","Coffee","Snack"]]
var list=[]
var page=0
var picking=false
var selected=null
var hatch
var hatch_time=0.

func mass(w):
	var result=0.
	var bag=w.carried()
	for item in bag: result+=maxi(0,int(bag[item]))*w.outfit.kg(w,item)
	for i in w.rounds.size(): result+=w.rounds[i]*(.012 if i==0 else .023)
	for i in w.stock.cylinders.size(): result+=w.stock.cylinders[i]*[.012,.04,.012,.023][i]
	return result

func strain(w):
	var allowance=16. if w.skills.unlocked(w,1) else 12.
	return clampf((mass(w)-allowance)/18.,0.,1.)*(.7 if "Hikers" in w.worn else 1.)

func trunk(w):
	if w.driving: return -2
	var i=w.fleet.nearest(w)
	if i==-2: return i
	var node=w.truck if i<0 else w.fleet.parked[i].node
	var offset=node.to_local(w.pos(w.player))
	return i if offset.z>1.54 and absf(offset.x)<1.04 else -2

func open_trunk(w):
	var i=trunk(w)
	if i==-2: return
	var node=w.truck if i<0 else w.fleet.parked[i].node
	if is_instance_valid(hatch): hatch.queue_free()
	hatch=Node3D.new()
	node.add_child(hatch)
	hatch.position=Vector3(0,1.05,1.38)
	var kind=w.fleet.kind if i<0 else w.fleet.parked[i].kind
	w.block(hatch,Vector3(0,0,.39),Vector3(1.42,.072,.81),w.fleet.PAINT[kind])
	w.block(hatch,Vector3(0,-.044,.39),Vector3(1.12,.04,.52),"27353b")
	hatch_time=1.
	hatch.rotation.x=-.48
	w.patrol.panel=false
	w.team_open=true
	w.ops.shown=true
	w.ops.section=1
	w.ops.reply="เปิดท้ายรถแล้ว • เลือกหยิบหรือเก็บของ"
	w.ops.yard=false
	w.ops.choosing=false
	w.shooting=false
	w.fingers.clear()
	w.hud.queue_redraw()

func close_trunk(w,dt):
	if not is_instance_valid(hatch): return
	if not w.team_open or not w.ops.shown: hatch_time=move_toward(hatch_time,0.,dt*3.)
	hatch.rotation.x=-.48*hatch_time
	if hatch_time<=0.:
		hatch.queue_free()
		hatch=null

func name_of(w,p):
	if p in w.city.levels: return w.city.title(p)
	return "บ้านพัก" if w.residential(p) else "อาคารพาณิชย์"

func entrance(w,p):
	return p+Vector2(0,w.city.buildings[p].z+2 if p in w.city.buildings else 5)

func reset():
	selected=null
	picking=false
	page=0

func options(w):
	list.clear()
	for p in w.cache_rooms:
		if p not in w.city.buildings and p not in w.roofs: continue
		if p in w.forts or p in w.city.avenues.camps: continue
		if p in w.city.landmarks:
			if p not in w.coastlands.found: continue
		elif not w.frontier.known(w,p): continue
		if w.cache_rooms[p].any(func(pt):return pt in w.caches and not w.caches[pt].get("loose",false)):
			list.append(p)
	list.sort_custom(func(a,b):return w.camp.distance_squared_to(a)<w.camp.distance_squared_to(b))
	page=0
	if w.city.target in list: page=int(list.find(w.city.target)/4)

func button(w,i):
	var center=w.hud.size*.5
	if i==-1: return Rect2(center+Vector2(45,-190),Vector2(498,46))
	if i>=4: return Rect2(center+Vector2(45+(i-4)*254,45),Vector2(244,45))
	return Rect2(center+Vector2(45,-140+i*46),Vector2(498,43))

func click(w,pt):
	if button(w,-1).has_point(pt):
		if picking or selected!=null: reset()
		else:
			options(w)
			picking=true
		return true
	if not picking: return false
	for i in 4:
		var n=page*4+i
		if button(w,i).has_point(pt) and n<list.size():
			selected=list[n]
			picking=false
			return true
	if button(w,4).has_point(pt): page=maxi(0,page-1)
	if button(w,5).has_point(pt): page=mini(maxi(0,int((list.size()-1)/4)),page+1)
	return true

func choose_ui(w):
	var p=w.patrol
	w.chip(button(w,-1),"กลับไปเลือกเขต" if picking or selected!=null else "เลือกค้นเป็นรายอาคาร")
	if picking:
		for i in 4:
			var j=page*4+i
			if j>=list.size(): break
			var site=list[j]
			var dir=["ตะวันออก","อีสาน","เหนือ","พายัพ","ตะวันตก","ตะวันตกเฉียงใต้","ใต้","ตะวันออกเฉียงใต้"][posmod(roundi(-(site-w.camp).angle()*4./PI),8)]
			w.chip(button(w,i),("%s • %s %d ม."%[name_of(w,site),dir,roundi(w.camp.distance_to(site))])+(" ★" if site==w.city.target else ""))
		if list.is_empty(): p.line(w,60,-55,"สำรวจพื้นที่หรือปีนเสาสัญญาณก่อน")
		w.chip(button(w,4),"ก่อนหน้า")
		w.chip(button(w,5),"ถัดไป  %d/%d"%[page+1,maxi(1,ceili(list.size()/4.))])
		return
	if selected==null: return
	p.line(w,49,-103,name_of(w,selected)+" • ชั้นล่าง",485,23,"ffce8f")
	p.line(w,49,-65,"ระยะตรงจากฐาน %d ม. • เดินเข้าค้นตู้จริง"%roundi(selected.distance_to(w.camp)))
	p.line(w,49,-26,"ของในตู้ใช้ร่วมกับผู้เล่น • กลับเมื่อค้นครบ",485,19)
	p.line(w,49,13,"ถ้าเจอซอมบี้และสู้ไม่ได้ ทีมจะส่ง SOS",485,19)
	w.chip(button(w,4),"เปลี่ยนอาคาร")
	w.chip(button(w,5),"ดูบนแผนที่")

# Use existing navigation obstacles. Bias only this query toward the painted roads.
func road(w,a,b,drive=false):
	var grid=w.nav
	var bounds=Rect2i(Vector2i(a),Vector2i.ONE).expand(Vector2i(b)).grow(64).intersection(grid.region)
	grid.fill_weight_scale_region(grid.region if drive else bounds,12. if drive else 3.4)
	for line in w.routes:
		for i in range(1,line.size()):
			var start=line[i-1]
			var end=line[i]
			var steps=maxi(1,ceili(start.distance_to(end)))
			for j in steps:
				var cell=Vector2i(start.lerp(end,float(j)/steps).round())
				if bounds.has_point(cell):
					grid.fill_weight_scale_region(Rect2i(cell-Vector2i.ONE,Vector2i(3,3)).intersection(bounds),1.)
	if drive:
		for at in w.openings.entries:
			if bounds.has_point(Vector2i(at)): grid.set_point_weight_scale(Vector2i(at),300.)
		for cell in [Vector2i(a),Vector2i(b)]:
			if bounds.has_point(cell):
				grid.fill_weight_scale_region(Rect2i(cell-Vector2i.ONE,Vector2i(3,3)).intersection(bounds),1.)
	var curve=w.patrol.make_path(w,a,b)
	grid.fill_weight_scale_region(grid.region if drive else bounds,1.)
	return curve

func access(w,site,pt,entry):
	var best=null
	for side in [Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]:
		var at=pt+side
		if w.room_at(at)!=site or not w.clear_at(at) or w.nav.is_point_solid(Vector2i(at)): continue
		if not w.homes.unobstructed(site,at,pt): continue
		var path=w.patrol.make_path(w,entry,at)
		if path.point_count<2: continue
		if best==null or path.get_baked_length()<best.get_baked_length(): best=path
	return best

func next_stop(w,t,r):
	var entry=r.route.get_point_position(r.route.point_count-1)
	for pt in w.cache_rooms.get(t.site,[]):
		if pt not in w.caches or pt in t.checked or pt in [w.searching,w.opened]: continue
		var c=w.caches[pt]
		if c.get("loose",false) or not GOODS[t.kind].any(func(key):return c.items.get(key,0)>0): continue
		var path=access(w,t.site,pt,entry)
		if path==null: continue
		r.search=path
		r.stash=pt
		t.stop=pt
		t.walk=0.
		t.waiting=0.
		t.leaving=false
		return true
	return false

func take(w,t,team):
	var pt=t.stop
	if pt in [w.opened,w.searching] or pt not in w.caches: return
	var c=w.caches[pt]
	if c.room!=t.site: return
	var keeper=w.guards[t.lead]
	if keeper.p.distance_to(pt)>1.6 or w.room_at(keeper.p)!=t.site: return
	w.open_drawer(pt)
	c.seen=true
	for key in GOODS[t.kind]:
		while c.items.get(key,0)>0 and w.patrol.load_total(team)<w.patrol.return_goal(team,t):
			var carrier=null
			for g in team:
				if carrier==null or g.life.trip.load<carrier.life.trip.load: carrier=g
			var bag=carrier.life.trip
			if bag.load>=w.patrol.bag_limit(t.car): return
			var qty=mini(6 if t.kind==0 else 1,c.items[key])
			c.items[key]-=qty
			if c.items[key]==0: c.items.erase(key)
			bag.haul[key]=bag.haul.get(key,0)+qty
			bag.pickups.append(t.kind)
			bag.load+=1

func encounter(w,t,team):
	var near=null
	var victim=null
	var distance=3.6
	for g in team:
		if not g.body.visible: continue
		for e in w.enemies:
			var d=g.p.distance_to(e.p)
			if d<distance and e.hp>0 and w.clear_line(g.p,e.p):
				distance=d
				near=e
				victim=g
	if near==null: return
	var shooter=null
	var chance=0.
	var aid=0.
	for g in team:
		if g.hp<=0 or not g.body.visible: continue
		if g.bio.job==2 and g.p.distance_to(victim.p)<4.: aid=maxf(aid,w.skills.expertise(w,0,g))
		if g.ammo<=0 or not w.clear_line(g.p,near.p): continue
		var accuracy=w.skills.accuracy(w,g,g.p.distance_to(near.p))
		if accuracy>chance:
			chance=accuracy
			shooter=g
	if shooter!=null:
		shooter.ammo-=1
		var d=shooter.p.distance_to(near.p)
		if randf()<chance:
			w.blast(shooter.body,near.p,true,true)
			w.distress.hit(near)
			w.skills.shot(w,d,"Rifle",shooter)
			near.hp-=w.instincts.shot(w,1,d,shooter)
			if near.hp<=0:
				w.collapse(near.body,shooter.p.direction_to(near.p))
				w.enemies.erase(near)
			return
		w.blast(shooter.body,near.p+Vector2.from_angle(randf()*TAU),false,true)
		if distance>=2.1: return
	if distance<2.1:
		victim.hit=0.
		w.harm_survivor(victim,maxi(0,mini(roundi(12.*(1.-aid)),victim.hp-1)))
	t.sos=45.
	t.risk=false
	w.notice="SOS • "+victim.title+" พบซอมบี้ • HP %d • ดูจุดสีส้มบนแผนที่"%victim.hp
	w.notice_time=7.
	w.bonds.news(w,w.notice)

var preview={}
func plan(w,site,car,slot,cache=false):
	var home=w.camp if not car else w.car_pos if slot<0 else w.fleet.parked[slot].p
	var kind=w.fleet.kind if slot<0 or not car else w.fleet.parked[slot].kind
	var key=[home,site,car,kind]
	if cache and preview.get("key")==key: return preview
	var route=road(w,home,entrance(w,site),car)
	var length=route.get_baked_length()
	var cost=ceili(length*2.*w.fleet.FUEL[kind]) if car else 0
	var leg=maxf(1.,ceilf(length/(10.5 if car else 4.7)))
	preview={"key":key,"route":route,"leg":leg,"cost":cost if route.point_count>1 else -1}
	return preview

func prepare(w,site,car,slot,k):
	if site not in w.cache_rooms or site in w.city.avenues.camps or site in w.forts: return {}
	if site not in w.city.buildings and site not in w.roofs: return {}
	if site in w.city.landmarks and site not in w.coastlands.found: return {}
	var info=plan(w,site,car,slot)
	if info.cost<0 or info.leg*2.+30.>w.patrol.time_limit(car): return {}
	var r={"route":info.route,"cost":info.cost,"leg":info.leg}
	var t={"site":site,"kind":k,"checked":[]}
	if not next_stop(w,t,r): return {}
	return r

func attach(w,t,r):
	r.at=t.start
	r.timer=.5
	r.at_truck=t.start
	if t.car: r.truck=w.fleet.body(w,w.patrol.mission(w).kind,w.patrol.mission(w).p,w.patrol.mission(w).yaw)
	w.patrol.travel_paths[t.lead]=r

func rebuild(w,t):
	if t.site not in w.cache_rooms or t.stop not in w.cache_rooms[t.site]: return null
	var r=plan(w,t.site,t.car,w.patrol.reserved).duplicate()
	if r.cost<0: return null
	r.search=access(w,t.site,t.stop,r.route.get_point_position(r.route.point_count-1))
	if r.search==null: return null
	r.stash=t.stop
	attach(w,t,r)
	return r

func place(w,t,r,team,dt):
	var p=w.patrol
	var fraction=clampf((t.back if t.back>=0. else t.leg-t.out)/t.leg,0.,1.)
	var entry=p.point_on(r.route,fraction)
	var inside=t.walk>0. or (t.out<=0. and t.back<0.)
	if t.car:
		var delta=entry-r.at_truck
		if delta.length_squared()>.00001: r.truck.rotation.y=atan2(-delta.x,-delta.y)
		r.at_truck=entry
		r.truck.position=w.pos(entry)
	var curve=r.search if inside else r.route
	var distance=t.walk if inside else fraction*r.route.get_baked_length()
	var idx=0
	for member in team:
		var i=0
		if member.id!=t.lead:
			idx+=1
			i=idx
		var pt=curve.sample_baked(maxf(0.,minf(curve.get_baked_length(),distance-i*.84)))
		if inside and t.car: pt=p.disembark(w,r.truck,pt,i)
		if inside: w.openings.passage(w,member.p,pt)
		var motion=pt-member.p
		member.p=pt
		member.body.position=w.pos(pt)
		member.in_car=t.car and not inside
		member.body.visible=inside or not t.car
		if inside and t.car: member.task="เดินกลับรถ" if t.leaving or t.back>=0. else "ลงรถค้นหา • "+p.GOODS[t.kind]
		if i==0: r.at=pt
		if not member.body.visible: continue
		if motion.length()>.001: member.body.rotation.y=atan2(-motion.x,-motion.y)
		w.stride(member.body,dt,1. if motion.length()>.001 else 0.)
		w.combat_pose(member.body,false,dt)
		if t.waiting>0. and not t.leaving and i==0:
			var face=pt.direction_to(t.stop)
			member.body.rotation.y=atan2(-face.x,-face.y)
			member.body.get_node("Coat").rotation.x=-.23
			w.bend_arm(member.body,1,Vector3(.26,1.12,-.22),Vector3(.1,.93+.08*sin(t.waiting*5.),-.46))

func tick(w,t,team,dt):
	var p=w.patrol
	var r=p.travel_paths.get(t.lead)
	if r==null:
		r=rebuild(w,t)
		if r==null:
			p.deliver(w,team)
			return
	var minutes=dt*w.GAME_MINUTES_PER_SECOND
	var used=0.
	while minutes>.00001 and t.time>0.:
		var step=minf(t.time,minf(.5,minutes))
		place(w,t,r,team,step)
		r.timer-=step
		if t.sos<=0. and t.back<0. and r.timer<=0.:
			r.timer=1.2
			encounter(w,t,team)
		if t.time<=t.leg+t.walk/3.+2. and t.back<0.: p.recall(w,t)
		if t.sos>0.:
			if w.city.surface(w.player).distance_to(r.at)<5.:
				t.sos=0.
				r.timer=12.
			else:
				t.sos=maxf(0.,t.sos-step)
				if t.sos<=0.: p.recall(w,t)
		elif t.walk>0. and (t.back>=0. or t.leaving):
			t.walk=maxf(0.,t.walk-step*3.)
			if t.walk==0. and t.back<0. and not next_stop(w,t,r): p.recall(w,t)
		elif t.back>=0.:
			step=minf(step,t.back)
			p.expedition_move(w,team,t,step)
			t.back=maxf(0.,t.back-step)
		elif t.out>0.:
			step=minf(step,t.out)
			p.expedition_move(w,team,t,step)
			t.out=maxf(0.,t.out-step)
		elif t.walk<r.search.get_baked_length():
			t.walk=minf(r.search.get_baked_length(),t.walk+step*3.)
		else:
			t.waiting+=step*p.team_rate(w,team,t.kind)
			if t.waiting>=12.:
				take(w,t,team)
				t.checked.append(t.stop)
				t.leaving=true
				if p.load_total(team)>=p.return_goal(team,t): p.recall(w,t)
		t.time=maxf(0.,t.time-step)
		minutes-=step
		used+=step
		if t.back==0. and t.walk==0.: break
	for g in team:
		g.life.trip.time=t.time
		g.life.energy=maxf(0.,g.life.energy-used*.08)
		g.life.food=maxf(0.,g.life.food-used*.055)
		g.task=p.status(t)
	if (t.back==0. and t.walk==0.) or t.time<=0.: p.deliver(w,team)
	else: place(w,t,r,team,dt)

func draw_path(w,r,origin,scale_px,col):
	for curve in [r.route,r.search]:
		if curve.point_count<2: continue
		var poly=PackedVector2Array()
		for j in curve.point_count: poly.append(origin+curve.get_point_position(j)*scale_px)
		w.hud.draw_polyline(poly,Color(col,.76),2.,true)

func valid(t):
	if not t.has("site"): return not t.has("haul")
	if not t.has("lead") or not t.has("pickups") or not t.get("haul") is Dictionary: return false
	for pt in [t.site,t.get("stop")]:
		if not pt is Vector2 or not pt.is_finite() or pt.abs().x>=370 or pt.abs().y>=370: return false
	if t.leg<=0. or t.stop.distance_to(t.site)>14.: return false
	if not t.get("leaving") is bool or not t.get("checked") is Array or t.checked.size()>64: return false
	for pt in t.checked:
		if not pt is Vector2 or not pt.is_finite() or pt.distance_to(t.site)>14.: return false
	for key in ["walk","waiting"]:
		if not t.get(key) is float or not (0.<=t[key] and t[key]<=360.): return false
	var slots=0
	for key in t.haul:
		if key not in GOODS[0]+GOODS[1]+GOODS[2] or not t.haul[key] is int or t.haul[key] not in range(1,61): return false
		slots+=ceili(t.haul[key]/6.) if key in GOODS[0] else t.haul[key]
	for k in 3:
		var units=0
		for key in GOODS[k]: units+=t.haul.get(key,0)
		var count=t.pickups.count(k)
		if units<count or units>count*(6 if k==0 else 1): return false
	return slots<=t.load and (t.load==0)==t.haul.is_empty()
