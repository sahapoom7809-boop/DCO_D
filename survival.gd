extends RefCounted

# One clock for the world, loot, and raids. Only advance during active play.
var day = 1
var last_raid = 0
var infected = false
var templates = {}
var fence = {}
var raid_time = 0.
var warned = false

func capture(w):
	for pt in w.caches:
		var c = w.caches[pt]
		templates[pt] = [c.duplicate(),c.items.duplicate(),c.face.transform]
	restock(w)

func restock(w):
	for pt in templates:
		var row = templates[pt]
		var c = row[0].duplicate()
		c.face.transform = row[2]
		c.items = row[1].duplicate()
		w.caches[pt] = c
	w.stock.ration(w,day)
	for g in w.guards: g.visited.clear()

func limit():
	return mini(30,4+2*(day-1))

func health():
	return mini(9,2+floori((day-1)/3.))

func pace():
	return 1.+minf(.72,(day-1)*.045)

func damage():
	return mini(14,day-1)

func inside(w,pt):
	return w.camp!=w.HOME and pt.distance_squared_to(w.camp)<256. and Geometry2D.is_point_in_polygon(pt-w.camp,w.forts[w.camp].outline)

func protected_area(w,pt):
	return w.camp!=w.HOME and pt.distance_squared_to(w.camp)<pow(w.forts[w.camp].r+9.,2)

func remove(w,e):
	e.body.queue_free()
	w.enemies.erase(e)

func secure(w,reset=false):
	for e in w.enemies.duplicate():
		if e.has("approach"):
			if reset or raid_time<=0: remove(w,e)
		elif protected_area(w,e.p): remove(w,e)
	if reset:
		raid_time = 0.
		warned = false

func advance(w,dt):
	w.clock += dt
	while w.clock>=240.:
		w.clock -= 240.
		day += 1
		warned = false
		restock(w)
		w.notice = "วันที่ %d • ค้นตู้ในบ้านได้อีกครั้ง"%day
		w.notice_time = 4.
	if w.camp==w.HOME: return
	if raid_time>0:
		raid_time = maxf(0.,raid_time-dt)
		if raid_time<=0 or not w.enemies.any(func(e):return e.has("approach")):
			raid_time = 0.
			secure(w)
			w.notice = "การบุกสิ้นสุด • ฐานปลอดภัย"
			w.notice_time = 4.
	if day<2 or last_raid==day: return
	if w.clock>=200. and w.clock<210. and not warned:
		warned = true
		w.notice = "ฝูงซอมบี้กำลังมา • เตรียมป้องกันรอบฐาน 21:00"
		w.notice_time = 6.
	if w.clock>=210. and w.clock<220.: raid(w)

# Find a pair of clear squares straddling only the outer fence. The
# collision grid itself never opens, even while an attacker climbs.
func crossing(w,axis):
	var outer = null
	var wall = false
	for j in range(64,1,-1):
		var q = (w.camp+axis*j*.25).round()
		if fence.get(Vector2i(q))==w.camp:
			wall = true
		elif wall:
			if outer!=null and inside(w,q) and w.floor_clear(q) and outer.distance_to(q)<3.8:
				return [outer,q]
			return []
		elif not inside(w,q):
			outer = q if w.floor_clear(q) else null
	return []

func raid(w):
	last_raid = day
	raid_time = 30.
	var groups = []
	for i in 4:
		var side = Vector2.RIGHT.rotated((i+day)*PI*.5)
		for offset in [.0,.18,-.18,.35,-.35,.52,-.52,.67,-.67]:
			var axis = side.rotated(offset)
			var pair = crossing(w,axis)
			if pair.is_empty(): continue
			groups.append([axis,pair])
			break
	if groups.is_empty(): return
	for n in mini(18,day+1):
		var group = groups[n%groups.size()]
		var at = group[1][0]+group[0]*(4.+floorf(float(n)/groups.size()))
		var e = w.spawn(at.round(),true)
		if e!=null:
			e.approach = group[1]
			e.climb = 0.
	w.notice = "ฐานถูกบุก %d ด้าน • ยิงผ่านรั้วจากด้านในได้"%mini(groups.size(),day+1)
	w.notice_time = 5.

func contact(w,e,dt):
	if not e.has("approach"): return w.senses.perceive(w,e,dt)
	if not e.approach.is_empty():
		var pair = e.approach
		if e.p.distance_to(pair[0])>.3: return [pair[0],null,false]
		e.climb += dt
		e.body.position.y = minf(1.65,e.climb*.55)
		if e.climb>=3. and w.floor_clear(pair[1]) and not w.occupied_by_actor(pair[1],e.body):
			e.p = pair[1]
			e.body.position = w.pos(e.p)
			e.approach = []
			e.delay = 0.
		return null
	var seen = w.senses.perceive(w,e,dt)
	if seen!=null and seen[2]: return seen
	var target = w.player if inside(w,w.player) else w.camp
	for g in w.guards:
		if g.joined and g.hp>0 and g.body.visible and inside(w,g.p) and e.p.distance_to(g.p)<e.p.distance_to(target):
			target = g.p
	return [target,null,false]

func save():
	return {"day":day,"raid":raid_time,"last":last_raid,"infected":infected}

func load_state(data):
	day = data.get("day",1)
	raid_time = data.get("raid",0.)
	last_raid = data.get("last",0)
	infected = data.get("infected",false)
