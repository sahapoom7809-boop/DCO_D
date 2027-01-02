extends RefCounted

const SCALE=.90
const MASTS=[Vector2(4,-265),Vector2(266,4),Vector2(-4,264),Vector2(-268,-4)]
var surveyed=[]
var details=false

func more(w):
	return Rect2(w.hud.size*.5+Vector2(-614,48),Vector2(264,48))

var climb=-1
var step=0.
var start=Vector2.ZERO
var stance=1
var pedal=0
var finger=-1
var panels={}
var lamps=[]
var damage={}

func build(w):
	# Service roads approach from the end of existing streets.
	for i in 4:
		var end=MASTS[i]
		var entry=w.city.HUBS[i]+[Vector2(0,-30),Vector2(40,10),Vector2(0,30),Vector2(-40,-10)][i]
		var approach=end.normalized()
		w.make_road([entry,entry.lerp(end,.6),end-approach*5.],false)
		w.grid.set_point_solid(Vector2i(end))
		for x in [-.42,.42]:
			for z in [-.36,.36]:
				w.prop(w.pos(end+Vector2(x,z),4.),Vector3(.09,8.,.09),"556368")
			for j in 7:
				w.prop(w.pos(end+Vector2(x,0),.55+j),Vector3(.05,.06,1.22),"b3b6ae",Vector3(.96*(-1 if j%2 else 1),0,0))
		for j in 23: w.prop(w.pos(end+Vector2(0,.37),.3+j*.3),Vector3(.88,.057,.084),"d9a345")
		w.prop(w.pos(end,7.),Vector3(2.4,.14,2.1),"485559")
		w.prop(w.pos(end,8.05),Vector3(.3,.42,.3),"ff523e")
		for side in [-1,1]: w.prop(w.pos(end+Vector2(side*.61,0),7.65),Vector3(.34,1.15,.18),"ecdfc3")
	for site in w.SITES:
		for off in [Vector2.ZERO,Vector2(-5,-4),Vector2(5,-4),Vector2(0,w.forts[site].r-2)]:
			var light=OmniLight3D.new()
			w.add_child(light)
			light.position=w.pos(site+off,4.1)
			light.light_color=Color("ffe5b3")
			light.omni_range=12.
			light.omni_attenuation=.68
			light.visible=false
			lamps.append([site,light])
	if w.SITES[3]==Vector2(116,115):
		w.make_road([w.gate(w.SITES[1])+Vector2.DOWN,Vector2(5,-126),Vector2(16,-116),w.TOWNS[1]],false)
		w.make_road([w.gate(w.SITES[2])+Vector2.DOWN,Vector2(144,-42),Vector2(128,-38),w.TOWNS[2]],false)
		w.make_road([w.gate(w.SITES[5])+Vector2.DOWN,Vector2(-149,61),Vector2(-132,60),Vector2(-119,45),w.TOWNS[5]],false)

func illuminate(w,day):
	if w.camp!=w.HOME:
		var near=1.-smoothstep(w.forts[w.camp].r+4.,w.forts[w.camp].r+12.,w.player.distance_to(w.camp))
		w.camera.environment.ambient_light_energy+=near*(1.-day)*.52
	for row in lamps:
		var on=row[0]==w.camp and day<.96 and w.player.distance_squared_to(row[0])<2304.
		row[1].visible=on
		if on: row[1].light_energy=(4.1 if w.ops.powered() else 3.1)*(1.-day)

func known(w,p):
	if w.city.surface(w.player).distance_squared_to(p)<33.*33.: return true
	if p.length()<76.: return w.relay_online
	var quadrant=posmod(roundi((p.angle()+PI*.5)/(PI*.5)),4)
	return quadrant in surveyed

func near(w):
	if w.driving: return -1
	for i in 4:
		if i not in surveyed and w.player.distance_to(MASTS[i])<2.3: return i
	return -1

func climb_button(w):
	return Rect2(w.hud.size*.5+Vector2(-152,84),Vector2(304,60))

func control(w,i):
	if w.driving: return Rect2(w.hud.size.x-268+123*i,w.hud.size.y-190,115,127)
	return Rect2(20+86*i,384,81,55)

func release():
	pedal=0
	finger=-1

var push_delay=0.

func push_button(w):
	return Rect2(w.hud.size.x-179,408,155,55)

func push_back(w):
	if push_delay>0. or w.driving or w.searching!=null or climb>=0: return
	if w.energy<15.:
		w.notice="ต้องใช้กำลัง 15"
		w.notice_time=1.6
		return
	var affected=0
	for e in w.enemies:
		if e.hp<=0 or e.has("over") or e.p.distance_to(w.player)>2.35 or not w.clear_line(w.player,e.p): continue
		var giant=e.get("variant",0)==5
		var amount=.42 if giant else 1.65
		e.p=w.move_actor(e.p,w.player.direction_to(e.p)*amount,e.body)
		e.body.position=w.pos(e.p)
		e.stagger=.32 if giant else .89
		e.delay=0.
		affected+=1
	if affected>0:
		w.energy-=15.
		push_delay=4.
		w.senses.noise(w,w.player,6.)
		w.notice="ผลักซอมบี้ %d ตัว"%affected
	else: w.notice="ต้องอยู่ใกล้ซอมบี้ในระยะ 2.35 ม."
	w.notice_time=1.4

func input(w,e):
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if not tap: return false
	if climb>=0:
		climb=-1
		w.hero.position=w.pos(w.player)
		return true
	if not w.driving and push_button(w).has_point(e.position):
		push_back(w)
		return true
	if near(w)>=0 and climb_button(w).has_point(e.position):
		climb=near(w)
		step=0.
		start=w.player
		w.fingers.clear()
		w.shooting=false
		return true
	for i in (2 if w.driving else 3):
		if not control(w,i).has_point(e.position): continue
		if w.driving:
			pedal=i*2-1
			finger=e.index if e is InputEventScreenTouch else -2
		else: stance=i
		w.hud.queue_redraw()
		return true
	return false

func draw(w):
	if w.map_open or w.pack or w.opened!=null or w.managing or w.team_open: return
	for i in (2 if w.driving else 3):
		var r=control(w,i)
		w.chip(r,["เบรก/ถอย","เร่ง"][i] if w.driving else ["เดิน","วิ่ง","ย่อ"][i])
		if (pedal==i*2-1 if w.driving else i==stance): w.hud.draw_rect(r,Color("ffcf80"),false,3)
	if not w.driving and climb<0:
		w.traverse.draw(w)
		w.chip(push_button(w),"ผลักฝูง  %d"%ceili(push_delay) if push_delay>0 else "ผลักฝูง  •  15")
	var id=near(w)
	if id>=0: w.chip(climb_button(w),"ปีนเสาเพื่อเปิดแผนที่" if climb<0 else "สำรวจพื้นที่  %d%%"%int(step*25))

func climbing(w,dt,walk):
	if climb<0: return false
	if walk.length()>.12 or w.grace>0 or w.shooting or near(w)!=climb:
		climb=-1
		w.hero.position=w.pos(w.player)
		return false
	step+=dt
	var t=smoothstep(0.,1.7,minf(step,4.-step))
	var p=start.lerp(MASTS[climb]+Vector2.DOWN*.74,t)
	w.hero.position=w.pos(p)
	w.hero.rotation.y=0.
	w.camera.position.y+=7.1*t
	w.stride(w.hero,dt,.84)
	w.hero.position.y=7.1*t
	for j in 2:
		var side=j*2-1
		w.loadout.grip(w,w.hero,j,Vector3(side*.29,1.54+side*.25*sin(step*13.),-.36))
	if step>=4.:
		surveyed.append(climb)
		climb=-1
		w.notice="บันทึกแผนที่เขตนี้แล้ว"
		w.notice_time=3.
		if w.auto_save: w.checkpoint()
	return true

func roam(w,e,dt):
	if e.mode!="idle" or e.p.distance_squared_to(w.player)>900.: return
	e.roam_time=e.get("roam_time",0.)-dt
	if e.roam_time<=0:
		e.roam_time=randf_range(1.9,5.1)
		e.roam=Vector2.from_angle(randf()*TAU) if randf()>.15 else Vector2.ZERO
	var old=e.p
	if e.roam!=Vector2.ZERO:
		e.p=w.move_actor(e.p,e.roam*dt*(.51+.11*e.strain),e.body)
		if old==e.p: e.roam_time=0.
		e.body.rotation.y=lerp_angle(e.body.rotation.y,atan2(-e.roam.x,-e.roam.y),minf(1.,dt*4.))
		e.body.position=w.pos(e.p)
	w.infected.advance(w,e,dt,old.distance_to(e.p),false)

func wall(w,site,pt,turn,h,color):
	var node=Node3D.new()
	w.add_child(node)
	node.position=w.pos(pt)
	node.rotation=turn
	w.block(node,Vector3(0,h*.49,0),Vector3(3.,h,.22),color)
	for y in [.18,h-.16]:
		w.block(node,Vector3(0,y,0),Vector3(3.,.17,.33),"433e34")
	for x in [-1.42,-.51,.51,1.42]:
		w.block(node,Vector3(x,h*.51,0),Vector3(.09,h*1.04,.29),"635345")
	panels[pt]={"site":site,"node":node}

func reinforce(w,p):
	var n=panels[p].node
	var level=mini(3,w.defense.tier(panels[p].site))
	for i in range(n.get_meta("braced",0),level):
		w.block(n,Vector3(0,.47+i*.45,0),Vector3(3.02,.155,.36),"73838a")
	n.set_meta("braced",level)

func sync(w,p):
	var v=damage.get(p,0.)
	var n=panels[p].node
	n.scale.y=maxf(.05,1.-v/170.)
	n.visible=v<130.
	w.blocked_paths.clear()
	for x in [-1,0,1]:
		var cell=Vector2i(p)+Vector2i(x,0)
		w.grid.set_point_solid(cell,n.visible)
		if w.nav.region.has_point(cell): w.nav.set_point_solid(cell,n.visible)

func restore(w,data):
	surveyed=data.get("masts",[])
	damage=data.get("walls",{})
	for pt in damage:
		if pt in panels: sync(w,pt)

func damaged(site):
	for p in panels:
		if panels[p].site==site and damage.has(p): return true
	return false

func mend(w,site):
	for p in panels:
		if panels[p].site==site and damage.has(p):
			damage.erase(p)
			sync(w,p)

func siege(w,e,dt):
	if w.camp==w.HOME or e.p.distance_squared_to(w.camp)>625.: return false
	var gate=w.gate(w.camp)
	var door=w.openings.entries.get(gate)
	if door==null or door.open or e.p.y<gate.y-1.1: return false
	var target=gate
	for p in panels:
		if panels[p].site!=w.camp: continue
		if absf(e.p.x-p.x)<1.9:
			target=p
			break
	var offset=e.p-target
	if offset.length()>6. or absf(offset.x)>2.5: return false
	var broken=damage.get(target,0.)>=130.
	if not broken and e.p.y<gate.y+.48: return false
	var aim=target+Vector2(0,-1.4 if broken else 1.)
	if offset.y>1.32 or broken or absf(offset.x)>1.32:
		var dir=e.p.direction_to(aim)
		var prev=e.p
		e.p=w.move_actor(e.p,dir*dt*1.36,e.body)
		e.body.position=w.pos(e.p)
		e.body.rotation.y=atan2(-dir.x,-dir.y)
		w.infected.advance(w,e,dt,prev.distance_to(e.p),false)
		if broken:
			e.memory=5.
			e.last=target+Vector2(0,-3.)
			e.mode="search"
		return true
	e.body.rotation.y=0.
	w.infected.advance(w,e,dt,0.,true)
	e.bash=e.get("bash",.35)-dt
	if e.bash<=0.:
		e.bash=.55 if e.get("variant",0) in [5,7] else 1.12
		w.mixer.play(w,"pound",target,-4.,16.,.78,2)
		if target==gate: w.defense.damage(w,9.)
		else:
			var wire=w.defense.wire
			var index=wire.nearest(w,w.camp,target,1.)
			var armor=.5 if index>=0 and w.defense.spikes[w.camp]==4 else 1.
			damage[target]=minf(130.,damage.get(target,0.)+armor*1300./w.defense.wall_max(w.camp))
			sync(w,target)
			if damage[target]>=130.:
				w.notice="กำแพงแตก! ซ่อมพร้อมประตูที่โต๊ะฐาน"
				w.notice_time=4.
				if w.auto_save: w.checkpoint()
	return true

# Ordinary zombies that reach a fence can also attack it between raids.
func assault(w,e,dt,contact):
	if w.camp==w.HOME or e.p.distance_squared_to(w.camp)>625.: return false
	if w.homestead.inside(w,w.camp,e.p): return false
	var raid=e in w.defense.horde
	if not raid and contact!=null and not w.homestead.inside(w,w.camp,contact[0]): return false
	if not raid and not w.homestead.near_wall(w,e.p,3.25): return false
	if siege(w,e,dt): return true
	if not w.homestead.near_wall(w,e.p,3.25): return false
	e.probe83=e.get("probe83",0.)-dt
	if e.probe83>0.: return false
	e.probe83=1.
	var side=w.homestead.sector(e.p-w.camp)
	var axis=[Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT][side]
	var pair=w.daily.crossing(w,axis,roundi((e.p-w.camp).dot(axis.orthogonal())))
	if pair.is_empty() or pair[0].distance_to(e.p)>5.5: return false
	var mid=pair[0].lerp(pair[1],.5)
	if mid in w.openings.entries and w.openings.entries[mid].open: return false
	e.cross=pair
	e.climbing=0.
	return w.daily.attack(w,e,dt)
