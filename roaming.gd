extends RefCounted

# A group is simulated at map scale until it enters the local encounter area.
# Count the surviving actors before returning to map scale or saving the game.
var groups=[]
var pulse=0.

func create(w):
	if w.defense.day<2 or groups.size()>=mini(3,1+int(w.defense.day/4)): return
	var first=posmod(w.run_seed+w.defense.day+groups.size(),4)
	for j in 4:
		var index=(first+j)%4
		var at=w.city.HUBS[index]
		if at.distance_to(w.city.surface(w.player))<46. or groups.any(func(g):return g.p.distance_to(at)<55.): continue
		var size=mini(9,w.defense.day+int(w.night()))
		groups.append({"p":at,"next":(index+1)%4,"count":size,"noise":at,"time":0.,"members":[],"reserve":range(size).map(func(_i):return [])})
		w.bonds.news(w,"พบฝูง %d ตัว • "%size+w.city.NAMES[index]+" → "+w.city.NAMES[(index+1)%4])
		return

func save(w):
	var data=[]
	for g in groups:
		var ids=[]
		for e in g.members:
			var i=w.enemies.find(e)
			if i>=0: ids.append(i)
		var count=g.reserve.size()+ids.size()
		if count>0: data.append([g.p,g.next,count,g.noise,g.time,ids,g.reserve.duplicate(true)])
	return data

func restore(w,data):
	groups.clear()
	for row in data:
		var people=[]
		for idx in row[5]:
			if idx<w.enemies.size():
				var e=w.enemies[idx]
				e.roaming=true
				people.append(e)
		groups.append({"p":row[0],"next":row[1],"count":row[2],"noise":row[3],"time":row[4],"members":people,"reserve":row[6].duplicate(true)})

func hear(w,source,radius):
	if radius<14. or groups.is_empty() or w.city.upstairs(source) or w.daily.buffer(w,source): return
	for g in groups:
		if g.p.distance_to(source)>minf(105.,radius*3.): continue
		g.noise=source
		g.time=clampf(radius*1.7,20.,55.)
		for e in g.members:
			if e in w.enemies: w.senses.source_check(e,source,e.p.distance_to(source),radius*3.)

func destination(w,g):
	return g.noise if g.time>0. else w.city.HUBS[g.next]

func deploy(w,g):
	if w.enemies.size()+g.reserve.size()>108: return
	var first=g.members.is_empty()
	for j in g.reserve.size():
		for k in 10:
			var p=(g.p+Vector2.from_angle(j*2.4+k*.62)*(2.+k)).round()
			if w.room_at(p)!=null or not w.floor_clear(p) or w.daily.buffer(w,p) or p.distance_to(w.player)<10.: continue
			var before=w.enemies.size()
			var stats=g.reserve.back()
			if stats.is_empty(): w.spawn(p)
			else: w.spawn(p,stats[0],stats[1])
			if w.enemies.size()==before: continue
			var e=w.enemies.back()
			g.reserve.pop_back()
			if not stats.is_empty(): e.hp=stats[2]
			e.roaming=true
			g.members.append(e)
			break
	if first and not g.members.is_empty():
		w.bonds.news(w,"ระวังฝูงซอมบี้ใกล้ตัว • %d ตัว"%g.count)

func step(w,g,dt):
	g.time=maxf(0.,g.time-dt)
	if not g.members.is_empty():
		g.members=g.members.filter(func(e):return e in w.enemies)
		g.count=g.members.size()+g.reserve.size()
		if g.members.is_empty(): return
		g.p=Vector2.ZERO
		for e in g.members: g.p+=e.p
		g.p/=g.members.size()
		if g.members.all(func(e):return e.p.distance_to(w.player)>52.):
			for e in g.members:
				g.reserve.append([e.strain,e.variant,e.hp])
				w.enemies.erase(e)
				e.body.queue_free()
			g.members.clear()
	if g.time<=0. and g.p.distance_to(w.city.HUBS[g.next])<12.:
		g.next=(g.next+1)%4
	var goal=destination(w,g)
	var dir=g.p.direction_to(goal)
	if w.camp!=w.HOME:
		var offset=g.p-w.camp
		var gap=w.daily.limit_radius+9.
		if offset.length()<gap and offset.dot(dir)<0.:
			var tangent=offset.normalized().orthogonal()
			dir=(tangent*signf(tangent.dot(dir)+.001)+offset.normalized()*.35).normalized()
			goal=g.p+dir*10.
	if g.members.is_empty():
		g.p+=dir*minf(g.p.distance_to(goal),dt*(1.55 if w.night() else 1.1)*(1.22 if g.time>0. else 1.))
	if not g.reserve.is_empty() and not w.city.upstairs(w.player) and not w.daily.buffer(w,w.player) and g.p.distance_to(w.player)<38.: deploy(w,g)
	for e in g.members:
		if e.get("mode","idle") in ["chase","listen"] or e.has("heard"): continue
		e.last=e.p.move_toward(goal,14.)
		e.memory=5.
		e.mode="search"

func tick(w,dt):
	pulse+=dt
	if pulse<.5: return
	var delta=pulse
	pulse=0.
	for g in groups.duplicate():
		step(w,g,delta)
		if g.count==0: groups.erase(g)
	for i in range(groups.size()-1,0,-1):
		var g=groups[i]
		if not g.members.is_empty(): continue
		for j in i:
			var other=groups[j]
			if not other.members.is_empty() or other.p.distance_to(g.p)>12. or other.count+g.count>18: continue
			other.count+=g.count
			other.reserve.append_array(g.reserve)
			if g.time>other.time:
				other.noise=g.noise
				other.time=g.time
			groups.remove_at(i)
			w.bonds.news(w,"สองฝูงรวมตัว • %d ตัว"%other.count)
			break

func nearby(w):
	for g in groups:
		if g.members.is_empty() and g.p.distance_to(w.camp)<65.: return g
	return null

func draw(w,rect,origin,scale_px):
	for g in groups:
		var at=origin+g.p*scale_px
		if not rect.grow(-12).has_point(at): continue
		var dir=g.p.direction_to(destination(w,g))
		var color=Color("ffbc56") if g.time>0 else Color("ff7755")
		w.hud.draw_line(at,at+dir*11.,color,3.)
		w.hud.draw_circle(at,7,Color("241d20"))
		for d in [Vector2(-3,2),Vector2(3,2),Vector2(0,-3)]: w.hud.draw_circle(at+d,2.2,color)
		if w.map_open:
			var goal=origin+destination(w,g)*scale_px
			if g.time>0 and rect.grow(-8).has_point(goal):
				w.hud.draw_dashed_line(at,goal,color,1.5,5.)
				w.hud.draw_arc(goal,6.,0.,TAU,16,color,2.)
			w.label_at(at+Vector2(-10,-11),str(g.count)+(" • ตามเสียง" if g.time>0 else ""),16,color)
