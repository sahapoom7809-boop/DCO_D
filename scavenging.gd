extends RefCounted

const NORMAL = 0
const QUIET = 1
const RUSH = 2
const TIME = [1.,1.6,.5]
const REACH = [5.4,1.6,11.]
const RATE = [1.,.79,1.26]
const GAIN = [-9.,-18.,-4.]
const TITLE = ["ค้นปกติ","ค้นเงียบ","รีบค้น"]
const TINT = ["ffcf81","8ce4ce","ffa17a"]
var mode = NORMAL
# Store a fraction of the work, independent of the current survivor and mode.
var progress = {}

func save(w):
	var valid = {}
	for p in progress:
		if w.caches.has(p) and not w.caches[p].seen:
			valid[p] = progress[p]
	return valid

func restore(w,data):
	progress.clear()
	for p in data:
		if w.caches.has(p) and not w.caches[p].seen:
			progress[p] = data[p]
			pull(w.caches[p],data[p])

func pull(cache,amount):
	var face = cache.face
	if cache.get("loose",false):
		face.visible=amount<1.
		return
	if not cache.has("closed_z"): cache.closed_z = face.position.z
	face.position.z = cache.closed_z + .21*amount
	if cache.height>1: face.rotation.y = -.68*amount

func seconds(w,p,choice):
	var base = {"DRAWERS":1.5,"POWER BANK":2.5,"GUN LOCKER":3.0}.get(w.caches[p].kind,2.0)
	return base*(1.-.065*w.rank_of(w.xp[1]))*(.74 if w.talent(1) else 1.)*(1.-.04*w.skills.effect(1,0))*TIME[choice]

func sound(w,second=false):
	w.senses.noise(w,w.player,REACH[mode])
	w.mixer.play(w,"rustle",w.player,GAIN[mode]-(2. if second else 0.),REACH[mode],RATE[mode]*(.86 if second else 1.))
	if mode==RUSH:
		var heavy = w.caches[w.searching].kind in ["GUN LOCKER","FRIDGE","TOOLBOX","AMMO"]
		w.mixer.play(w,"grab" if second else ("slam" if heavy else "bench"),w.player,-11.,REACH[mode],1.22)

func begin(w,p,choice):
	mode = choice
	w.searching = p
	w.aim_time = 0.
	w.duration = seconds(w,p,choice)
	w.elapsed = w.duration*progress.get(p,0.)
	if not w.caches[p].seen:
		sound(w)
	else:
		w.mixer.play(w,"grab",w.player,-15.)
		w.advance_search(w.duration)

func advance(w,dt):
	var p = w.searching
	if not w.caches[p].seen and w.elapsed<w.duration*.51 and w.elapsed+dt>=w.duration*.51:
		sound(w,true)
	w.elapsed += dt
	if w.elapsed>=w.duration:
		progress.erase(p)
		return true
	if w.elapsed>0.:
		progress[p] = w.elapsed/w.duration
		pull(w.caches[p],progress[p])
	return false

func target(w):
	if w.driving or w.swing_time>0. or not w.doors.prep.is_empty() or not w.openings.vault.is_empty(): return null
	if w.city.stairs(w.player)!=null or w.traverse.label(w)!="": return null
	var p = w.nearest_loot()
	if p==null or w.caches[p].get("loose",false) or w.caches[p].seen or (w.searching!=null and w.searching!=p): return null
	return p

func button(w,choice):
	var r = w.action_button()
	if choice==NORMAL: return r
	return Rect2(r.position+Vector2(-167 if choice==QUIET else 412,0),Vector2(155,r.size.y))

func handle(w,e):
	var choice = NORMAL
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_F: choice = QUIET
		if e.keycode==KEY_X: choice = RUSH
	elif (e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed:
		for i in [QUIET,RUSH]:
			if button(w,i).has_point(e.position): choice = i
	if choice==NORMAL: return false
	var p = target(w)
	if p==null: return false
	if w.searching!=null and mode==choice: choice = NORMAL
	w.begin_search(p,choice)
	w.hud.queue_redraw()
	return true

func line(w,r,y,txt,size,tint):
	w.hud.draw_string(w.ui_font,r.position+Vector2(0,y),txt,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,size,tint)

func draw(w):
	var p = target(w)
	if p==null: return false
	var active = w.searching!=null
	var fraction = progress.get(p,0.)
	var kind = w.thai(w.caches[p].kind)
	for i in 3:
		var r = button(w,i)
		var implied = NORMAL if active and mode==i else i
		var tint = Color(TINT[implied])
		var title = TITLE[implied]+["  [E]","  [F]","  [X]"][i]
		var left = seconds(w,p,implied)*(1.-fraction)
		var detail = "%.1f วิ  •  %.1f ม."%[ceilf(left*10.)/10.,REACH[implied]]
		if i==NORMAL:
			title = ("หยุดค้น" if active else "ค้นต่อ" if fraction>0. else "ค้น")+kind+"  [E]"
			if active:
				tint = Color(TINT[mode])
				detail = TITLE[mode]+"  •  ระยะเสียง %.1f ม."%REACH[mode]
			else:
				detail = "ปกติ  %.1f วิ  •  ระยะเสียง %.1f ม."%[ceilf(left*10.)/10.,REACH[i]]
		w.hud.draw_rect(r,Color("0b191ff2"))
		w.hud.draw_rect(r,Color(tint,.55),false,1.5)
		w.hud.draw_rect(Rect2(r.position,Vector2(4,r.size.y)),tint)
		line(w,r,33,title,21,tint)
		line(w,r,63,detail,17,Color("e3ebeb"))
		if i==NORMAL and fraction>0.:
			w.hud.draw_rect(Rect2(r.position+Vector2(0,77),Vector2(r.size.x*fraction,5)),tint)
	return true

func meter(w):
	var r = Rect2(w.hud.size/2+Vector2(-178,94),Vector2(356,66))
	var tint = Color(TINT[mode])
	var done = w.elapsed/w.duration
	w.hud.draw_rect(r,Color("0c181ef2"))
	line(w,r,31,"%s   %d%%   •   เหลือ %.1f วิ"%[TITLE[mode],int(done*100.),ceilf((w.duration-w.elapsed)*10.)/10.],21,tint)
	var bar = Rect2(r.position+Vector2(18,45),Vector2(320,7))
	w.hud.draw_rect(bar,Color("405456"))
	bar.size.x *= done
	w.hud.draw_rect(bar,tint)
