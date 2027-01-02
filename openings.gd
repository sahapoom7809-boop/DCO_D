extends RefCounted

# Door cells are shared by line-of-sight, vehicle collision and pathfinding.
# A raised sash still has a sill. Only an explicit vault crosses the sill.
var entries = {}
var changed = {}
var vault = {}
var moving = {}
var sweep_cells={}

func add(w,p,window):
	if p in entries: return
	var hinge = Node3D.new()
	w.add_child(hinge)
	hinge.position = w.pos(p,.0)
	var leaf = Node3D.new()
	hinge.add_child(leaf)
	var wood = "486259" if window else "79462d"
	var y = 1.52 if window else 1.13
	var h = 1.26 if window else 2.12
	var width = 1.62 if window else 1.43
	var mid = Vector3(0,y,.411 if window else .145)
	if window:
		for x in [-.77,.77]:
			w.block(leaf,mid+Vector3(x,0,0),Vector3(.08,h,.079),wood)
		for y_edge in [-.59,.59]:
			w.block(leaf,mid+Vector3(0,y_edge,0),Vector3(width,.08,.079),wood)
	else:
		w.block(leaf,mid,Vector3(width,h,.079),wood)
		for x in range(-2,3):
			for z in range(-2,3):
				var cell=Vector2i(p)+Vector2i(x,z)
				if not sweep_cells.has(cell): sweep_cells[cell]=[]
				sweep_cells[cell].append(p)
	var inset=w.block(leaf,mid+Vector3(0,.0 if window else .49,.066),Vector3(width-.18,h-.16 if window else .84,.06),"354a4a" if window else "41372a")
	if window:
		var glass=StandardMaterial3D.new()
		glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color=Color(.37,.64,.69,.46)
		glass.roughness=.19
		inset.material_override=glass
	w.block(leaf,mid+Vector3(0,0,.113),Vector3(.064,h,.049),"d5bc94")
	if not window:
		w.block(leaf,mid+Vector3(.48,-.14,.114),Vector3(.218,.056,.092),"cfaa65")
		w.block(leaf,mid+Vector3(0,-.54,.059),Vector3(1.17,.65,.055),"663b2b")
	else:
		w.block(leaf,mid+Vector3(0,0,.124),Vector3(width,.058,.049),"d5bc94")
	# Rotate the leaf about its outer jamb. Paired leaves have opposite hinges.
	entries[p] = {"node":leaf,"window":window,"at":p,"open":false,"t":0.}
	pose(entries[p])

func pose(e):
	if e.window:
		e.node.position.y = .77*e.t
	else:
		var side=e.get("hinge",-1)
		var pivot=Vector3(side*.712,0,.145)
		e.node.rotation.y=side*PI*.5*smoothstep(0.,1.,e.t)
		e.node.position=pivot-e.node.basis*pivot

func blocks_camera(w,p,height):
	if height>2.29: return false
	var cell=Vector2i(p.round())
	if not sweep_cells.has(cell): return false
	for pt in sweep_cells[cell]:
		var leaf=entries[pt].node
		if not leaf.visible: continue
		var local=leaf.to_local(w.pos(p,height))
		if absf(local.x)<.8 and absf(local.z-.145)<.18: return true
	return false

func prepare(w,save,modern=false):
	for p in w.roofs:
		add(w,p+Vector2(0,3),false)
		w.doors.register(w,p+Vector2(0,3))
		for side in [-2,2]:
			if w.floor_clear(p+Vector2(side,1.89)) and w.floor_clear(p+Vector2(side,4.11)):
				add(w,p+Vector2(side,3),true)
				break
	for p in w.city.buildings:
		var pt=p+Vector2(0,w.city.buildings[p].z)
		add(w,pt,false)
		w.doors.register(w,pt)
	for pt in entries:
		if entries[pt].window: w.doors.register(w,pt)
	# Navigation can route survivors through a door. Body sweeps and shots still
	# use the solid grid until the leaf is opened. Legacy saves stored closures.
	for p in entries:
		var d=entries[p]
		if not d.window:
			w.grid.set_point_solid(Vector2i(p),true)
			if w.nav.region.has_point(Vector2i(p)): w.nav.set_point_solid(Vector2i(p),false)
		if p in save and (d.window or modern): flip(w,d,true)

var pending={}
func passage(w,p,goal):
	var at=(p+p.direction_to(goal)*.94).round()
	var door=entries.get(at)
	if door==null or door.window or p.distance_to(at)>1.58: return
	if not door.open and flip(w,door): pending[at]=2.
	elif pending.has(at): pending[at]=2.


func flip(w,e,instant=false):
	var p = e.at
	if e.get("plank",0)>0 or (e.open and e.get("wood",1)==0): return false
	if not e.window and e.open:
		if e.get("broken",false): return false
		if w.inside_car(p,.84) or maxf(absf(w.player.x-p.x),absf(w.player.y-p.y))<.83: return false
		for a in w.guards+w.enemies+w.townsfolk.people:
			if a.hp>0 and not (a.get("tower",false) and a.active) and not a.get("in_car",false) and maxf(absf(a.p.x-p.x),absf(a.p.y-p.y))<.83: return false
	e.open = not e.open
	w.doors.toggled(e)
	if not e.window and e.open and not e.get("broken",false) and e.get("wood",1)>0: pending[p]=3.
	else: pending.erase(p)
	if p in changed: changed.erase(p)
	else: changed[p] = true
	if not e.window:
		w.grid.set_point_solid(Vector2i(p),not e.open)
		if w.nav.region.has_point(Vector2i(p)): w.nav.set_point_solid(Vector2i(p),false)
		w.blocked_paths.clear()
	if instant:
		e.t = float(e.open)
		pose(e)
	else:
		moving[p] = e
		w.mixer.play(w,"hinge" if e.open else "slam",p,-9.,12.,1.29 if e.window else 1.)
		w.senses.noise(w,p,2. if e.window else 5.)
	return true

func nearby(w):
	if w.driving or w.searching!=null or w.swing_time>0 or not vault.is_empty(): return null
	var best = null
	var d = 1.78
	for j in range(-2,3):
		for k in range(-2,3):
			var pt = w.player.round()+Vector2(k,j)
			if not entries.has(pt): continue
			var gap = w.player.distance_to(pt)
			if gap>=d or (absf(pt.y-w.player.y) if entries[pt].get("vertical",false) else absf(pt.x-w.player.x))>.96: continue
			if not w.clear_line(w.player,pt.move_toward(w.player,minf(gap,.8))): continue
			best = entries[pt]
			d = gap
	return best

func button(w,i):
	return Rect2(w.hud.size*.5+Vector2(-223+i*232,89),Vector2(215,56))

func draw(w):
	var e = nearby(w)
	if e==null: return
	if w.doors.label(w,e): return
	if e.get("broken",false):
		w.chip(button(w,0),"ซ่อมที่โต๊ะจัดการฐาน")
		return
	w.chip(button(w,0),("ปิด" if e.open else "เปิด")+("หน้าต่าง" if e.window else "ประตู")+" [V]")
	if e.open and e.window: w.chip(button(w,1),"ปีนข้าม [U]")

func use(w,event):
	var tap = (event is InputEventScreenTouch or event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT) and event.pressed
	var key = event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
	if not tap and key not in [KEY_V,KEY_U]: return false
	var e = nearby(w)
	if e==null: return false
	if key==KEY_U or tap and button(w,1).has_point(event.position):
		if w.doors.action(w,e,true): return true
	if key==KEY_V or tap and button(w,0).has_point(event.position):
		if w.doors.action(w,e,false): return true
		if not flip(w,e):
			w.notice = "ซ่อมประตูที่โต๊ะจัดการฐานก่อน" if e.get("broken",false) else "ทางเข้ามีสิ่งกีดขวาง • ถอยอีกก้าว"
			w.notice_time = 1.8
		w.hud.queue_redraw()
		return true
	if not e.window or not e.open or not (key==KEY_U or tap and button(w,1).has_point(event.position)): return false
	var dest = e.at+Vector2(0,1.11 if w.player.y<e.at.y else -1.11)
	if not w.floor_clear(dest) or w.occupied_by_actor(dest,w.hero) or w.energy<5:
		w.notice = "ต้องใช้แรง 5" if w.energy<5 else "อีกฝั่งมีสิ่งกีดขวาง"
		w.notice_time = 2.
		return true
	vault = {"from":w.player,"to":dest,"t":0.}
	w.energy -= 5
	w.fingers.clear()
	w.shooting = false
	w.senses.noise(w,e.at,4.)
	return true

func tick(w,dt):
	for p in pending.keys():
		pending[p]-=dt
		if pending[p]>0.: continue
		if not entries[p].open or entries[p].get("broken",false) or entries[p].get("wood",1)==0 or flip(w,entries[p]): pending.erase(p)
		else: pending[p]=.5
	for p in moving.keys():
		var e = moving[p]
		e.t = move_toward(e.t,float(e.open),dt*4.5)
		pose(e)
		if e.t==float(e.open): moving.erase(p)
	if vault.is_empty(): return
	vault.t = minf(1.,vault.t+dt*(1.06 if vault.has("wall") else 1.85))
	if not w.floor_clear(vault.to) or w.occupied_by_actor(vault.to,w.hero):
		w.hero.position = w.pos(w.player)
		vault = {}
		return
	var t = vault.t
	var up = sin(t*PI)
	w.motion.reset_ankles(w.hero)
	var rise=1.03*up
	if vault.has("wall"): rise=1.36*(1.-t)+1.64*up
	w.hero.position = w.pos(vault.from.lerp(vault.to,smoothstep(0.,1.,t)),rise)
	w.hero.rotation.y = atan2(vault.from.x-vault.to.x,vault.from.y-vault.to.y)
	for i in 2:
		var leg = w.hero.get_child(i)
		leg.rotation.x = up*(.89+.29*i)
		leg.get_child(1).rotation.x = -up*1.55
	if t>=1.:
		w.player = vault.to
		vault = {}
		w.follow()
