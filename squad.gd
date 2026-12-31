extends RefCounted

enum { ATTACK, DEFEND, ESCAPE }
const TITLES = ["โจมตี","ตั้งรับ","หลบหนี"]
const COLORS = ["ffab87","8ae2c0","ffda85"]
var stance = DEFEND

func present(w):
	return not w.driving and w.guards.any(func(g):return g.joined and g.order=="follow" and not g.in_car and g.hp>0)

func rect(w,i):
	return Rect2(w.hud.size.x*.5-260+176*i,w.hud.size.y-76,168,62)

func input(w,e):
	if not present(w): return false
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap = (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	for i in 3:
		if key!=KEY_F1+i and not (tap and rect(w,i).has_point(e.position)): continue
		stance = i
		for g in w.guards:
			if not g.joined or g.order!="follow" or g.in_car or g.hp<=0: continue
			g.next = g.p
			g.repath = 0.
			g.sidestep = 0.
			if stance==ESCAPE:
				g.beam = 0.
				g.punch = 0.
				w.combat_pose(g.body,false,0.)
		w.notice = "ทีมติดตาม • "+TITLES[i]
		w.notice_time = 1.5
		w.hud.queue_redraw()
		return true
	return false

func draw(w):
	if not present(w): return
	for i in 3:
		var r = rect(w,i)
		var color = Color(COLORS[i])
		w.hud.draw_rect(r,color if i==stance else Color("102127f2"))
		w.hud.draw_rect(r,color,false,1.6)
		w.hud.draw_string(w.ui_font,r.position+Vector2(0,39),TITLES[i]+"  F%d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,r.size.x,20,Color("102127") if i==stance else Color.WHITE)

# Resolve movement before the ordinary ranged/melee code. A retreat never
# reaches the damage path, even at point-blank range with an empty weapon.
func steer(w,g,dt):
	if not g.joined or g.order!="follow": return false
	var distance = g.p.distance_to(w.player)
	if w.driving:
		w.combat_pose(g.body,false,dt)
		w.orders(g,dt)
		return true
	if stance==ESCAPE:
		w.combat_pose(g.body,false,dt)
		var closest = null
		var gap = 5.
		for e in w.targets_in_reach():
			var d = g.p.distance_to(e.p)
			if d<gap and w.clear_line(g.p,e.p):
				closest = e
				gap = d
		if closest!=null and (gap<1.9 or distance<4.):
			w.flee(g,closest.p,dt)
		else:
			w.orders(g,dt)
		g.task = "หลบหนี • รวมทีม"
		return true
	if distance>(3.5 if stance==DEFEND else 13.):
		w.combat_pose(g.body,false,dt)
		w.orders(g,dt)
		return true
	return false

func choose_target(w,g,reach):
	var field = g.joined and g.order=="follow"
	var best = null
	var score = INF
	var near = reach
	for e in (w.targets_in_reach() if field else w.enemies):
		var d = e.p.distance_to(g.p)
		var rank = d
		if field and stance==DEFEND:
			if g.ammo==0 and d>=1.13: continue
			if d>reach or (d>3. and e.p.distance_to(w.player)>4. and not e.has("faction")): continue
			rank = minf(d,e.p.distance_to(w.player))
		elif field and stance==ATTACK:
			if d>maxf(12.,reach) or e.p.distance_to(w.player)>13.: continue
		elif d>=reach: continue
		if rank>=score: continue
		if not (w.shot_line(g.p,e.p) if g.ammo>0 else w.clear_line(g.p,e.p)): continue
		score = rank
		best = e
		near = d
	return [best,near]

# The shared inventory is separate from the player's backpack. A trip
# carries at most one meal and one bandage, saved with the companion.
func supplies(w,g,dt):
	if not g.joined: return
	var s = g.life
	var home = w.survival.inside(w,g.p)
	if home:
		if g.order=="follow":
			if g.ammo<12: w.rearm(g)
			if not s.get("ration",false): s.ration = w.withdraw("Food",1)>0
			if not s.get("bandage",false): s.bandage = w.withdraw("Bandage",1)>0
		else:
			if s.get("ration",false):
				w.store_supply("Food",1)
				s.ration = false
			if s.get("bandage",false):
				w.store_supply("Bandage",1)
				s.bandage = false
			return
	if g.order not in ["follow","wait"]: return
	s.food = maxf(0.,s.food-dt*.28)
	if s.food<34. and s.get("ration",false):
		s.food = minf(100.,s.food+65.)
		s.ration = false
	if g.hp<55 and g.hit<=0 and not s.get("infected",false) and s.get("bandage",false):
		g.hp = minf(w.skills.max_hp(w,g),g.hp+18.)
		s.bandage = false
