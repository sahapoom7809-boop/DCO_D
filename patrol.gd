extends RefCounted

const STANCE=["โจมตี","ตั้งรับ","หลบหนี"]
const GOODS=["กระสุน","ยา","อาหาร"]
var stance=1
var panel=false

var vehicle=false
var note=""
var car_away=false
# The mission initially takes the current car. On a swap its identity follows
# the parked slot, not the player's new vehicle.
var reserved=-1

func away(i=-1):
	return car_away and i==reserved

func mission(w):
	if reserved>=0: return w.fleet.parked[reserved]
	return {"p":w.car_pos,"yaw":w.truck.rotation.y,"node":w.truck,"cargo":w.ops.car,"kind":w.fleet.kind}

func restore_vehicle(w):
	reserved=w.ops.plan.get("reserved77",-1) if car_away else -1
	if reserved>=w.fleet.parked.size() or (reserved>=0 and w.fleet.parked[reserved].has("owner")): reserved=-1
	w.truck.visible=not away()
	if reserved>=0: w.fleet.parked[reserved].node.hide()

func unload(w):
	var v=mission(w)
	var slot=reserved
	car_away=false
	reserved=-1
	var dest=v.p
	if not w.truck_clear(dest,v.yaw,true,true,slot) or w.vehicle_gap(w.player,dest,v.yaw)<w.RADIUS:
		for j in range(1,801):
			var q=v.p+Vector2.from_angle(j*2.4)*sqrt(j)*.55
			if w.vehicle_gap(w.player,q,v.yaw)<w.RADIUS or not w.truck_clear(q,v.yaw,true,true,slot): continue
			dest=q
			break
	if slot<0: w.car_pos=dest
	else: v.p=dest
	v.node.position=w.pos(dest)
	v.node.show()
	w.parked_stamp=-1
	w.refresh_vehicle()
	return dest


func melee(g):
	return g.joined and g.order in ["follow","base"] and g.bio.get("weapon80",0)==2

func can_shoot(g):
	return g.ammo>0 and not melee(g)

func following(g):
	return g.joined and g.hp>0 and g.order=="follow" and not g.in_car

func button(w,i):
	return Rect2(w.hud.size.x*.5-202+i*136,w.hud.size.y-176,132,53)

func controls(w,e=null):
	if w.driving or w.map_open or w.managing or w.team_open or w.pack or w.opened!=null or w.waiting or w.journey.choosing or not w.guards.any(following): return false
	for i in 3:
		var r=button(w,i)
		if e==null:
			var active=stance==i
			w.hud.draw_rect(r,Color(["98432b","236953","365681"][i] if active else "0a1d23ed"))
			w.hud.draw_rect(r,Color("ffce80" if active else "577678"),false,2.)
			w.hud.draw_string(w.ui_font,r.position+Vector2(0,34),STANCE[i],HORIZONTAL_ALIGNMENT_CENTER,r.size.x,21,Color.WHITE)
		elif (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F1+i) or ((e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed and r.has_point(e.position)):
			stance=i
			for g in w.guards:
				if following(g):
					g.repath=0.
					if i==2:
						g.beam=0.
						g.punch=0.
			w.notice="ทีมติดตาม • "+STANCE[i]
			w.notice_time=1.6
			if w.auto_save: w.checkpoint()
			w.hud.queue_redraw()
			return true
	return false

func move_first(w,g,dt,foe):
	if not following(g): return false
	if w.driving or stance==2 or (stance==1 and g.p.distance_to(w.player)>4.5):
		w.combat_pose(g.body,false,dt)
		if stance==2 and not w.driving and foe!=null and g.p.distance_to(foe.p)<3.5 and g.p.distance_to(w.player)<6.:
			g.task="หลบหนี"
			if w.instincts.retreat(w,g,foe.p,dt): return true
		w.orders(g,dt)
		return true
	if foe==null: return false
	if stance==0 and g.p.distance_to(foe.p)>(5.8 if can_shoot(g) else 1.1):
		g.task="เข้าจู่โจม"
		w.go_to(g,foe.p,dt,4.8,4.9 if can_shoot(g) else .9)
		return true
	if stance==1 and not can_shoot(g) and foe.p.distance_to(w.player)>2.4 and g.p.distance_to(foe.p)>1.1:
		w.orders(g,dt)
		return true
	return false

const WATCH=["อัตโนมัติ","งานกลางวัน","งานกลางคืน","ยามกลางวัน","ยามกลางคืน"]
var chosen=[]
var zone=-1
var armed=false
var planning=false
var overview=false
var from_list=false
var viewing=-1
var vehicle_slot=-1

func at_parking(w,p):
	return w.camp!=w.HOME and w.tenure.parking(w,w.camp).any(func(at):
		var d=(p-at).abs()
		return d.x<=1.36 and d.y<=2.38)

func choices(w):
	var options=[-2]
	if w.driving or car_away: return options
	if at_parking(w,w.car_pos) and w.fleet.hp>0 and not w.ops.car[1]: options.append(-1)
	for i in w.fleet.parked.size():
		var c=w.fleet.parked[i]
		if not c.has("owner") and at_parking(w,c.p) and c.hp>0 and not c.get("cargo",[70.,false])[1]: options.append(i)
	return options

func cycle(w):
	var options=choices(w)
	if options.size()==1: note="จอดรถที่พร้อมใช้ในช่อง P ของฐานก่อน • น้ำมันขั้นต่ำ 50%"
	var slot=options[(options.find(vehicle_slot if vehicle else -2)+1)%options.size()]
	vehicle=slot!=-2
	vehicle_slot=maxi(-1,slot)

func ride(w):
	if not vehicle: return "เดินเท้า • เปลี่ยน" if choices(w).size()>1 else "เดินเท้า • รอรถที่ P"
	var kind=w.fleet.kind if vehicle_slot<0 else w.fleet.parked[vehicle_slot].kind
	return w.fleet.NAMES[kind]+(" • ช่อง P" if vehicle_slot<0 else " #%d • ช่อง P"%(vehicle_slot+1))

func shift(w,g):
	var day=w.clock>=60. and w.clock<180.
	var mode=g.life.get("watch55",0)
	if mode==0: return 0
	if day!=(mode in [1,3]): return 1
	return 2 if mode>=3 else 0

func mealtime(w,g):
	return int(w.clock/10.) in [7,12,18] and g.life.food<70.

func eligible(w,g):
	var at_lot=w.camp!=w.HOME and g.joined and not g.in_car and g.order=="base" and w.tenure.parking(w,w.camp).any(func(p):return p.distance_to(g.p)<3.8)
	return (w.supply.on_site(w,g) or at_lot) and not w.recovery_team.infected(g.bio) and g.hp>=40 and not g.life.has("trip") and not w.homestead.alarm and w.bonds.partner(w,g)==null and not w.recovery_team.coma(g)

func destination(w,z):
	return w.camp if z<0 else w.city.HUBS[z]

func title(w,z):
	return "รอบฐาน" if z<0 else w.city.NAMES[z]

const MIN_FUEL=50
var preview_key=[]
var preview_cost=0

func route_target(w,z):
	return destination(w,z) if z>=0 else w.gate(w.camp)+Vector2(8,9)

# One shared vehicle. Round the whole return journey up once.
func fuel_cost(w,z,slot,preview=false):
	var start=w.car_pos if slot<0 else w.fleet.parked[slot].p
	var kind=w.fleet.kind if slot<0 else w.fleet.parked[slot].kind
	var end=route_target(w,z)
	var key=[start,end,kind]
	if preview and preview_key==key: return preview_cost
	var route=w.field.road(w,start,end,true)
	preview_key=key
	preview_cost=maxi(1,ceili(2.*route.get_baked_length()*w.fleet.FUEL[kind])) if route.point_count>0 else -1
	return preview_cost

func fuel_hint(cost):
	if cost<0: return "หาเส้นทางไม่ได้ • เลือกเขตอื่น"
	if cost>100: return "น้ำมันเต็มถังยังไม่พอ • เปลี่ยนรถหรือเขต"
	return "ไปกลับใช้ %d%% • ต้องมีอย่างน้อย %d%%"%[cost,maxi(MIN_FUEL,cost)]

func duration(w,z,car):
	if car and z<0: return 8.
	return ceilf(w.camp.distance_to(destination(w,z))*(.095 if car else .21))

func persist(w):
	if w.auto_save: w.checkpoint()

func send(w,g,k,by_car):
	return launch(w,[g.id],k,by_car,-1,false)

func launch(w,ids,k,car,z,equip,slot=-1,site=null):
	if ids.is_empty() or ids.size()>4: return "เลือกสมาชิกที่พร้อม 1–4 คน"
	var team=[]
	for i in ids:
		if ids.count(i)>1 or i not in range(w.guards.size()) or not eligible(w,w.guards[i]): return "ต้องอยู่ในฐาน • ชีวิต 40 ขึ้นไป • ไม่ติดเชื้อหรือติดภารกิจ"
		team.append(w.guards[i])
	var cost=0
	var route={}
	if site!=null:
		if car and slot not in choices(w): return "เลือกรถที่ช่อง P"
		route=w.field.prepare(w,site,car,slot,k)
		if route.is_empty(): return "ไม่มีของชนิดนี้ที่เข้าถึงได้ หรือเส้นทางไกลเกินไป"
		z=posmod(roundi((site.angle()+PI*.5)/(PI*.5)),4)
	if car:
		if car_away or w.driving: return "รถติดภารกิจอยู่"
		if slot< -1 or slot not in choices(w): return "เลือกคันที่พร้อมใช้งานในช่อง P ของฐาน"
		cost=fuel_cost(w,z,slot) if site==null else route.cost
		if cost<0 or cost>100: return fuel_hint(cost)
		var tank=w.ops.car if slot<0 else w.fleet.parked[slot].get("cargo",[70.])
		var required=maxi(MIN_FUEL,cost)
		if tank[0]<required: return "น้ำมันไม่พอ • เติมให้ถึง %d%% (ไปกลับใช้ %d%%)"%[required,cost]
		if slot>=0:
			var c=w.fleet.parked[slot]
			var cargo=c.get("cargo",[70.,false,false,0,0,0])
			if c.hp<=0 or cargo[1]: return "รถไม่พร้อม • ตรวจสภาพรถและยาง"
			w.fleet.swap(w,slot)
		if w.fleet.hp<=0 or w.ops.car[1]: return "ซ่อมรถและยางก่อน"
		reserved=-1
		car_away=true
		w.truck.hide()
		w.refresh_vehicle()
	var leg=duration(w,z,car) if site==null else route.leg
	var time=time_limit(car)
	var danger=z>=0 and w.defense.day>=3 and (w.defense.day+z+ids[0])%3==0
	for g in team:
		if equip: w.supply.issue(w,g)
		w.end_shift(g)
		g.order="trip"
		g.life.trip={"kind":k,"car":car,"time":time,"load":0,"progress":0.,"lead":ids[0],"zone":z,"leg":leg,"out":leg,"back":-1.,"sos":0.,"risk":danger,"start":w.camp}
		if site!=null:
			g.life.trip.merge({"site":site,"stop":route.stash,"checked":[],"haul":{},"pickups":[],"walk":0.,"waiting":0.,"leaving":false})
			g.life.trip.risk=false
		if car and g.id==ids[0]: g.life.trip.fuel_cost=cost
		g.body.hide()
		g.in_car=true
		g.task="หา"+GOODS[k]
	if site!=null:
		w.field.attach(w,team[0].life.trip,route)
		w.field.place(w,team[0].life.trip,route,team,0.)
	elif not team.is_empty() and team[0].life.has("trip") and team[0].life.trip.has("lead"): display_trip(w,team,w.guards[team[0].life.trip.lead].life.trip,0.)
	persist(w)
	return "ส่งทีม %d คน • "%ids.size()+(w.field.name_of(w,site) if site!=null else title(w,z))+" • หา"+GOODS[k]

func crew(w,id):
	return w.guards.filter(func(g):return g.life.has("trip") and g.life.trip.get("lead",g.id)==id)

func position(w,t):
	if t.has("site"): return travel_paths[t.lead].at if t.lead in travel_paths else t.site
	if not t.has("lead") or t.zone<0: return w.camp
	var end=destination(w,t.zone)
	if t.back>=0.: return w.camp.lerp(end,t.back/maxf(1.,t.leg))
	return t.start.lerp(end,1.-t.out/maxf(1.,t.leg))

func recall(w,t):
	if not t.has("lead"):
		t.time=0.
		return
	if t.back>=0.: return
	t.back=maxf(0.,t.leg-t.out)
	t.out=0.
	t.time=t.back+(ceilf(t.walk/3.)+1. if t.has("site") else 0.)
	t.sos=0.
	t.risk=false

func mark(w,r,o,s):
	for g in w.guards:
		if not g.life.has("trip"): continue
		var t=g.life.trip
		if t.get("lead",g.id)!=g.id: continue
		var pt=travel_paths[g.id].at if travel_paths.has(g.id) else position(w,t)
		var col="ff8062" if t.get("sos",0.)>0 else "5de9f5"
		if w.map_open and g.id in travel_paths:
			w.field.draw_path(w,travel_paths[g.id],o,s,col)
		elif w.map_open and t.has("lead") and t.zone>=0:
			w.hud.draw_dashed_line(o+t.start*s,o+destination(w,t.zone)*s,Color(col),1.8,7.)
		w.pin(r,o,pt,s,col,6)
		var at=o+pt*s
		if w.map_open and r.grow(-16).has_point(at):
			w.label_at(at+Vector2(10,-9),g.title+" • "+status(t),16,Color(col))

func status(t):
	if t.get("sos",0.)>0: return "SOS • ถูกล้อม"
	if t.get("back",-1.)>=0: return "กลับฐาน"
	if t.get("out",0.)>0: return "เดินทาง"
	return "หา"+GOODS[t.kind]

func time_limit(car):
	return 300. if car else 360.

func bag_limit(car):
	return 10 if car else 5

# Field training speeds up the matching search without creating extra loot.
const SCAVENGERS=[[1,3,6],[2],[0,5]]
func efficiency(w,g,kind):
	var bonus=.03*w.skills.effect(1,[1,3,2][kind],g)
	if g.bio.job in SCAVENGERS[kind]:
		bonus+=w.skills.expertise(w,w.skills.JOB_OUTPUT[g.bio.job],g)
	return bonus

func team_rate(w,team,kind):
	var rate=1.
	for g in team:
		if g.hp<=0: continue
		rate=maxf(rate,1.+.04*w.rank_of(g.life.sense)+.04*w.skills.effect(1,0,g)+efficiency(w,g,kind))
	return rate

func pace(w,g,car,z,kind):
	var step=(32. if car else 76.)*(1.-.04*w.rank_of(g.life.sense))
	step*=1.-.04*w.skills.effect(1,0,g)
	if z>=0: step*=.73 if z%3==kind else .87
	return step/(1.+efficiency(w,g,kind))

# Assume uninterrupted travel. A rescue or early recall changes the outcome.
func forecast(w,ids,car,z,kind):
	var travel=2.*duration(w,z,car)
	var window=maxf(0.,time_limit(car)-travel)
	var slots=0
	var longest=0.
	for id in ids:
		var step=pace(w,w.guards[id],car,z,kind)
		slots+=mini(bag_limit(car),floori(window/step))
		longest=maxf(longest,step*bag_limit(car))
	return [slots,travel+minf(window,longest)]

func arrival(w,minutes):
	var at=ceili(w.clock*w.MINUTES_PER_TICK+minutes)
	return "วันที่ %d เวลา %02d:%02d"%[w.defense.day+at/1440,(at/60)%24,at%60]

# Older saves only recorded the total and a single resource type.
func pickups(t):
	if t.has("pickups"): return t.pickups
	var slots=[]
	slots.resize(t.load)
	slots.fill(t.kind)
	return slots

func can_redirect(t):
	return t.has("lead") and t.back<0 and t.sos<=0

func load_total(team):
	var total=0
	for member in team: total+=member.life.trip.load
	return total

func return_goal(team,t):
	return ceili(team.size()*bag_limit(t.car)*t.get("return_pct",100)/100.)

func cycle_return(w,t):
	if not can_redirect(t): return
	var team=crew(w,t.lead)
	var loaded=load_total(team)
	# Never trigger an irreversible recall while cycling past a lower target.
	for i in 4:
		t.return_pct=t.get("return_pct",100)%100+25
		if return_goal(team,t)>loaded: break
	note="กลับเมื่อเก็บได้ %d ช่อง หรือครบเวลา"%return_goal(team,t)
	persist(w)

func redirect(w,t,k):
	if not can_redirect(t) or k not in range(3) or k==t.kind: return false
	for g in crew(w,t.lead):
		var trip=g.life.trip
		trip.pickups=pickups(trip)
		# Preserve completion percentage when the zone bonus changes.
		trip.progress*=pace(w,g,t.car,t.zone,k)/pace(w,g,t.car,t.zone,trip.kind)
		trip.kind=k
		g.task=status(t) if g.id==t.lead else ("เดินทาง" if t.out>0 else "หา"+GOODS[k])
	note="เปลี่ยนไปหา"+GOODS[k]+" • เก็บของเดิมไว้ครบ"
	persist(w)
	return true

func cargo(w,team,_kind):
	var result={}
	for g in team:
		if g.life.trip.has("haul"):
			var haul=g.life.trip.haul
			for item in haul: result[item]=result.get(item,0)+haul[item]
			continue
		var slots=pickups(g.life.trip)
		if slots.is_empty(): continue
		var rounds=slots.count(0)
		var meds=slots.count(1)
		var food=slots.count(2)
		if rounds:
			result["Rifle rounds"]=result.get("Rifle rounds",0)+ceili(rounds*2.4)
			result["Pistol rounds"]=result.get("Pistol rounds",0)+floori(rounds*1.6)
		if meds:
			result.Medkit=result.get("Medkit",0)+ceili(meds*.4)
			result.Cure=result.get("Cure",0)+ceili(meds*.2)
		if food: result.Food=result.get("Food",0)+food
	return result

func manifest(items):
	var names={"Bandage":"ผ้าพันแผล","Shells":"ลูกซอง","Water":"น้ำ","Coffee":"กาแฟ","Snack":"ขนม","Parts":"อะไหล่","Medkit":"ชุดยา","Food":"อาหาร","Cure":"ยาแก้เชื้อ","Rifle rounds":"ไรเฟิล","Pistol rounds":"ปืนพก"}
	var lines=[]
	for key in items: lines.append(names[key]+" +"+str(items[key]))
	return " • ".join(lines) if lines.size() else "ยังไม่มีของ"

func collect(w,g,mins):
	var t=g.life.trip
	var step=pace(w,g,t.car,t.get("zone",-1),t.kind)
	t.progress+=mins
	while t.progress>=step and t.load<bag_limit(t.car):
		t.progress-=step
		if t.has("pickups"): t.pickups.append(t.kind)
		t.load+=1

func expedition_move(w,team,t,minutes):
	if minutes<=0. or t.leg<=0.: return
	# Only the leader ticks. Legacy trips were dispatched under the old rules.
	if t.car and t.has("fuel_cost"):
		var tank=mission(w).cargo
		var left=maxf(0.,tank[0]-t.fuel_cost*minutes/(2.*t.leg))
		tank[0]=roundf(left) if absf(left-roundf(left))<0.0000001 else left
	if t.zone<0: return
	var meters=t.start.distance_to(t.get("site",destination(w,t.zone)))*minutes/t.leg
	if t.car:
		w.skills.travel_extra(w,0,meters,w.guards[t.lead])
	else:
		for person in team: w.skills.on_foot(w,meters,false,false,person)

func tick(w,g,dt):
	var t=g.life.trip
	if t.get("lead",g.id)!=g.id: return
	var team=crew(w,g.id)
	if t.has("site"):
		w.field.tick(w,t,team,dt)
		return
	var mins=minf(t.time,dt*w.GAME_MINUTES_PER_SECOND)
	if not t.has("lead"):
		collect(w,g,mins)
		t.time-=mins
		if t.time<=0 or t.load>=bag_limit(t.car): deliver(w,team)
		return
	var used=mins
	var goal=return_goal(team,t)
	while mins>0.00001:
		if t.back>=0:
			used-=maxf(0.,mins-t.back)
			expedition_move(w,team,t,minf(mins,t.back))
			t.back=maxf(0.,t.back-mins)
			t.time=t.back
			break
		if t.out>0:
			var travel=minf(mins,t.out)
			expedition_move(w,team,t,travel)
			t.out-=travel
			t.time-=travel
			mins-=travel
			continue
		if t.risk:
			t.risk=false
			var armed_member=team.filter(func(a):return a.ammo>=3)
			if armed_member.is_empty():
				t.sos=45.
				var warning="วิทยุ • "+g.title+" ถูกล้อมที่"+title(w,t.zone)+" • เปิดทีมสำรวจ"
				w.bonds.news(w,warning)
				w.notice=warning
				w.notice_time=8.
			else: armed_member[0].ammo-=3
		if t.sos>0:
			if w.city.surface(w.player).distance_to(destination(w,t.zone))<18.:
				t.sos=0.
				w.bonds.news(w,"ถึงจุดนัดพบแล้ว • ทีมเริ่มค้นหาต่อ")
				continue
			var wait=minf(mins,t.sos)
			t.sos-=wait
			t.time-=wait
			mins-=wait
			if t.sos<=0: recall(w,t)
			continue
		var part=minf(mins,minf(1.,maxf(0.,t.time-t.leg)))
		for member in team: collect(w,member,part)
		t.time-=part
		mins-=part
		if t.time<=t.leg+.00001 or load_total(team)>=goal: recall(w,t)
	for member in team:
		member.life.trip.time=t.time
		member.life.energy=maxf(0.,member.life.energy-used*.08)
		member.life.food=maxf(0.,member.life.food-used*.055)
		member.task=status(t)
	if t.back==0. or t.time<=0.: deliver(w,team)
	else: display_trip(w,team,t,dt)

func deliver(w,team):
	var first=team[0]
	var leader=w.guards[first.life.trip.get("lead",first.id)]
	var t=leader.life.trip
	if travel_paths.has(leader.id):
		var visual=travel_paths[leader.id]
		if visual.has("truck"): visual.truck.queue_free()
		travel_paths.erase(leader.id)
	var spot=unload(w) if t.car else w.camp+Vector2(0,2)
	var items=cargo(w,team,t.kind)
	for key in items: w.supply.store(w,key,items[key])
	for g in team:
		var slots=pickups(g.life.trip)
		var q=w.free_place(spot,g.body)
		if q==null: q=w.free_place(w.gate(w.camp)+Vector2.DOWN*2 if w.camp in w.forts else w.camp,g.body)
		if q==null: q=w.free_place(w.camp,g.body)
		g.p=w.safe_tile(w.camp) if q==null else q
		g.body.position=w.pos(g.p)
		g.body.show()
		g.in_car=false
		g.order="base"
		g.goal=w.camp
		g.next=g.p
		g.repath=0.
		g.task="ส่งของเข้าคลัง"
		g.life.erase("trip")
		for k in 3:
			var recovered=slots.count(k)
			if recovered==0: continue
			w.skills.award(w,1,float(recovered),g,[1,3,2][k])
			if g.bio.job in SCAVENGERS[k]: w.skills.work(w,w.skills.JOB_OUTPUT[g.bio.job],.25*recovered,g)
	if viewing==leader.id:
		viewing=-1
		overview=from_list
		from_list=false
	w.bonds.news(w,"ทีม "+leader.title+" กลับจาก"+(w.field.name_of(w,t.site) if t.has("site") else title(w,t.get("zone",-1)))+" • "+manifest(items))
	persist(w)

func leaders(w):
	var result=[]
	for g in w.guards:
		if g.life.has("trip") and g.life.trip.get("lead",g.id)==g.id: result.append(g)
	result.sort_custom(func(a,b):
		var ta=a.life.trip
		var tb=b.life.trip
		var aa=ta.get("sos",0.)
		var bb=tb.get("sos",0.)
		if (aa>0)!=(bb>0): return aa>0
		return aa<bb if aa!=bb else ta.time<tb.time)
	return result

func emergency(w):
	for g in w.guards:
		if g.life.has("trip") and g.life.trip.get("sos",0.)>0: return true
	return false

func helper(w,t):
	if t.get("sos",0.)<=0 or t.get("zone",-1)<0: return null
	var best=null
	for g in w.guards:
		if not g.life.has("trip") or g.ammo<3 or g.hp<=0: continue
		var id=g.life.trip.get("lead",g.id)
		if id==t.lead: continue
		var other=w.guards[id].life.trip
		if other.get("zone",-1)!=t.zone or other.out>0 or other.back>=0 or other.sos>0 or other.risk: continue
		if best==null or g.ammo>best.ammo: best=g
	return best

func assist(w,t):
	var g=helper(w,t)
	if g==null: return false
	g.ammo-=3
	if t.has("site") and t.lead in travel_paths: travel_paths[t.lead].timer=18.
	t.sos=0.
	t.risk=false
	for member in crew(w,t.lead): member.task=status(t)
	note=g.title+" ช่วยทีม "+w.guards[t.lead].title+" แล้ว • ใช้ 3 นัด"
	w.bonds.news(w,note)
	persist(w)
	return true

func team_row(w,i):
	return Rect2(w.hud.size*.5+Vector2(-542,-186+39*i),Vector2(1084,37))

func dashboard(w):
	var list=leaders(w)
	if list.is_empty():
		line(w,-495,-80,"ยังไม่มีทีมออกสำรวจ • แตะจัดทีมเพื่อเริ่มส่งสมาชิก",970,23)
		return
	for i in list.size():
		var g=list[i]
		var t=g.life.trip
		var team=crew(w,g.id)
		var total=load_total(team)
		var sos=t.get("sos",0.)
		var r=team_row(w,i)
		var y=r.position.y-w.hud.size.y*.5+26
		w.hud.draw_rect(r,Color("5d3028" if sos>0 else "19353e"))
		line(w,-527,y,g.title+" • %d คน"%team.size(),182,18,"ffffff")
		line(w,-330,y,title(w,t.get("zone",-1)),165,18)
		line(w,-155,y,"SOS • %d นาที"%ceili(sos) if sos>0 else status(t),165,19,"ffad85" if sos>0 else "97e3c8")
		line(w,20,y,"%d/%d ช่อง"%[total,team.size()*bag_limit(t.car)] if t.get("return_pct",100)==100 else "%d • เป้า %d"%[total,return_goal(team,t)],125,18)
		line(w,150,y,"ถึงไม่เกิน "+arrival(w,t.time),350,17)
		line(w,512,y,"›",24,24)
	line(w,-534,308,"แตะแถวเพื่อดูของ ช่วยทีมที่ส่ง SOS หรือเรียกกลับ",1030,18)

func rect(w,i):
	var p=w.hud.size*.5
	match i:
		-8,-9,-10: return Rect2(p+Vector2(46+(-8-i)*169,-5),Vector2(160,58))
		-11: return Rect2(p+Vector2(45,75),Vector2(316,56))
		-12: return Rect2(p+Vector2(370,75),Vector2(173,56))
		-7: return Rect2(p+Vector2(45,-247),Vector2(498,49))
		-1: return w.hub.tab(w,0) if not panel else Rect2(p+Vector2(-545,-247),Vector2(255,49))
		-2: return Rect2(p+Vector2(45,147),Vector2(242,54))
		-3: return Rect2(p+Vector2(302,147),Vector2(242,54))
		-4: return Rect2(p+Vector2(-271,-247),Vector2(291,49))
		-5: return Rect2(p+Vector2(46,232),Vector2(498,60))
		-6: return Rect2(p+Vector2(45,75),Vector2(498,56))
	if i>=20:
		var offset=[Vector2(0,-99),Vector2(149,-15),Vector2(0,69),Vector2(-149,-15),Vector2(0,-15)][i-20]
		return Rect2(p+Vector2(294,-15)+offset-Vector2(69,29),Vector2(138,58))
	if i<3: return Rect2(p+Vector2(45+i*169,232),Vector2(160,60))
	return Rect2(p+Vector2(-545,-187+(i-3)*39),Vector2(565,37))

func active(w):
	if viewing<0 or viewing>=w.guards.size() or not w.guards[viewing].life.has("trip"): return null
	return w.guards[viewing].life.trip

func choose_member(w,g):
	if planning:
		if not w.supply.on_site(w,g) or g.order!="base":
			note="สั่งกลับฐานก่อนจัดเวร"
			return
		g.life.watch55=(g.life.get("watch55",0)+1)%WATCH.size()
		if g.life.job not in [0,7]: w.end_shift(g)
		persist(w)
	elif g.life.has("trip"):
		var id=g.life.trip.get("lead",g.id)
		viewing=-1 if viewing==id else id
	else:
		viewing=-1
		if g.id in chosen: chosen.erase(g.id)
		elif not eligible(w,g): note="สมาชิกยังไม่พร้อม • ตรวจสุขภาพ ตำแหน่ง และภารกิจคู่"
		elif chosen.size()<4: chosen.append(g.id)
		else: note="หนึ่งทีมมีได้สูงสุด 4 คน"

func input(w,e,tap,key):
	if not panel and (w.skills.shown or w.bonds.shown or w.ops.shown or w.recovery_team.shown or w.supply.shown or w.crossings.shown): return false
	if key==KEY_L or tap and rect(w,-1).has_point(e.position):
		w.field.reset()
		panel=not panel
		overview=false
		from_list=false
		note=""
		planning=false
		viewing=-1
		chosen.clear()
		zone=-1
		vehicle=false
		vehicle_slot=-1
		armed=false
		w.hud.queue_redraw()
		return true
	if not panel: return false
	if not tap: return true
	note=""
	w.hud.queue_redraw()
	if rect(w,-7).has_point(e.position):
		overview=not overview
		from_list=false
		planning=false
		viewing=-1
		return true
	if rect(w,-4).has_point(e.position):
		overview=false
		from_list=false
		viewing=-1
		planning=not planning
		return true
	if overview:
		var list=leaders(w)
		for i in list.size():
			if team_row(w,i).has_point(e.position):
				viewing=list[i].id
				overview=false
				from_list=true
				break
		return true
	var people=w.members()
	for j in people.size():
		if rect(w,j+3).has_point(e.position):
			choose_member(w,people[j])
			return true
	if planning: return true
	var t=active(w)
	if t!=null:
		for k in 3:
			if rect(w,-8-k).has_point(e.position):
				redirect(w,t,k)
				return true
		if can_redirect(t) and rect(w,-11).has_point(e.position):
			cycle_return(w,t)
			return true
		if rect(w,-5).has_point(e.position):
			recall(w,t)
			note="วิทยุเรียกทีมกลับแล้ว"
			persist(w)
		elif rect(w,-12 if can_redirect(t) else -6).has_point(e.position):
			if t.get("sos",0.)>0:
				if not assist(w,t): note="ต้องมีอีกทีมค้นในเขตเดียวกันและมีคนพก 3 นัด"
			else:
				viewing=-1
				from_list=false
		return true
	if w.field.click(w,e.position): return true
	if w.field.selected!=null:
		if w.field.button(w,4).has_point(e.position):
			w.field.options(w)
			w.field.picking=true
			return true
		if w.field.button(w,5).has_point(e.position):
			w.city.target=w.field.selected
			w.team_open=false
			panel=false
			w.toggle_map()
			return true
	if rect(w,-2).has_point(e.position): cycle(w)
	if rect(w,-3).has_point(e.position): armed=not armed
	for i in 5:
		if w.field.selected==null and rect(w,20+i).has_point(e.position): zone=i if i<4 else -1
	for k in 3:
		if rect(w,k).has_point(e.position):
			note=launch(w,chosen,k,vehicle,zone,armed,vehicle_slot,w.field.selected)
			if not chosen.is_empty() and w.guards[chosen[0]].life.has("trip"):
				chosen.clear()
				w.field.reset()
				vehicle=false
				vehicle_slot=-1
	return true

func line(w,x,y,text,width=495,size=20,col="aed7ce"):
	w.journey.chat.fit(w,w.hud.size*.5+Vector2(x,y),text,width,size,Color(col))

func draw(w):
	var team=w.members()
	var p=w.hud.size*.5
	var h=w.hud
	w.chip(rect(w,-1),"กลับหน้าชุมชน")
	w.chip(rect(w,-4),"ไปจัดทีมสำรวจ" if planning else "จัดเวร / ตารางชีวิต")
	w.chip(rect(w,-7),"จัดทีมสำรวจ" if overview else ("SOS • " if emergency(w) else "")+"ติดตามทุกทีม (%d)"%leaders(w).size())
	if overview:
		line(w,-542,-273,"ศูนย์วิทยุ  /  ทีมที่ออกสำรวจ",830,26,"ffce8f")
		dashboard(w)
		return
	line(w,-542,-273,"ตารางชีวิต   /   แตะชื่อเพื่อเปลี่ยนเวร" if planning else "ทีมสำรวจ   /   เลือกสมาชิก  %d จาก 4 คน"%chosen.size(),870,26,"ffce8f")
	var t=active(w)
	for j in team.size():
		var g=team[j]
		var r=rect(w,j+3)
		var busy=g.life.has("trip")
		var id=g.life.trip.get("lead",g.id) if busy else -1
		var focus=(id==viewing if busy else g.id in chosen) and not planning
		h.draw_rect(r,Color("27675b" if focus else "253e49" if busy else "1b3339"))
		var caption="พร้อม" if eligible(w,g) else "ไม่พร้อม"
		if busy: caption=status(w.guards[id].life.trip)+" • %d/%d"%[g.life.trip.load,10 if g.life.trip.car else 5]
		if not busy and eligible(w,g) and not planning:
			for k in 3:
				if g.bio.job in SCAVENGERS[k]:
					caption="พร้อม • หา%sเร็วขึ้น %d%%"%[GOODS[k],roundi(100*efficiency(w,g,k))]
		if planning: caption=WATCH[g.life.get("watch55",0)]+" • "+("สำรวจ" if busy else g.task)
		var prefix="+  " if focus else ""
		line(w,-531,r.position.y-p.y+26,prefix+g.title,155,19,"ffffff")
		line(w,-370,r.position.y-p.y+26,caption,224,18,"ffcb81" if busy else "92e3c7")
		line(w,-135,r.position.y-p.y+26,"แรง %d • อิ่ม %d"%[g.life.energy,g.life.food] if planning else "HP %d  •  %d นัด"%[g.hp,g.ammo],147,16)
	if team.is_empty(): line(w,-537,-103,"ชวนผู้รอดชีวิตเข้าทีมและพากลับฐานก่อน")
	line(w,-538,302,note if note!="" else "แตะสมาชิกที่ออกไปแล้วเพื่อติดตามหรือเรียกกลับ",550,18,"ffcb81")
	if planning:
		line(w,50,-166,"ตารางเวรประจำฐาน",485,25,"ffcb81")
		var rows=["06.00–18.00   เวรกลางวัน","18.00–06.00   เวรกลางคืน","งาน   •   ผลิตของและทำงานที่มอบหมาย","ยาม   •   เฝ้าแนวรั้วหรือป้อมที่ว่าง","นอกเวร   •   พักเมื่อมีเตียงว่าง","07.00 / 12.00 / 18.00   กินเมื่อเริ่มหิว","เมื่อฐานถูกบุก ทุกเวรช่วยกันป้องกัน","อัตโนมัติ   •   เลือกตามงานและสภาพร่างกาย"]
		for i in rows.size(): line(w,51,-119+i*54,rows[i])
		return
	if t!=null:
		var team_out=crew(w,viewing)
		var total=load_total(team_out)
		line(w,46,-165,"ทีม "+w.guards[viewing].title+" • "+(w.field.name_of(w,t.site) if t.has("site") else title(w,t.get("zone",-1))),490,24,"ffcb81")
		line(w,46,-132,status(t)+"   /   "+("รถ" if t.car else "เดินเท้า")+"   /   %d คน"%team_out.size())
		var limit=team_out.size()*bag_limit(t.car)
		line(w,46,-101,"%d/%d ช่อง • ถึงฐานไม่เกิน "%[total,limit]+arrival(w,t.time),498,19)
		h.draw_rect(Rect2(p+Vector2(46,-83),Vector2(495,7)),Color("324c59"))
		h.draw_rect(Rect2(p+Vector2(46,-83),Vector2(495.*total/limit,7)),Color("77dcc1"))
		var goods=manifest(cargo(w,team_out,t.kind)).split(" • ")
		line(w,46,164," • ".join(goods.slice(0,3)),498,18,"ffce8f")
		line(w,46,196," • ".join(goods.slice(3)),498,18,"ffce8f")
		if t.get("sos",0)>0:
			line(w,46,-34,"ไปที่จุดสีส้มในแผนที่ภายใน %d นาที"%ceili(t.sos),490,22,"ff9975")
			line(w,46,17,"หากไม่มีคนช่วย ทีมจะถอนตัวพร้อมของที่เก็บได้")
		elif can_redirect(t):
			line(w,46,-32,"เปลี่ยนเป้าหมาย • ของที่เก็บแล้วจะอยู่ในกระเป๋า",498,19)
			for k in 3: w.chip(rect(w,-8-k),("✓ " if k==t.kind else "หา")+GOODS[k])
		else: line(w,46,-23,"ติดตามตำแหน่งทีมได้จากจุดสีฟ้าในแผนที่")
		var support=helper(w,t)
		var action="จัดทีมอื่น"
		if t.get("sos",0.)>0:
			action="ช่วยโดย "+support.title+" • 3 นัด" if support!=null else "ไม่มีทีมพร้อมช่วยในเขตนี้"
		if can_redirect(t):
			w.chip(rect(w,-11),"กลับที่ %d%% • %d ช่อง"%[t.get("return_pct",100),return_goal(team_out,t)])
			w.chip(rect(w,-12),action)
		else: w.chip(rect(w,-6),action)
		w.chip(rect(w,-5),"กำลังกลับฐาน" if t.get("back",-1.)>=0 else "วิทยุเรียกกลับ")
		return
	w.field.choose_ui(w)
	if w.field.picking: return
	if w.field.selected!=null:
		var valid_car=not vehicle or vehicle_slot in choices(w)
		if valid_car:
			var plan=w.field.plan(w,w.field.selected,vehicle,vehicle_slot,true)
			line(w,45,120,"ไปกลับ %d นาที • จุ %d ช่อง"%[int(plan.leg*2),chosen.size()*bag_limit(vehicle)],495,18)
			line(w,45,221,fuel_hint(plan.cost) if vehicle else "เลือกประเภทของที่ต้องการด้านล่าง",495,18,"ffce8f")
		w.chip(rect(w,-2),ride(w))
		w.chip(rect(w,-3),"เติมกระสุนจากคลัง" if armed else "กระสุนที่มีอยู่")
		for k in 3: w.chip(rect(w,k),"หา"+GOODS[k])
		return
	for i in 4: h.draw_line(rect(w,24).get_center(),rect(w,20+i).get_center(),Color("51776b"),3.)
	for i in 5:
		var z=i if i<4 else -1
		var r=rect(w,20+i)
		h.draw_rect(r,Color("387366" if zone==z else "203c42"))
		if zone==z: h.draw_rect(r,Color("ffca7b"),false,2.)
		h.draw_string(w.ui_font,r.position+Vector2(0,24),title(w,z),HORIZONTAL_ALIGNMENT_CENTER,138,18,Color.WHITE)
		h.draw_string(w.ui_font,r.position+Vector2(0,46),"ทุกชนิด" if z<0 else GOODS[z%3]+" +",HORIZONTAL_ALIGNMENT_CENTER,138,15,Color("ffce8f"))
	var travel=2*int(duration(w,zone,vehicle))
	line(w,45,115,"ไปกลับ %d นาที • ค้นได้ %d นาที • จุ %d ช่อง"%[travel,int(time_limit(vehicle))-travel,chosen.size()*bag_limit(vehicle)],499,18)
	if not chosen.is_empty():
		var latest=0.
		for k in 3: latest=maxf(latest,forecast(w,chosen,vehicle,zone,k)[1])
		if not vehicle: line(w,46,222,"กลับไม่เกิน "+arrival(w,latest)+" • จำนวนโดยประมาณ",495,16)
		if vehicle and vehicle_slot in choices(w):
			line(w,46,222,fuel_hint(fuel_cost(w,zone,vehicle_slot,true)),495,18,"ffcb81")
		elif vehicle: line(w,46,222,"เลือกรถที่พร้อมใช้งานในช่อง P",495,16)
	w.chip(rect(w,-2),ride(w))
	w.chip(rect(w,-3),"เติมกระสุนจากคลัง" if armed else "กระสุนที่มีอยู่")
	for k in 3:
		var label="หา"+GOODS[k]
		if not chosen.is_empty(): label+=" ~%d"%forecast(w,chosen,vehicle,zone,k)[0]
		w.chip(rect(w,k),label)

# Transient paths are rebuilt after a load. The trip clock remains authoritative.
var travel_paths={}

func make_path(w,a,b):
	var curve=Curve2D.new()
	var path=w.nav.get_point_path(Vector2i(w.safe_tile(a)),Vector2i(w.safe_tile(b)))
	if path.is_empty(): return curve
	for p in path: curve.add_point(p)
	return curve

func point_on(path,fraction):
	return path.sample_baked(clampf(fraction,0.,1.)*path.get_baked_length())

func display_trip(w,team,t,dt):
	var id=t.lead
	var local=t.zone<0
	var home=mission(w).p if t.car else t.start
	var target=route_target(w,t.zone)
	if not travel_paths.has(id):
		var route=w.field.road(w,home,target,t.car)
		if route.point_count==0:
			# The district marker may be inside a sealed block.
			for ring in range(1,7):
				for side in [Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]:
					route=make_path(w,home,target+side*ring)
					if route.point_count>1: break
				if route.point_count>1: break
			if route.point_count<2:
				w.notice="ไม่มีทางไปจุดค้นหา • ทีมกลับฐาน"
				w.notice_time=3.
				deliver(w,team)
				return
		var finish=point_on(route,1.)
		var stash=finish+Vector2(6,5)
		var distance=42.
		for pt in w.caches:
			var gap=finish.distance_to(pt)
			if gap<distance and not w.city.upstairs(pt):
				stash=pt
				distance=gap
		var search=w.field.access(w,w.caches[stash].room,stash,finish) if stash in w.caches else null
		if search==null or search.point_count<2: search=make_path(w,finish,finish+Vector2(6,5))
		if search.point_count<2:
			for side in [Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]:
				search=make_path(w,finish,finish+side*5.)
				if search.point_count>1: break
		var record={"stash":stash,"route":route,"search":search,"entry":{},"at":home}
		for g in team:
			record.entry[g.id]=make_path(w,g.p,home)
		if t.car: record.truck=w.fleet.body(w,mission(w).kind,home,mission(w).yaw)
		travel_paths[id]=record
	var r=travel_paths[id]
	var elapsed=time_limit(t.car)-t.time
	var leg=maxf(1.,t.leg)
	var portion=minf(3.,leg*.22)
	var fraction=clampf((leg-t.out-portion)/(leg-portion),0.,1.)
	if local and not t.has("fuel_cost"): fraction=minf(1.,minf(elapsed,t.time)/8.)
	elif t.back>=0.: fraction=t.back/leg
	var center=point_on(r.route,fraction)
	var heading=center-r.get("vehicle_pos",home)
	r.vehicle_pos=center
	r.at=center
	if t.car:
		if heading.length_squared()>.00001:
			r.truck.rotation.y=atan2(-heading.x,-heading.y)
			for axle in 2: r.truck.get_child(axle).rotation.x-=heading.length()/.319
		r.truck.position=w.pos(center)
	var searching=t.out<=0. and t.back<0
	for i in team.size():
		var g=team[i]
		var path=r.entry[g.id]
		var before=g.p
		var pt=center
		var walking=not t.car
		var gathering=false
		if fraction<=0 and t.back<0 and path.point_count>0:
			pt=point_on(path,elapsed/portion)
			walking=true
		elif searching and r.search.point_count>1:
			var duration=maxf(2.,r.search.get_baked_length()/2.65)
			var cycle=fposmod(elapsed-(8.+portion if local else leg)-i*.42,duration*2.+6.)
			var part=clampf(minf(cycle,duration*2.+6.-cycle)/duration,0.,1.)
			pt=point_on(r.search,maxf(0.,part-i*.68/maxf(1.,r.search.get_baked_length())))
			gathering=part>=.999
			walking=true
		elif not t.car:
			pt=point_on(r.route,fraction+(-1. if t.back<0 else 1.)*i*1.1/maxf(1.,r.route.get_baked_length()))
		if searching: walking=true
		if walking and t.car:
			pt=disembark(w,r.truck,pt,i)
			if searching: w.openings.passage(w,g.p,pt)
		g.in_car=not walking
		if searching: g.task="ลงรถค้นหา • "+GOODS[t.kind] if t.car else status(t)
		g.p=pt
		g.body.visible=walking
		if not walking: continue
		var d=pt-before
		g.body.position=w.pos(pt)
		if d.length()>.001: g.body.rotation.y=atan2(-d.x,-d.y)
		w.stride(g.body,dt,1. if d.length()>.001 else 0.)
		w.combat_pose(g.body,false,dt)
		if gathering:
			var face=pt.direction_to(r.stash)
			g.body.rotation.y=atan2(-face.x,-face.y)
			g.body.get_node("Coat").rotation.x=-.23
			w.bend_arm(g.body,1,Vector3(.26,1.12,-.22),Vector3(.1,.95+.07*sin(elapsed*5.),-.48))
		if i==0 and walking: r.at=pt

# Mission vehicles replace the hidden parking-slot mesh while dispatched.
func active_truck():
	if car_away:
		for r in travel_paths.values():
			if r.has("truck") and is_instance_valid(r.truck) and r.truck.visible: return r.truck
	return null

func blocks(w,p,pad):
	var node=active_truck()
	if node==null: return false
	return w.vehicle_gap(p,Vector2(node.position.x,node.position.z),node.rotation.y)<pad

func disembark(w,node,pt,i):
	var center=Vector2(node.position.x,node.position.z)
	var yaw=node.rotation.y
	if w.vehicle_gap(pt,center,yaw)>=w.RADIUS: return pt
	var q=(pt-center).rotated(yaw)
	if q.length_squared()<.08:
		q=Vector2(.2 if i%2==0 else -.2,-.44 if i<2 else .64)
	var side=1 if q.x>0 else -1
	var choices=[Vector2(side*1.43,q.y),Vector2(q.x,2.07),Vector2(q.x,-2.07),Vector2(-side*1.43,q.y)]
	choices.sort_custom(func(a,b):return a.distance_squared_to(q)<b.distance_squared_to(q))
	for p in choices:
		var dest=center+p.rotated(-yaw)
		if w.floor_clear(dest): return dest
	return center+choices[0].rotated(-yaw)
