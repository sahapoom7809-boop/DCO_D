extends RefCounted

# Static remains have no collision, equipment, AI or light nodes.
# A wounded member uses a separate temporary pose until recovery.
const LIMIT=96
var rows=[]
var poses=[]
var wounded={}
var interval=0.

func valid(records):
	if not records is Array or records.size()>LIMIT: return false
	for r in records:
		if not r is Array or r.size() not in [5,8]: return false
		if r.size()==8 and (not r[5] is float or not is_finite(r[5]) or not r[6] is bool or not r[7] is bool): return false
		if not r[0] is Vector2 or not r[0].is_finite() or r[0].abs().x>370 or r[0].abs().y>370: return false
		if not r[1] is float or not is_finite(r[1]) or not r[2] is bool or not r[3] is String or not Color.html_is_valid(r[3]): return false
		if not r[4] is int or r[4] not in range(24): return false
	return true

func restore(w,records):
	if valid(records):
		rows=records.duplicate(true)
		poses.resize(rows.size())
	tick(w,1.)

func limb(w,n,a,b,r,c):
	var bone=w.oval(n,(a+b)*.5,Vector3(r,r,a.distance_to(b)+.074),c)
	bone.rotation.y=atan2(b.x-a.x,b.z-a.z)

func model(w,r,injured=false):
	var n=Node3D.new()
	w.add_child(n)
	n.position=w.pos(r[0],.082)
	n.rotation.y=r[1]
	var cloth=r[3]
	var skin=w.tailor.cast.SKIN[r[4]] if r[2] else "848568"
	var pants="364653" if r[2] else "484337"
	var s=sin(r[1]*13.)
	w.oval(n,Vector3(0,.012,0),Vector3(.68,.019,1.68),"282623")
	if not injured:
		w.oval(n,Vector3(.12*s,.022,-.35),Vector3(.62,.015,.84),"612e28" if r[2] else "512b22")
	w.oval(n,Vector3(0,.14,-.24),Vector3(.52,.30,.68),cloth)
	w.oval(n,Vector3(0,.12,.07),Vector3(.42,.255,.33),pants)
	w.block(n,Vector3(0,.244,.017),Vector3(.31,.042,.07),"463b30")
	w.block(n,Vector3(0,.269,.017),Vector3(.08,.019,.059),"ae9965")
	w.oval(n,Vector3(.025*s,.15,-.675),Vector3(.287,.27,.34),skin)
	w.oval(n,Vector3(.025*s,.156,-.767),Vector3(.291,.28,.22),"302820" if r[2] else "51513e")
	for side in [-1,1]:
		var hip=Vector3(.096*side,.109,.13)
		var knee=Vector3(side*(.155+.074*side*s),.094,.49)
		var heel=Vector3(side*(.192-.075*side*s),.085,.85)
		limb(w,n,hip,knee,.19,pants)
		limb(w,n,knee,heel,.155,pants)
		w.oval(n,heel+Vector3(.04*side,.015,.05),Vector3(.17,.19,.24),"292724")
		var shoulder=Vector3(side*.173,.135,-.443)
		var elbow=Vector3(side*.397,.098,-.29+side*s*.16)
		var hand=Vector3(side*(.53+.11*s),.075,-.18+.29*side*s)
		if injured: hand=Vector3(.066*side,.291,-.23)
		limb(w,n,shoulder,elbow,.15,cloth)
		limb(w,n,elbow,hand,.116,skin)
		w.oval(n,hand,Vector3(.12,.091,.15),skin)
	for o in n.get_children(): o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func leave(w,point,angle,bio=null,coat="745044"):
	var human=bio!=null
	if rows.size()>=LIMIT:
		var old=poses.pop_front()
		if is_instance_valid(old): old.queue_free()
		rows.pop_front()
	var r=[point,float(angle),human,bio.coat if human else coat,bio.face if human else 0]
	r.append_array([w.outbreak.elapsed,human and w.recovery_team.infected(bio),false])
	rows.append(r)
	poses.append(model(w,r) if point.distance_squared_to(w.player)<900. else null)

func fallen(w,g):
	if g.get("fallen",false): return
	g.fallen=true
	g.body.visible=false
	leave(w,g.p,g.body.rotation.y,g.bio)

func remove_patient(g):
	if wounded.has(g.id):
		wounded[g.id].queue_free()
		wounded.erase(g.id)

func patient(w,g):
	var n=model(w,[g.p,0.,true,g.bio.coat,g.bio.face],true)
	if not w.recovery_team.coma(g): return n
	n.position.y=.6
	w.block(n,Vector3(0,-.06,0),Vector3(.97,.13,1.99),"a2beaf")
	w.block(n,Vector3(0,-.15,0),Vector3(1.,.08,2.),"404953")
	w.oval(n,Vector3(0,.015,-.68),Vector3(.77,.13,.46),"ede2cb")
	for x in [-.41,.41]:
		for z in [-.86,.86]: w.block(n,Vector3(x,-.34,z),Vector3(.05,.52,.05),"414744")
	w.block(n,Vector3(0,.23,.51),Vector3(.84,.11,.85),"577e79")
	return n

func tick(w,dt):
	interval-=dt
	if interval>0.: return
	interval=.36
	for i in rows.size():
		var d=w.player.distance_squared_to(rows[i][0])
		if d<900. and poses[i]==null: poses[i]=model(w,rows[i])
		elif d>1600. and poses[i]!=null:
			poses[i].queue_free()
			poses[i]=null
	for g in w.guards:
		if g.hp<=0 and g.order!="retired" and not g.get("fallen",false) and not g.in_car:
			if not wounded.has(g.id): wounded[g.id]=patient(w,g)
		elif wounded.has(g.id):
			wounded[g.id].queue_free()
			wounded.erase(g.id)
