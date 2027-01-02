extends RefCounted

# Each outpost has a keeper and a courier. The car stays in the ordinary
# fleet for collision, visibility and save/load even when its driver gets out.
const NAMES = [["เรน","ฟลินน์","โซล","นีล"],["บรูก","รอย","เดล","ลินน์"],["ซาชา","ไมกา","รีด","ฟิน"],["เจส","ไวแอตต์","เจย์","ริน"]]
const VOICES = ["ไฟที่สถานีดับไปสามคืนแล้ว เราคอยฟังเสียงคนเคาะรั้ว","เราเคยดูแลถนนสายนี้ ก่อนขบวนอพยพจะทิ้งเราไว้","เราปลูกอาหารได้ แต่คนดูแลแปลงผักกำลังป่วย","รถส่งของหายไปสองคัน เราไม่ไว้ใจรถที่ผ่านมาง่าย ๆ"]
const ROUTE = ["พักที่ค่าย","เดินไปขึ้นรถ","ขับไปหาเสบียง","ค้นร้าน","ขนของกลับรถ","ขับกลับค่าย","ส่งของที่ค่าย"]
var people = []
var groups = []
var hostile = []

func save():
	var data = []
	for f in groups:
		var members = []
		for g in f.members:
			members.append([g.p,g.hp,g.stage,g.timer,g.cargo,g.in_car,g.loot])
		data.append([f.state,f.goods,f.car,f.event,f.rest,members])
	return data

var portraits = []

func setup(w,data,stored=[],modern=false):
	var a = w.city.avenues
	var excluded = w.people.slice(0,8).map(func(b):return b.face)
	var spare = range(12 if w.legacy_cast else 24).filter(func(i):return i not in excluded)
	if not w.legacy_cast: portraits = spare.slice(0,16) if stored.is_empty() else stored
	for n in 4:
		var site = a.camps[n]
		var start = site+Vector2(10 if n<2 else -10,10)
		var f = {"id":n,"name":a.GROUPS[n],"base":site,"shop":a.stops[n],"start":start,"end":start+Vector2(0,37),"members":[],"goods":2,"car":-1,"state":"quiet","event":0,"rest":0.}
		groups.append(f)
		if not data.is_empty():
			f.state = data[n][0]
			f.goods = data[n][1]
			f.car = data[n][2]
			f.event = data[n][3]
			f.rest = data[n][4]
		if f.car<0 and f.state!="fallen":
			for offset in [0.,2.,4.,6.]:
				var at = start+Vector2(0,offset)
				if not w.truck_clear(at,PI) or w.vehicle_gap(w.car_pos,at,PI)<2. or w.player.distance_to(at)<3.: continue
				f.car = w.fleet.parked.size()
				w.fleet.park(w,[0,3,1,0][n],at,PI,w.fleet.HP[[0,3,1,0][n]])
				break
		if f.car>=0: w.fleet.parked[f.car].owner = f.name
		for j in (2 if f.state=="fallen" else 4):
			var bio = w.people[1+n+j].duplicate()
			bio.name = NAMES[n][j]
			bio.face = spare[n%spare.size()] if j==0 else w.people[1+(n+3)%7].face
			bio.coat = ["437165","90442c","998050","425d72"][n] if j==0 else ["595741","694436","534729","3f4856"][n]
			bio.look = (n+j)%4
			if j>=2:
				bio.face = (bio.face+j*3+n)%12
				bio.coat = "91744d" if j==2 else "446959"
			if not w.legacy_cast: bio.face = portraits[n*4+j]
			bio.height = w.tailor.cast.SHAPE[bio.face][0]
			var at = site+[Vector2(-1.3,6),Vector2(1.3,6),Vector2(-3,6),Vector2(3,6)][j]
			var body = w.actor(at,true,8+n*2+j,bio)
			var g = {"p":at,"home":at,"next":at,"repath":0.,"hp":100,"title":bio.name,"bio":bio,"body":body,"faction":n,"driver":j==1,"in_car":false,"stage":0,"timer":1.5+n,"cargo":0,"loot":null,"task":"เฝ้าประตู","hit":0.,"fire":0.,"joined":false,"active":false,"stagger":0.,"delay":0.,"life":{"job":-1,"run":10,"branches":[0,0,0,0,0],"mastery":[0,0,0,0,0]},"id":j}
			if not data.is_empty() and j<data[n][5].size():
				var v = data[n][5][j]
				g.p = v[0]
				g.hp = clampi(v[1]*(1 if modern else 25),0,100)
				g.stage = v[2]
				g.timer = v[3]
				g.cargo = v[4]
				g.in_car = v[5]
				g.loot = v[6]
			if not g.in_car and g.hp>0:
				var clear = w.free_place(g.p,body)
				if clear!=null: g.p = clear
			g.body.position = w.pos(g.p)
			g.body.visible = not g.in_car and g.hp>0
			people.append(g)
			f.members.append(g)
		if f.state=="fight": stand_down(f)

const GRACE=8.
func stand_down(f):
	f.alert=-1.
	for g in f.members: hostile.erase(g)

func arm(f):
	f.state = "fight"
	stand_down(f)

func engage(f):
	for g in f.members:
		if g.hp>0 and g not in hostile: hostile.append(g)

func down(w,g):
	if not g.in_car: w.aftermath.fallen(w,g)
	g.body.visible = false
	hostile.erase(g)
	var f = groups[g.faction]
	if f.members.all(func(a):return a.hp<=0):
		f.state = "fallen"
		if f.car>=0: w.fleet.parked[f.car].erase("owner")
		f.car = -1
		f.rest = -1.
		w.notice = f.name+" • ค่ายถูกทิ้งร้าง"
		w.notice_time = 3.

func announce(w,f,line):
	w.notice = f.name+" • "+line
	w.notice_time = 4.1

func warning(w):
	for f in groups:
		if f.state!="fight" or f.get("alert",-1.)<=0.: continue
		var rect=Rect2(w.hud.size*.5+Vector2(-237,-169),Vector2(474,53))
		w.hud.draw_rect(rect,Color("321d15ed"))
		w.hud.draw_rect(Rect2(rect.position,Vector2(474.*minf(1.,f.alert/GRACE),4)),Color("f4a654"))
		w.journey.chat.fit(w,rect.position+Vector2(13,35),f.name+" • ถอยหรือเจรจา ก่อนเปิดยิงใน %d วิ."%ceili(f.alert),448,19,Color("ffe3ad"))
		return

func watch(w,f,dt):
	var close=false
	var seen=false
	for g in f.members:
		if g.hp<=0 or g.in_car: continue
		var d=g.p.distance_to(w.player)
		if d>13.: continue
		var edge=w.player-g.p.direction_to(w.player)*1.95 if w.driving else w.player
		if not w.clear_line(g.p,edge): continue
		seen=true
		if d<=9.: close=true
	if not seen or (not close and f.get("alert",-1.)!=0.):
		stand_down(f)
		return
	if f.get("alert",-1.)<0.:
		f.alert=GRACE+(4. if w.ops.plan.lead==3 else 0.)
		announce(w,f,"หยุดก่อน! ถอยออกไปหรือเข้ามาเจรจา")
	elif f.alert>0.:
		f.alert=maxf(0.,f.alert-dt)
		if f.alert==0.:
			engage(f)
			announce(w,f,"หมดเวลาเตือน • หลบออกจากแนวยิง!")

func incident(w,f,dt):
	f.rest = maxf(0.,f.rest-dt)
	if f.state=="fight":
		watch(w,f,dt)
		return
	if f.state=="demand":
		if w.player.distance_to(f.base)>23:
			f.state = "quiet"
			f.rest = 55.
		elif w.player.distance_to(f.base+Vector2(0,6))<6.5:
			if f.rest<=0.:
				arm(f)
				watch(w,f,0.)
		return
	if f.state!="quiet" or f.rest>0 or w.player.distance_to(f.base+Vector2(0,7))>14: return
	if f.members[0].hp<=0 and f.members[1].in_car: return
	f.event += 1
	var die = posmod(int(w.run_seed/5)+f.event+f.id*3,5)
	if f.id in [1,3]:
		if die==1 or die==3:
			arm(f)
			f.rest = 0.
			watch(w,f,0.)
		else:
			f.state = "demand"
			f.rest = 16.
			announce(w,f,"จ่ายอาหาร 2 มื้อ หรือถอยออกไป")
	else:
		f.state = "sos"
		announce(w,f,"ขอชุดยา 1 ชุดที่ประตูค่าย")
		if die!=0:
			for i in range(2+die%2):
				var at = f.base+Vector2(-6.+i*4.,13.)
				if not w.floor_clear(at) or w.player.distance_to(at)<4.: continue
				w.spawn(at)
				w.senses.noise(w,f.base+Vector2(0,7),12.)

var raider=null
var pursuit=0.

func intercept(w):
	if raider!=null: return false
	for id in [1,3]:
		var f=groups[id]
		if f.state!="quiet": continue
		for g in f.members:
			if g.hp<=0 or g.driver or w.relief.assigned(g): continue
			raider=g
			pursuit=240.
			hostile.append(g)
			return true
	return false

# Keep a waypoint until reached. Replanning at every cell boundary can
# alternate between equally short paths on opposite sides of a building.
func travel(w,g,goal,dt,speed,stop):
	if g.p.distance_to(goal)<=stop and w.clear_line(g.p,goal):
		g.erase("journey80")
		w.stride(g.body,0.,0.)
		return true
	var trip=g.get("journey80",{})
	if trip.is_empty() or trip.goal!=goal or trip.stuck>1. or g.p.distance_to(trip.path[trip.index])>2.:
		var src=w.safe_tile(g.p)
		var dst=w.safe_tile(goal)
		var mode=w.nav.diagonal_mode
		w.nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
		var path=w.route_around(src,dst)
		w.nav.diagonal_mode=mode
		if path.is_empty(): return false
		trip={"goal":goal,"path":path,"index":0,"stuck":0.}
		g.journey80=trip
	while trip.index<trip.path.size()-1 and g.p.distance_to(trip.path[trip.index])<.06:
		trip.index+=1
	var step=trip.path[trip.index]-g.p
	var before=g.p
	w.move_member(g,step.limit_length(speed*dt))
	trip.stuck=trip.stuck+dt if before.distance_to(g.p)<.003 else 0.
	g.body.position=w.pos(g.p)
	if step.length()>.01: g.body.rotation.y=atan2(-step.x,-step.y)
	w.stride(g.body,dt,.88)
	return false

func visit(w,dt):
	if raider==null: return
	var g=raider
	var f=groups[g.faction]
	pursuit-=dt
	if g.hp<=0 or pursuit<=0. or w.camp==w.HOME or f.state!="quiet":
		hostile.erase(g)
		raider=null
		return
	g.fire-=dt
	g.hit-=dt
	g.stagger-=dt
	if g.stagger>0.: return
	var alert=f.get("alert",-1.)
	f.alert=0.
	var fighting=defend(w,f,g,dt)
	f.alert=alert
	if not fighting:
		g.task="ตามสัญญาณวิทยุ"
		if travel(w,g,w.gate(w.camp)+Vector2(0,1.5),dt,3.9,1.2): pursuit=minf(pursuit,30.)

func tick(w,dt):
	for g in people: w.fieldwork.stow(g)
	w.relief.tick(w,dt)
	visit(w,dt)
	var sync = false
	for f in groups:
		if f.state=="fallen": continue
		if w.player.distance_squared_to(f.base)>8100.:
			if f.state=="fight": stand_down(f)
			if f.state=="demand": f.state = "quiet"
			continue
		incident(w,f,dt)
		for g in f.members:
			if w.result!="": return
			if g==raider or w.relief.assigned(g): continue
			if g.hp<=0:
				if g in hostile: down(w,g)
				continue
			g.hit -= dt
			g.fire -= dt
			g.stagger -= dt
			if g.in_car:
				sync = drive(w,f,g,dt) or sync
				continue
			w.reset_gun(g.body,dt)
			w.motion.soil(g.body,g.hp,100)
			w.stride(g.body,0.,0.)
			w.combat_pose(g.body,false,0.)
			if g.stagger>0.: continue
			if defend(w,f,g,dt): continue
			if f.state=="fight" and f.get("alert",-1.)>0 and g.p.distance_to(w.player)<10.:
				g.body.rotation.y=atan2(g.p.x-w.player.x,g.p.y-w.player.y)
				g.task="เตือนให้ถอย • คุยได้"
				continue
			if f.state!="fight" and w.make_way(g,dt): continue
			if w.pause_yield(g,dt): continue
			if w.player.distance_to(g.p)<2.18 and w.clear_line(g.p,w.player):
				g.task = "คุยได้" if f.state!="sos" else "ต้องการชุดยา"
				g.body.rotation.y = atan2(g.p.x-w.player.x,g.p.y-w.player.y)
				if w.player.distance_to(g.p)<.94 and w.hero.get_meta("moving",0.)>.08:
					w.move_member(g,g.p.direction_to(w.player).orthogonal()*dt*2.65)
					g.body.position = w.pos(g.p)
				continue
			if g.driver and f.car>=0:
				courier(w,f,g,dt)
				if g.cargo>0 and not g.in_car: w.fieldwork.carry(w,g)
			else: w.fieldwork.post(w,f,g,dt)
	if sync:
		w.parked_stamp = -1
		w.refresh_vehicle()

func defend(w,f,g,dt):
	var enemy = null
	var closest = 9.
	for e in w.enemies:
		var d = g.p.distance_to(e.p)
		if d<closest and w.clear_line(g.p,e.p):
			closest = d
			enemy = e
	var aiming=false
	var ally=null
	if g in hostile and f.get("alert",-1.)==0.:
		var edge=w.player-g.p.direction_to(w.player)*1.95 if w.driving else w.player
		if g.p.distance_to(w.player)<closest and w.clear_line(g.p,edge):
			closest=g.p.distance_to(w.player)
			aiming=true
		for peer in w.guards:
			if not peer.joined or peer.hp<=0 or peer.in_car or not peer.body.visible: continue
			var d=g.p.distance_to(peer.p)
			if d<closest and w.clear_line(g.p,peer.p):
				closest=d
				ally=peer
				aiming=true
	if not aiming and enemy==null: return false
	var target=ally.p if ally!=null else w.player if aiming else enemy.p
	if closest<w.instincts.resolve(g.bio) and not g.driver and not w.relief.assigned(g):
		w.instincts.retreat(w,g,target,dt)
		if not w.clear_line(g.p,target): return true
	var axis = g.p.direction_to(target)
	g.task = "ซุ่มโจมตี" if aiming else "ป้องกันค่าย"
	g.body.rotation.y = atan2(-axis.x,-axis.y)
	w.combat_pose(g.body,true,dt)
	if g.fire>0: return true
	g.fire = (1.95 if aiming else 1.38)*w.instincts.cadence(g.bio)
	w.blast(g.body,target,true,true)
	if aiming:
		var shot=w.instincts.shot(w,1,closest,g,true)
		if ally!=null: w.harm_survivor(ally,maxi(1,shot-10+w.instincts.bite(w,ally)))
		elif w.driving: w.fleet.damage(w,7)
		elif w.grace<=0.:
			w.searching = null
			var damage=maxi(1,shot-10+w.instincts.bite(w))
			w.hp -= damage
			w.recovery_team.wound(w,null,damage)
			w.grace = .72
			if w.hp<=0 and not w.succession.pass_on(w): w.result = "SIGNAL LOST"
	else:
		enemy.hp -= w.instincts.shot(w,1,closest,g)
		enemy.stagger = .17
		if enemy.hp<=0:
			w.collapse(enemy.body,axis)
			w.enemies.erase(enemy)
	return true

func drive(w,f,g,dt):
	var car = w.fleet.parked[f.car]
	var goal = f.end if g.stage==2 else f.start
	var was = car.p
	var delta = goal-car.p
	var dy = signf(delta.y)*minf(absf(delta.y),dt*6.25)
	var steps = maxi(1,ceili(absf(dy)/.14))
	g.task = ROUTE[g.stage]
	for i in steps:
		var next = car.p+Vector2(0,dy/steps)
		if w.vehicle_gap(w.player,next,PI)<w.RADIUS or not w.truck_clear(next,PI,true,true,f.car):
			g.task = "รอให้ทางโล่ง"
			break
		car.p = next
		car.node.position = w.pos(next)
		g.p = next
	for axle in car.node.get_children(): axle.rotation.x -= (car.p.y-was.y)/.319
	if absf(goal.y-car.p.y)<.02:
		var exit = car.p+Vector2(signf(f.base.x-car.p.x)*1.49,0)
		if w.floor_clear(exit) and not w.occupied_by_actor(exit,g.body):
			g.p = exit
			g.body.position = w.pos(exit)
			g.body.visible = true
			g.in_car = false
			g.stage += 1
			g.repath = 0.
			g.timer = 0.
	var dirty = car.get("cell",Vector2.INF)!=car.p.round() or not g.in_car
	car.cell = car.p.round()
	return dirty

func courier(w,f,g,dt):
	var car = w.fleet.parked[f.car]
	g.task = ROUTE[g.stage]
	match g.stage:
		0:
			g.timer -= dt
			if g.timer<=0 and f.state not in ["fight","demand"]:
				g.stage = 1
				g.repath = 0.
		1,4:
			var step = car.p+Vector2(signf(f.base.x-car.p.x)*1.49,0)
			if walk(w,g,step,dt,3.3,.36) and w.vehicle_gap(g.p,car.p,car.yaw)<1.:
				g.in_car = true
				g.body.visible = false
				g.stage += 1
				g.p = car.p
				g.repath = 0.
		3:
			if g.loot in w.journal.points: g.loot = null
			if g.loot==null:
				for pt in w.cache_rooms.get(f.shop,[]):
					if pt in w.journal.points: continue
					if not w.caches.has(pt) or w.caches[pt].items.is_empty() or w.caches[pt].seen: continue
					var dest = approach(w,pt)
					if dest==null: continue
					g.loot = pt
					break
				if g.loot==null:
					g.stage = 4
					return
			var dest = approach(w,g.loot)
			if dest==null or not w.caches.has(g.loot) or w.caches[g.loot].seen:
				g.loot = null
				return
			if walk(w,g,dest,dt,3.61,.27):
				var dir = g.p.direction_to(g.loot)
				g.body.rotation.y = atan2(-dir.x,-dir.y)
				g.timer += dt
				w.bend_arm(g.body,1,Vector3(.29,1.12,-.27),Vector3(.14,1.01,-.48+.13*sin(g.timer*7.)))
				if g.timer>2.5 and w.searching!=g.loot:
					var c = w.caches[g.loot]
					if not c.items.is_empty():
						var key = c.items.keys()[0]
						c.items[key] -= 1
						if c.items[key]<=0: c.items.erase(key)
						c.seen = true
						w.open_drawer(g.loot)
						g.cargo = 1
					g.stage = 4
					g.loot = null
					g.repath = 0.
		6:
			if walk(w,g,g.home,dt,3.3,.32):
				f.goods += g.cargo
				g.timer = 48. if g.cargo==0 else 20.
				g.cargo = 0
				g.stage = 0

func approach(w,p):
	for step in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]:
		var q = p+step
		if w.floor_clear(q) and w.room_at(q)==w.room_at(p): return q
	return null

func options(w,f):
	var info = "คุยกับคนถัดไป" if w.near_people().size()>1 else "ขอฟังเรื่องของค่าย"
	var rescue = w.rescue.from_camp(w,f)
	var trade = "แลก 1 อะไหล่เป็นอาหาร" if not w.rescue.post(f) else "แลก 1 อะไหล่ • สูงสุด 2 มื้อ"
	return ["ส่งชุดยา 1 ชุด" if f.state=="sos" else "จ่ายอาหาร 2 มื้อ" if f.state in ["demand","fight"] else "เสนออาหาร 1 มื้อ",info,trade,"ชี้ทางไปร้านในพื้นที่","ปฏิเสธคำขู่" if f.state=="demand" else rescue if rescue!="" else "ถามเรื่องเสบียง","ออกจากบทสนทนา"]

func greeting(w,g):
	var f = groups[g.faction]
	w.journey.line = {"fight":"วางอาหารสองมื้อไว้แล้วเราจะหยุดยิง หรือถอยกลับไป","demand":"ทิ้งอาหารไว้สองมื้อ แล้วเราจะเปิดทางให้","sos":"คนของเราถูกกัด มีชุดยาติดตัวบ้างไหม?","ally":"ดีใจที่เห็นคุณกลับมา ยังต้องการอะไรอีกไหม?"}.get(f.state,VOICES[g.faction])
	w.journey.topic = f.name+"  •  เสบียงในค่าย %d หน่วย"%f.goods

func answer(w,g,i):
	var f = groups[g.faction]
	var j = w.journey
	if i==5: j.close(w)
	elif i==0:
		var aid = f.state=="sos"
		var cost = 2 if f.state in ["demand","fight"] else 1
		if (w.kits if aid else w.meals)<cost:
			j.line = "ดูเหมือนคุณจะมีของไม่พอ"
			j.topic = "ลองค้นตู้ในอาคารแล้วกลับมาใหม่"
		else:
			if aid:
				w.kits -= 1
				w.parts += 2
				f.state = "ally"
				j.line = "คุณช่วยเราไว้ รับอะไหล่สองชิ้นนี้ไปเถอะ"
			else:
				w.meals -= cost
				f.goods += cost
				stand_down(f)
				f.state = "ally" if cost==1 else "truce"
				j.line = "ตกลง เราจะให้คุณผ่าน"
			w.ops.plan.reputation[f.id]=mini(100,w.ops.plan.reputation[f.id]+(30 if aid else 15))
			j.topic = "เปิดการแลกเปลี่ยนกับ "+f.name
	elif i==1:
		var nearby = w.near_people()
		if nearby.size()>1:
			j.open(w,nearby[(nearby.find(g)+1)%nearby.size()])
			return
		j.line = VOICES[g.faction]
		j.topic = "รถของเราใช้ถนนหน้าค่ายขนของจากร้านกลับมาทุกวัน"
	elif i==2:
		if f.state not in ["ally","truce"]: j.line = "ช่วยเราเสียก่อน แล้วค่อยมาคุยเรื่องแลกของ"
		elif w.parts<1 or f.goods<1: j.line = "อะไหล่ของคุณหรือเสบียงของเราหมดแล้ว"
		else:
			w.parts -= 1
			var amount = mini(2,f.goods) if w.rescue.post(f) or w.ops.plan.lead==4 else 1
			w.meals += amount
			f.goods -= amount
			w.ops.plan.reputation[f.id]=mini(100,w.ops.plan.reputation[f.id]+10)
			j.line = "รับไปเลย อาหาร %d มื้อ"%amount
		j.topic = "อะไหล่ %d  •  อาหาร %d  •  เสบียงค่าย %d"%[w.parts,w.meals,f.goods]
	elif i==3:
		w.city.target = f.shop
		j.line = "ฉันทำเครื่องหมายให้แล้ว ตามลูกศรไปได้เลย"
		j.topic = w.city.title(f.shop)
	elif i==4:
		if w.rescue.from_camp(w,f)!="":
			w.rescue.reply(w,f)
		elif f.state=="demand":
			arm(f)
			f.rest=0.
			j.close(w)
			watch(w,f,0.)
		else:
			j.line = f.members[1].task if f.members[1].hp>0 else "คนขับของเราไม่กลับมาแล้ว"
			j.topic = "เสบียงคงเหลือ %d หน่วย"%f.goods
	if w.auto_save: w.checkpoint()
	w.hud.queue_redraw()

func place_button(w,i):
	var p = w.hud.size*.5
	return Rect2(p+Vector2(365,-289+i*58),Vector2(246,49))

func map_panel(w,mid):
	w.hud.draw_rect(Rect2(mid+Vector2(348,-332),Vector2(287,661)),Color("0c1d24"))
	w.label_at(mid+Vector2(368,-304),"ปักหมุดสถานที่",20,Color("f5d098"))
	for i in 4:
		w.chip(place_button(w,i),w.city.KINDS[8+i])
	w.label_at(mid+Vector2(368,-16),"ค่ายอื่นบนเกาะ",20,Color("f5d098"))
	for f in groups:
		if f.base not in w.outskirts.discovered: continue
		var r = place_button(w,5+f.id)
		var tag = {"quiet":"ยังไม่รู้จัก","ally":"พันธมิตร","truce":"พักรบ","demand":"เรียกค่าผ่านทาง","sos":"ขอชุดยา","fight":"ศัตรู","fallen":"ร้าง"}[f.state]
		if w.rescue.available(f): tag = "มีภารกิจ"
		elif w.rescue.post(f): tag = "พันธมิตร • แลกอาหาร"
		w.hud.draw_rect(r,Color("19323b"))
		var tint = Color("ff806e") if f.state in ["fight","demand"] else Color(w.city.avenues.COLORS[f.id])
		w.hud.draw_rect(Rect2(r.position,Vector2(4,49)),tint)
		w.label_at(r.position+Vector2(14,21),str(f.id+1)+"   "+f.name,18,Color.WHITE)
		w.label_at(r.position+Vector2(14,42),tag+"  •  %d ม."%roundi(w.city.surface(w.player).distance_to(f.base)),15,tint)
		var at = mid+f.base*w.frontier.SCALE
		w.hud.draw_arc(at,9.,0.,TAU,24,tint,2.,true)
		w.label_at(at+Vector2(-4,5),str(f.id+1),14,Color.WHITE)
	w.label_at(mid+Vector2(365,274),"แตะหมุดซ้ำเพื่อเปลี่ยนสาขา",16,Color("b4dbcd"))
	w.label_at(mid+Vector2(365,302),"แตะอาคารเดิมเพื่อล้างหมุด",16,Color("b4dbcd"))

func select_marker(w,pt):
	for i in range(9):
		if i==4 or not place_button(w,i).has_point(pt): continue
		var sites = []
		if i<4:
			for site in w.city.avenues.additions:
				if w.city.buildings[site].kind==8+i: sites.append(site)
			sites.sort_custom(func(a,b):return w.city.surface(w.player).distance_to(a)<w.city.surface(w.player).distance_to(b))
		else: return true
		var next = sites.find(w.city.target)+1
		w.city.target = sites[next] if next<sites.size() else null
		w.notice = "ยกเลิกหมุด" if w.city.target==null else "ปักหมุด • "+w.city.title(w.city.target)
		w.notice_time = 2.2
		return true
	return false

# Follow the full tile to its centre before turning around a counter.
# Cutting the corner of a one metre doorway leaves no room for shoulders.
func walk(w,g,goal,dt,speed,stop):
	if g.p.distance_to(goal)<stop: return true
	if not w.relief.assigned(g) and g.p.distance_to(goal)>1. and g.get("stuck",0.)>1.:
		for offset in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var cell = g.p.round()+offset
			var door = w.openings.entries.get(cell)
			if door!=null and not door.window and not door.open and cell.distance_to(goal)<g.p.distance_to(goal):
				w.openings.flip(w,door)
				break
		g.stuck = 0.
	g.repath -= dt
	if g.repath<=0 or g.p.distance_to(g.next)<.035:
		if g.p.distance_to(goal)<1.08 and w.clear_line(g.p,goal):
			g.next = goal
		else:
			var src = w.safe_tile(g.p)
			var dst = w.safe_tile(goal)
			var mode = w.nav.diagonal_mode
			w.nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
			var path = w.route_around(src,dst)
			w.nav.diagonal_mode = mode
			if path.size()>1:
				g.next = src if src.distance_to(g.p)>.205 else path[1]
			else: g.next = g.p
		g.repath = .62
	var step = g.next-g.p
	var previous = g.p
	w.move_member(g,step.limit_length(speed*dt))
	g.stuck = g.get("stuck",0.)+dt if previous.distance_to(g.p)<.005 else 0.
	g.body.position = w.pos(g.p)
	if step.length()>.01: g.body.rotation.y = atan2(-step.x,-step.y)
	w.stride(g.body,dt,.82 if step.length()>.01 else 0.)
	return false
