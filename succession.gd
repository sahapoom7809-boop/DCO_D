extends RefCounted

# Guard IDs are stable in the save and in scheduled tasks. Retire the NPC
# slot on promotion so there can never be two copies of the new survivor.
var retired = []
var memorial = []

func retire(w,g):
	w.end_shift(g)
	g.joined = false
	g.in_car = false
	g.order = "retired"
	g.hp = 0
	g.body.visible = false
	g.prop_root.visible = false
	if g.body==w.medic:
		w.recruited = false
		w.stationed = false

func resume(w,bag):
	if bag.size()<=15: return
	retired = bag[15].duplicate()
	memorial = bag[16].duplicate()
	for id in retired: retire(w,w.guards[id])

func eligible(w,g):
	return w.camp!=w.HOME and g.joined and g.hp>0 and not g.in_car and Geometry2D.is_point_in_polygon(g.p-w.camp,w.forts[w.camp].outline)

func choose(w):
	var best = null
	for g in w.guards:
		if not eligible(w,g): continue
		if best==null or g.hp>best.hp: best = g
	return best

func pass_on(w):
	var next = choose(w)
	if next==null: return false
	var previous = w.people[0].name
	memorial.append(previous)
	retired.append(next.id)
	w.people[0] = next.bio.duplicate()
	w.people[0].origin_id = next.id
	w.player = next.p
	w.xp = w.skills.FIELDS.map(func(key):return next.life[key])
	w.skills.branches = next.life.branches.duplicate()
	w.skills.mastery = next.life.mastery.duplicate()
	w.hp = clampi(int(next.hp),1,w.skills.max_hp(w))
	w.survival.infected = next.life.get("infected",false)
	w.food = next.life.food
	w.energy = next.life.energy
	retire(w,next)
	var old_body = w.hero
	w.hero = w.actor(w.player,true,0)
	w.torch.reparent(w.hero,false)
	w.lamp.reparent(w.hero,false)
	w.driving = false
	w.velocity = Vector2.ZERO
	w.sync_car()
	w.hand_models.clear()
	w.holsters.clear()
	w.armor_models.clear()
	w.last_slung = ""
	w.loading = 0.
	w.swing_time = 0.
	w.motion.reset()
	w.cooldown = 0.
	w.aim_time = 0.
	w.beam = 0.
	w.kick = 0.
	w.searching = null
	w.shooting = false
	w.fingers.clear()
	w.setup_blades()
	w.show_armor()
	w.choose_weapon(w.selected)
	old_body.queue_free()
	w.grace = 3.
	w.follow()
	w.apply_light()
	w.notice = previous+" เสียชีวิต  •  รับช่วงโดย "+next.title
	w.notice_time = 6.
	w.hud.queue_redraw()
	if w.auto_save: w.checkpoint()
	return true
