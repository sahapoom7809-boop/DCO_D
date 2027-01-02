extends RefCounted

const NAMES=["ไม่มีแนวเสริม","ลวดหนาม","แผงหนาม","รั้วไฟฟ้า","เหล็กไฟฟ้า"]
const STRENGTH=[0,6,12,16,26]
var sections={}
var damage={}
var live={}

# Stable section IDs follow the saved fort polygon from one gatepost to the other.
# No segment is added across the open ends of the polyline.
func layout(w,site):
	var f=w.forts[site]
	var result=[]
	for i in range(1,f.outline.size()):
		var a=site+f.outline[i-1]
		var b=site+f.outline[i]
		var cells=ceili(a.distance_to(b))
		var run=[]
		for j in cells:
			var x=a.lerp(b,float(j)/cells)
			var y=a.lerp(b,float(j+1)/cells)
			var center=(x+y)*.5
			var gap=center.distance_to(f.rear)<1.34 or center.distance_to(w.gate(site))<1.4
			if not gap: run.append([x,y])
			if not run.is_empty() and (gap or run.size()==3 or j==cells-1):
				result.append([run.front()[0],run.back()[1]])
				run.clear()
	return result

func size_step(w,site):
	var meters=0.
	var line=w.forts[site].outline
	for i in range(1,line.size()): meters+=line[i-1].distance_to(line[i])
	return clampi(ceili((meters-70.)/12.),0,3)

func price(w,site,rank):
	return rank*2+size_step(w,site)

func minutes(w,site,rank):
	return 60*(1+rank+size_step(w,site))

func order(w):
	var site=w.camp
	var c=w.construction
	var rank=w.defense.spikes.get(site,0)+1
	if rank>4: c.report(w,"แนวเสริมระดับสูงสุดแล้ว")
	elif w.homestead.alarm: c.report(w,"รอให้ฐานปลอดภัย")
	elif not c.job.is_empty(): c.report(w,"รอให้งานก่อสร้างเสร็จก่อน")
	elif rank>1 and damaged(site): c.report(w,"ซ่อมแนวรั้วก่อนอัปเกรด")
	else: c.start(w,9,site,w.gate(site)+Vector2.UP*2.,price(w,site,rank),minutes(w,site,rank))

func build(w,site,rank,wear={}):
	for s in sections.get(site,[]):
		s.node.hide()
		s.node.queue_free()
	sections[site]=[]
	damage[site]=wear.duplicate()
	live.erase(site)
	w.defense.spikes[site]=rank
	for line in layout(w,site):
		var a=line[0]
		var b=line[1]
		var p=(a+b)*.5
		var length=a.distance_to(b)
		var node=Node3D.new()
		w.add_child(node)
		var normal=a.direction_to(b).orthogonal()
		if w.homestead.inside(w,site,p+normal*.12): normal=-normal
		node.position=w.pos(p+normal*.39)
		node.rotation.y=-a.direction_to(b).angle()
		var metal="465461" if rank>1 else "73533c"
		for side in [-1,1]:
			w.block(node,Vector3(side*(length*.5-.06),.68,0),Vector3(.07,1.36,.08),metal)
		for height in [.38,.79,1.19]:
			w.block(node,Vector3(0,height,0),Vector3(length,.04 if rank==1 else .085,.055),"989c96")
		var pins=ceili(length*2.)
		for i in pins:
			var x=length*((i+.5)/pins-.5)
			var thorn=w.block(node,Vector3(x,1.18,0),Vector3(.052,.37 if rank>1 else .24,.055),"b6b5a7")
			thorn.rotation.z=.6 if i%2 else -.6
			if rank>=2:
				var plate=w.block(node,Vector3(x,.67,0),Vector3(.08,1.43,.12),metal)
				plate.rotation.z=.12
		if rank==4:
			for height in [.33,.92]:
				w.block(node,Vector3(0,height,0),Vector3(length,.39,.14),"424b4d")
		var light=null
		if rank>=3: light=w.block(node,Vector3(0,1.31,0),Vector3(length,.052,.087),"46e6ef")
		sections[site].append({"a":a,"b":b,"node":node,"lamp":light})
	for i in damage[site].keys():
		if i>=sections[site].size(): damage[site].erase(i)
	refresh(w,site)

func save(w):
	var data={}
	for site in sections: data[site]=[w.defense.spikes[site],damage[site].duplicate()]
	return data

func refresh(w,site):
	if site not in sections: return
	var active=site==w.camp and w.ops.powered() and w.defense.spikes[site]>=3
	live[site]=active
	for i in sections[site].size():
		var s=sections[site][i]
		s.node.visible=not broken(w,site,i)
		if s.lamp!=null: s.lamp.visible=active

func broken(w,site,i):
	return damage[site].get(i,0)>=STRENGTH[w.defense.spikes[site]]

func damaged(site):
	return not damage.get(site,{}).is_empty()

func mend(w,site):
	if not damaged(site): return
	damage[site].clear()
	refresh(w,site)

func nearest(w,site,p,reach):
	if site not in sections or p.distance_squared_to(site)>625.: return -1
	if p.distance_to(w.gate(site))<1.3 or p.distance_to(w.forts[site].rear)<1.3: return -1
	var best=-1
	var dist=reach*reach
	for i in sections[site].size():
		var s=sections[site][i]
		var d=p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,s.a,s.b))
		if d<dist:
			best=i
			dist=d
	return best if best>=0 and not broken(w,site,best) else -1

func defense_level(w,site,i):
	var rank=w.defense.spikes[site]
	return 1 if rank>=3 and not w.ops.powered() else rank

func climb_rate(w,mid):
	var i=nearest(w,w.camp,mid,1.)
	if i<0: return 1.
	return [1.,.78,.58,.44,.32][defense_level(w,w.camp,i)]

func tick(w,dt):
	var site=w.camp
	for base in sections:
		var on=base==site and w.ops.powered() and w.defense.spikes[base]>=3
		if live.get(base)!=on: refresh(w,base)
	if site not in sections: return
	for e in w.enemies.duplicate():
		if e.hp<=0 or e.p.distance_squared_to(site)>625. or w.homestead.inside(w,site,e.p): continue
		var i=-1
		if e.has("cross") and e.p.distance_to(e.cross[0])<=1.1:
			i=nearest(w,site,e.cross[0].lerp(e.cross[1],.5),1.)
		else: i=nearest(w,site,e.p,1.32)
		if i<0: continue
		var rank=defense_level(w,site,i)
		e.wire_slow=.48
		e.thorn=maxf(0.,e.get("thorn",0.)-dt)
		if e.thorn>0.: continue
		e.thorn=1.6
		damage[site][i]=damage[site].get(i,0)+(2 if e.get("variant",0) in [5,7] else 1)
		if broken(w,site,i):
			sections[site][i].node.hide()
			w.bonds.news(w,"แนวเสริมเสียหาย • "+w.homestead.DIRECTIONS[w.homestead.sector(e.p-site)])
		if rank==1: continue
		e.hp-=2 if rank==4 else 1
		e.stagger=maxf(e.get("stagger",0.),.75 if rank>=3 else .18)
		if e.hp<=0:
			w.collapse(e.body,site.direction_to(e.p))
			w.enemies.erase(e)

func repair_point(w,site):
	if not damaged(site) or w.defense.health(site)<w.defense.maximum(site): return w.gate(site)
	var index=-1
	for i in damage[site]:
		if index<0 or damage[site][i]>damage[site][index]: index=i
	var s=sections[site][index]
	return (s.a+s.b)*.5

func mark(w,mid,scale_map):
	var site=w.camp
	if site not in sections: return
	for i in sections[site].size():
		var s=sections[site][i]
		var color="ff6043" if broken(w,site,i) else "ffbd57" if damage[site].has(i) else "53e9ff" if live[site] else "8fd3a8"
		w.hud.draw_line(mid+(s.a-site)*scale_map,mid+(s.b-site)*scale_map,Color(color),4.,true)

func caption(w):
	var site=w.camp
	var rank=w.defense.spikes.get(site,0)+1
	if rank>4: return "แนวเสริมระดับสูงสุด"
	return "%s • %d ชิ้น • %d ชม."%[NAMES[rank],price(w,site,rank),minutes(w,site,rank)/60]

func status(w):
	var site=w.camp
	var rank=w.defense.spikes.get(site,0)
	if rank==0: return "แนวเสริมรอบฐาน • ยังไม่ติดตั้ง"
	var power=(" • มีไฟ" if w.ops.powered() else " • ไฟดับ") if rank>=3 else ""
	return "%s %d/4%s • ชำรุด %d ช่วง"%[NAMES[rank],rank,power,damage[site].size()]
