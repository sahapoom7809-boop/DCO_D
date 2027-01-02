extends RefCounted

const TYPES=["","นักวิ่ง","เกราะเหล็ก","ปากหวีด","ถุงพิษ","ยักษ์","นักล่าราตรี","ตัวทุบ"]
const COLORS=["","ff832f","627995","ffcc46","b1db54","b43f34","8cc6e7","e3a25e"]
var countdown=105.
var elapsed=0.
var pulse=0.
var salvage=0.

func risk(w,p):
	var q=w.city.surface(p)
	if w.city.within(q,0) or w.city.within(q,2): return 2
	for site in w.tenure.nests:
		if site.distance_squared_to(q)<625.: return 2
	if w.city.within(q,1) or w.city.within(q,3) or q.length()<34: return 1
	for island in w.crossings.ISLES:
		if q.distance_to(island)<38.: return 1
	return 0

func roll(w,p):
	var day=w.defense.day
	if day<=2: return 0
	var danger=risk(w,p)
	var age=day-3+danger*2
	var chance=minf(.48,.04+.018*age+.036*danger)
	if w.night(): chance=minf(.56,chance+.06)
	if randf()>=chance: return 0
	if day>=4 and w.night() and randf()<.28: return 6
	if day>=5 and randf()<.2: return 7
	var limit=1 if age<2 else 2 if age<4 else 3 if age<6 else 4 if age<9 else 5
	return randi_range(1,limit)

func assign(w,e,k):
	e.variant=k
	e.body.set_meta("variant",k)
	e.alarm=0.
	if k==0: return
	e.hp=[2,2,6,3,3,10,3,7][k]
	var coat=e.body.get_node("Coat")
	var head=e.body.get_node("Head")
	var c=COLORS[k]
	if k==1:
		for side in [-1,1]: w.block(coat,Vector3(.18*side,1.29,0),Vector3(.07,.43,.37),c)
	elif k==2:
		w.oval(head,Vector3(0,.084,0),Vector3(.428,.301,.457),c)
		w.block(coat,Vector3(0,1.245,0),Vector3(.62,.48,.42),c)
	elif k==3:
		w.oval(head,Vector3(0,-.11,-.16),Vector3(.32,.25,.21),c)
	elif k==4:
		for i in 5: w.oval(coat,Vector3(.22*cos(i*1.26),1.28+.19*sin(i*1.26),.19),Vector3(.36,.37,.34),c)
	elif k==6:
		for side in [-1,1]:
			w.oval(head,Vector3(.049*side,.01,-.115),Vector3(.057,.028,.039),c)
			w.block(coat,Vector3(.12*side,1.31,.165),Vector3(.041,.26,.044),c)
	elif k==7:
		for side in [-1,1]:
			w.oval(coat,Vector3(.25*side,1.315,-.04),Vector3(.27,.34,.36),"655346")
			w.oval(coat,Vector3(.25*side,1.35,-.045),Vector3(.277,.21,.369),c)
			for j in 3:
				w.oval(coat,Vector3(.25*side,1.30+.045*j,-.223),Vector3(.034,.034,.028),"282e31")
		w.oval(head,Vector3(0,.09,0),Vector3(.38,.23,.39),"635446")
		w.oval(head,Vector3(0,.057,-.035),Vector3(.39,.046,.454),c)
	else:
		e.body.scale*=1.29
		for side in [-1,1]: w.oval(coat,Vector3(.29*side,1.36,0),Vector3(.42,.39,.44),c)

func speed(w,e):
	return speed_free(w,e)*(.54 if e.get("wire_slow",0.)>0. else 1.)

func speed_free(w,e):
	if e.get("variant",0)==6 and w.night() and e.get("burst76",0.)>0.: return 2.35
	return [1.,1.64,.75,.94,.85,.83,.91,.81][e.get("variant",0)]*(1.1 if w.night() else 1.)*(1.+minf(.55,(w.defense.day-1)*.028))

func react(w,e,contact,dt):
	if e.get("variant",0)==6:
		e.alarm=maxf(0.,e.alarm-dt)
		e.burst76=maxf(0.,e.get("burst76",0.)-dt)
		if w.night() and contact!=null and contact[2] and e.alarm<=0. and e.p.distance_to(contact[0])>1.5:
			e.alarm=5.
			e.burst76=1.35
			w.mixer.play(w,"snarl1",e.p,-3.,18.,1.25,3)
		return
	if e.get("variant",0)!=3: return
	e.alarm=maxf(0.,e.alarm-dt)
	if contact==null or not contact[2] or e.alarm>0: return
	e.alarm=15.
	w.senses.noise(w,e.p,36.)
	w.mixer.play(w,"snarl1",e.p,-2.,30.,1.34,3)
	if w.player.distance_to(e.p)<24.:
		w.notice="ปากหวีดเรียกฝูง! รีบเปลี่ยนเส้นทาง"
		w.notice_time=3.

func cloud(w,p):
	w.senses.noise(w,p,19.)
	for i in 9:
		var orb=w.oval(w,w.pos(p,.65),Vector3(.54,.53,.56),"92ad52")
		var tween=w.create_tween().set_parallel()
		tween.tween_property(orb,"position",w.pos(p+Vector2.from_angle(i*TAU/9)*2.8,.25),.48)
		tween.tween_property(orb,"scale",Vector3.ZERO,.49)
		tween.chain().tween_callback(orb.queue_free)
	for g in w.guards+w.townsfolk.people:
		if not g.in_car and g.hp>0 and g.p.distance_to(p)<3. and w.clear_line(g.p,p): w.harm_survivor(g,mini(12,maxi(0,int(g.hp)-1)),1)
	if not w.driving and w.player.distance_to(p)<3. and w.clear_line(w.player,p):
		# Poison weakens everyone but cannot kill directly.
		var hit=mini(12,maxi(0,int(w.hp)-1))
		w.hp-=hit
		w.recovery_team.wound(w,null,hit,1)
		w.energy=maxf(0.,w.energy-25.)
		w.notice="สูดพิษ • เสียกำลังและเสี่ยงติดเชื้อ"
		w.notice_time=3.

var roaming=preload("res://roaming.gd").new()

func migration(w):
	roaming.create(w)

func tick(w,dt,stationary):
	roaming.tick(w,dt)
	countdown-=dt
	if countdown<=0:
		countdown=randf_range(90.,155.) if w.night() else randf_range(145.,215.)
		migration(w)
	if not stationary or w.driving: salvage=0.
	else: salvage+=dt
	pulse+=dt
	if pulse<.5: return
	elapsed+=pulse
	pulse=0.
	var a=w.aftermath
	for i in range(a.rows.size()-1,-1,-1):
		var r=a.rows[i]
		if r.size()==5: r.append_array([elapsed,false,false])
		var age=elapsed-r[5]
		if r[6] and age>=24. and r[0].distance_to(w.player)<39. and w.enemies.size()<100:
			var before=w.enemies.size()
			w.spawn(r[0])
			if w.enemies.size()==before: continue
			w.bonds.news(w,"ผู้ติดเชื้อที่เสียชีวิตลุกขึ้นมาอีกครั้ง")
		elif age<1800.:
			if r[7] and salvage>1.2 and w.player.distance_to(r[0])<1.9 and w.clear_line(w.player,r[0]):
				r[7]=false
				w.parts+=1
				salvage=0.
				w.notice="ค้นศพ • อะไหล่ +1"
				w.notice_time=2.
			continue
		if is_instance_valid(a.poses[i]): a.poses[i].queue_free()
		a.poses.remove_at(i)
		a.rows.remove_at(i)

func draw(w):
	for e in w.enemies:
		var k=e.get("variant",0)
		if k==0 or e.p.distance_squared_to(w.player)>169. or w.room_at(e.p)!=w.current_room or not w.clear_line(w.player,e.p): continue
		if w.camera.is_position_behind(w.pos(e.p,2.32)): continue
		var pt=w.camera.unproject_position(w.pos(e.p,2.85 if k==5 else 2.24))
		w.label_at(pt-Vector2(34,0),TYPES[k]+" "+str(e.hp),16,Color(COLORS[k]).lightened(.35))

# A runner can follow a recent sighting through an open window.
# Keep the collision point on the street until the landing is safe.
func vault(w,e,contact,dt):
	if e.get("variant",0)!=1: return false
	if not e.has("over"):
		if contact==null or absf(contact[0].y-e.p.y)<1.6: return false
		var dir=signf(contact[0].y-e.p.y)
		var pt=(e.p+Vector2(0,dir*1.1)).round()
		var window=w.openings.entries.get(pt)
		if window==null or not window.window or not window.open or window.t<.8: return false
		var dest=pt+Vector2(0,dir*1.11)
		if not w.floor_clear(dest) or w.occupied_by_actor(dest,e.body): return false
		e.over=[pt,dest,0.]
		e.body.rotation.y=PI if dir>0 else 0.
	var v=e.over
	v[2]=minf(1.,v[2]+dt*1.3)
	if not w.openings.entries[v[0]].open or not w.floor_clear(v[1]) or w.occupied_by_actor(v[1],e.body):
		e.body.position=w.pos(e.p)
		e.erase("over")
		return false
	w.infected.pose(w,e.body,dt,dt*2.,false)
	e.body.position=w.pos(e.p.lerp(v[1],smoothstep(0.,1.,v[2])),1.02*sin(v[2]*PI))
	if v[2]>=1.:
		e.p=v[1]
		e.delay=0.
		e.erase("over")
	return true
