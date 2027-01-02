extends RefCounted

# Sound is a snapshot. A listener never receives the emitter's position
# again unless another sound reaches it or it makes visual contact.
var steps = 0.
var engine = 0.
var quiet = false

func noise(w,source,radius):
	if w.room_at(source)==null: radius=w.climate.sound(radius)
	if radius>=14. and w.outbreak!=null: w.outbreak.roaming.hear(w,source,radius)
	for e in w.enemies:
		var d = source.distance_to(e.p)
		if d>radius: continue
		if not w.clear_line(e.p,source): source_check(e,source,d,radius*.46)
		else: source_check(e,source,d,radius)

func source_check(e,source,d,radius):
	if d>radius: return
	var strength = radius-d
	if e.get("heard_strength",-1.)>strength: return
	e.heard_strength = strength
	e.heard = source

func sees(w,e,p,in_truck=false):
	var delta = p-e.p
	var range_m = (6.5 if w.night() else 10.5)
	if w.room_at(e.p)==null: range_m*=w.climate.sight()
	if e.get("variant",0)==6 and w.night(): range_m*=1.7
	if p==w.player:
		if in_truck: range_m += 3.
		elif w.night() and w.lamp_on: range_m += 2.6
		elif quiet: range_m *= .68-.06*w.people[0].get("stealth",0)
	var distance = delta.length()
	if distance>range_m: return false
	if distance>1.2 and delta.normalized().dot(Vector2.UP.rotated(-e.body.rotation.y))<.42: return false
	if in_truck:
		var edge = (e.p-p).rotated(w.truck.rotation.y).clamp(-w.TRUCK_HALF,w.TRUCK_HALF)
		p += edge.rotated(-w.truck.rotation.y)
	return w.clear_line(e.p,p)

func perceive(w,e,dt):
	var focus = null
	var prey = null
	var best = INF
	if sees(w,e,w.player,w.driving):
		focus = w.player
		best = e.p.distance_squared_to(focus)
	for g in w.guards+w.townsfolk.people:
		if g.hp<=0 or g.in_car or g.life.has("trip") or not g.body.visible or (g.active and g.get("tower",false)): continue
		var d = e.p.distance_squared_to(g.p)
		if d<best and sees(w,e,g.p):
			focus = g.p
			best = d
			prey = g
	var prior = e.get("mode","idle")
	if focus!=null:
		e.mode = "chase"
		e.memory = 6.5
		e.last = focus
	elif e.has("heard"):
		e.mode = "listen"
		e.last = e.heard
		e.memory = clampf(2.6+e.p.distance_to(e.last)*.86,4.,16.)
		e.delay = 0.
	else:
		e.memory = maxf(0.,e.get("memory",0.)-dt)
		if e.memory<=0:
			e.mode = "idle"
		elif e.p.distance_to(e.last)<.32 or prior=="scan":
			if prior!="scan": e.memory = minf(e.memory,2.2)
			e.mode = "scan"
		else: e.mode = "search"
	e.erase("heard")
	e.erase("heard_strength")
	if e.mode!=prior: e.delay = 0.
	if e.mode in ["idle","scan"]:
		w.stride(e.body,dt,0.)
		e.body.rotation.y += dt*(2.7 if e.mode=="scan" else .21)
		return null
	return [e.last,prey,focus!=null]
