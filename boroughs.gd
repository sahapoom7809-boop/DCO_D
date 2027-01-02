extends RefCounted

const HUBS = [Vector2(0,-196),Vector2(196,0),Vector2(0,196),Vector2(-196,0)]
const NAMES = ["นอร์ธพอยต์","อีสต์เกต","เซาท์แบงก์","เวสต์เอนด์"]
const KINDS = ["บ้านสวน","บ้านสองชั้น","บ้านหลังใหญ่","สถานีตำรวจ","สถานีดับเพลิง","โรงพยาบาล","ซูเปอร์มาร์เก็ต","อพาร์ตเมนต์","ร้านอาหาร","โรงเรียน","ปั๊มน้ำมัน","ห้างสรรพสินค้า","ค่ายผู้รอดชีวิต","โรงกลึงโลหะ","โกดังขนส่ง"]
const PAINT = ["967653","b69978","84938a","455a6b","983b2a","acb9ad","b57b36","856459","b8b59d","a45d40","c49e70","889497","625b4c","8c7460","788681"]
const TRIM = ["435b4e","435962","705044","233d62","b3382e","28655e","536934","373f48","81382c","553931","a04128","2e5860","354745","743c2c","344757"]
# Half-width, half-depth and storeys.
const FORM = [[4,4,1],[5,4,2],[6,5,1],[6,5,2],[6,5,1],[7,6,3],[7,5,1],[6,5,3],[6,5,1],[6,5,1],[5,4,1],[7,6,1],[5,4,1],[7,6,1],[7,5,1]]
const PLAN = [1,4,7,0,3,2,6,1,1,5,2,1]
var avenues = preload("res://avenues.gd").new()
var buildings = {}
var wings = {}
var levels = {}
var cells = {}
var stairways = {}
var upper_serial = 0
var regional = true
var skyline = preload("res://skyline.gd").new()
const THEMES = ["ใจกลางมหานคร","นิคมอุตสาหกรรม","หมู่บ้านเกษตร","เมืองท่าการค้า"]
# Each lot is [east, south, use, optional storeys]. Free parcels are
# dedicated to market courts, loading aprons or working fields.
const LOTS = [
	[[-30,-20,1],[-10,-20,7,5],[10,-20,7],[30,-20,5],[50,-20,1],[70,-20,2],
	[-30,0,6],[-10,0,7],[10,0,7,5],[30,0,3],[50,0,7],[70,0,4],
	[-30,20,2],[-10,20,1],[10,20,0],[30,20,1],[50,20,6],[70,20,0]],
	[[-30,-20,14],[-10,-20,13],[30,-20,13],[-30,0,4],[-10,0,14],[10,0,13],[30,0,14],[-30,20,1],[-10,20,7],[10,20,6]],
	[[-27,-18,0],[11,-20,2],[-9,1,1],[29,0,0],[-28,20,2],[9,19,0]],
	[[-30,-20,14],[-10,-20,14],[10,-20,4],[30,-20,7],[-30,0,7],[-10,0,6],[10,0,3],[30,0,5],[-30,20,1],[-10,20,7],[10,20,1],[30,20,2]]]

func within(p,n):
	var d = p-HUBS[n]
	if not regional: return absf(d.x)<62 and absf(d.y)<35
	return d.x>[-63,-65,-37,-43][n] and d.x<[84,44,63,64][n] and d.y>[-34,-34,-31,-44][n] and d.y<34

func protected_area(p):
	if not regional: return HUBS.any(func(h):return absf(p.x-h.x)<45 and absf(p.y-h.y)<35)
	for n in 4:
		if within(p,n): return true
	return false

func district(w,n,hub):
	if n==2:
		# A winding county road branches into short farm lanes.
		w.make_road([hub+Vector2(0,-30),hub+Vector2(-1,-10),hub+Vector2(1,11),hub+Vector2(0,30)],false)
		for path in [[[-37,-10],[-21,-9],[0,-10],[20,-11],[40,-10]], [[-19,11],[0,11],[22,10],[40,10]], [[-35,30],[-18,29],[0,30],[22,30],[40,30]], [[-19,-9],[-18,9],[-19,29]]]:
			w.make_road(path.map(func(v):return hub+Vector2(v[0],v[1])),false)
	else:
		var east = 80 if n==0 else 40
		for x in range(-40,east+1,20):
			if n==1 and x==20: continue
			w.make_road([hub+Vector2(x,-30),hub+Vector2(x,30)],false)
		for z in [-30,-10,10,30]:
			w.make_road([hub+Vector2(-40,z),hub+Vector2(east,z)],false)
	for j in LOTS[n].size():
		var lot = LOTS[n][j]
		var site = hub+Vector2(lot[0],lot[1])
		build(w,site,lot[2],n,false,lot[3] if lot.size()==4 else 0)
		if n!=2 and lot[2]<13: street(w,site,j+n)
	skyline.neighborhood(w,hub,n)

var landmarks={}
var visited = {}
var target = null

func room(p):
	return cells.get(Vector2i(p.round()))

func surface(p):
	var site = room(p)
	if site!=null and levels[site].storey>0: return levels[site].root
	return p

func upstairs(p):
	var site = room(p)
	return site!=null and levels[site].storey>0

func plan_city(w):
	# Connections lead into streets, never through building lots.
	var links = [Vector2(32,-116),Vector2(105,-38),Vector2(-41,111),Vector2(-119,28)]
	for n in 4:
		var hub = HUBS[n]
		w.places.crossing(w,hub,n)
		var entry = hub-hub.normalized()*(30 if n%2==0 else 40)
		w.make_road([links[n],entry],false)
		if regional:
			district(w,n,hub)
			continue
		for x in [-40,-20,0,20,40]:
			w.make_road([hub+Vector2(x,-30),hub+Vector2(x,30)],false)
		for z in [-30,-10,10,30]:
			w.make_road([hub+Vector2(-40,z),hub+Vector2(40,z)],false)
		for j in 12:
			var site = hub+Vector2(-30+(j%4)*20,-20+int(j/4)*20)
			var kind = PLAN[(j+3*n)%12]
			build(w,site,kind,n)
			street(w,site,j+n)
	# Expand each original district with a pair of new blocks on available land.
	for n in 6:
		var placed = 0
		for ring in [24,30,36]:
			for j in 24:
				if placed==2: break
				var site = w.TOWNS[n]+(Vector2.from_angle((j*7+n)*PI/12.)*ring).round()
				var half = 5 if placed==0 else 7
				if not vacant(w,site,half): continue
				build(w,site,0 if placed==0 else [4,5,3,6,6,4][n],n%4,true)
				placed += 1
			if placed==2: break

	avenues.expand(w,self)

func vacant(w,site,r):
	if w.SITES.any(func(s):return site.distance_to(s)<r+16): return false
	if w.roofs.keys().any(func(s):return site.distance_to(s)<r+9): return false
	if buildings.keys().any(func(s):return (site-s).abs().x<r+10 and (site-s).abs().y<r+10): return false
	for x in range(-r-1,r+2):
		for z in range(-r-1,r+3):
			var at = site+Vector2(x,z)
			if not w.floor_clear(at) or w.highway.has(Vector2i(at)): return false
	return true

func street(w,site,j):
	var curb = site+Vector2(0,6.66)
	for sign_x in [-1,1]:
		w.prop(w.pos(curb+Vector2(sign_x*4.63,.02),.088),Vector3(8.24,.11,.29),"9b9987")
		for i in 3:
			w.prop(w.pos(curb+Vector2(sign_x*(3.3+i*2.2),-1.1),.075),Vector3(.072,.017,2.12),"dfd5aa")
	var lamp = site+Vector2(-8 if j%2 else 8,6)
	w.grid.set_point_solid(Vector2i(lamp))
	w.prop(w.pos(lamp,1.89),Vector3(.12,3.78,.12),"404342")
	w.prop(w.pos(lamp+Vector2(0,.6),3.77),Vector3(.13,.11,1.3),"505755")
	w.prop(w.pos(lamp+Vector2(0,1.13),3.65),Vector3(.39,.15,.64),"f6d9a0")
	for i in 5: w.prop(w.pos(curb+Vector2(0,1.1+i*.54),.079),Vector3(1.7,.018,.28),"dbd2b3")

func build(w,site,kind,n,annex=false,storeys=0,extra_floor=null):
	var form = FORM[kind]
	var high = storeys if storeys>0 else form[2] if not annex else 1
	var x = form[0]
	var z = form[1]
	var cover = Node3D.new()
	w.add_child(cover)
	cover.position = w.pos(site)
	cover.scale.y=1.22
	var data = {"root":site,"kind":kind,"x":x,"z":z,"height":high,"roof":cover,"floors":[site],"district":n}
	buildings[site] = data
	if kind<3 and high==1 and not annex:
		wings[site] = 2 if x>=6 else 2+posmod(n+int(site.x/20)+w.run_seed,2)
		data.wing = wings[site]
	for i in range(1,high):
		# Each upper floor is a sealed simulation space in the unreachable
		# corners beyond the coastline. Its address remains stable on reload.
		if extra_floor!=null:
			data.floors.append(extra_floor)
			continue
		assert(upper_serial<36)
		var corner = int(upper_serial/9)
		var pt = Vector2((225+upper_serial%3*31)*(1 if corner%2 else -1),(225+int(upper_serial/3)%3*31)*(1 if corner<2 else -1))
		upper_serial += 1
		data.floors.append(pt)
	for i in high:
		var p = data.floors[i]
		levels[p] = {"root":site,"storey":i,"kind":kind,"x":x,"z":z,"height":high}
		var bounds = Rect2i(Vector2i(p)-Vector2i(x-1,z-1),Vector2i(x*2-1,z*2-1))
		w.grid.fill_solid_region(bounds,false)
		for a in range(-x,x+1):
			for b in range(-z,z+1):
				var k = Vector2i(p)+Vector2i(a,b)
				if abs(a)==x or abs(b)==z:
					if i==0 and b==z and a==0:
						cells[k] = p
					else: w.grid.set_point_solid(k)
				else: cells[k] = p
		if i>0:
			var ceiling=Node3D.new()
			w.add_child(ceiling)
			ceiling.position=w.pos(p)
			ceiling.scale.y=1.22
			ceiling.visible=false
			w.upper_cover.append(ceiling)
			w.block(ceiling,Vector3(0,2.85,0),Vector3(x*2+.32,.18,z*2+.32),"8a8172")
			w.block(ceiling,Vector3(0,1.61,z),Vector3(x*2,2.56,.32),PAINT[kind])
			w.block(ceiling,Vector3(x,1.61,0),Vector3(.32,2.56,z*2),PAINT[kind])
		if i>0: w.prop(w.pos(p,.027),Vector3(30.9,.014,30.9),"171c1e")
		for row in range(-z,z):
			var boards = ["956d4c","896145"] if kind<3 or kind==7 else ["969586","8c8e84"]
			w.prop(w.pos(p+Vector2(0,row+.5),.058),Vector3(x*2.+.04,.07,1.002),boards[posmod(row,2)])
		w.prop(w.pos(p+Vector2(0,-z),1.745),Vector3(2*x+.32,3.49,.32),PAINT[kind])
		w.prop(w.pos(p+Vector2(-x,0),1.745),Vector3(.32,3.49,2*z),PAINT[kind])
		if p in wings:
			extension(w,p,cover,x,z,kind)
		else:
			w.prop(w.pos(p+Vector2(x,0),.3),Vector3(.32,.6,2*z),PAINT[kind])
		for side in [-1,1]:
			w.prop(w.pos(p+Vector2(side*(x+.82)*.5,z),.28),Vector3(x-.82,.56,.32),PAINT[kind])
			w.prop(w.pos(p+Vector2(side*x*.45,-z+.19),1.71),Vector3(2.06,1.09,.06),"344748")
			w.prop(w.pos(p+Vector2(side*x*.45,-z+.28),1.12),Vector3(2.29,.085,.24),"d6c4a1")
		if i>0: w.prop(w.pos(p+Vector2(0,z),.28),Vector3(1.72,.56,.32),PAINT[kind])
		if i<high-1: flight(w,p,x,z,1,data.floors[i+1])
		if i>0: flight(w,p,x,z,-1,data.floors[i-1])
		if p in landmarks:
			w.coastlands.interior(w,p,landmarks[p])
		else:
			decorate(w,p,kind,x,z,i,n)
			w.places.interior(w,p,kind,x,z,i,n)
	facade(w,cover,kind,x,z,high,n)
	skyline.exterior(w,cover,kind,x,z,high,n)

func flight(w,p,x,z,dir,dest):
	var at = p+Vector2(dir*(x-1),z-2)
	stairways[at] = {"to":dest,"dir":dir,"at":at,"room":p}
	for k in 9:
		var rise = .12+.127*(k if dir>0 else 8-k)
		w.prop(w.pos(at+Vector2(0,.85-k*.214),.09+rise*.5),Vector3(1.28,rise,.217),"826346" if k%2 else "967659")
	for k in [-1,0,1]:
		w.prop(w.pos(at+Vector2(.62*dir,k*.88),.89-k*.46*dir),Vector3(.065,1.08,.074),"383c3d")
	w.prop(w.pos(at+Vector2(.62*dir,0),1.42),Vector3(.09,.1,2.),"b38753",Vector3(dir*.49,0,0))
	w.grid.set_point_solid(Vector2i(at))
	w.grid.set_point_solid(Vector2i(at+Vector2.UP))
	w.grid.set_point_solid(Vector2i(at+Vector2.DOWN))

var loft=null

func stairs(p):
	if loft!=null:
		var outside=loft.stairs(p)
		if outside!=null: return outside
	var site = room(p)
	if site==null: return null
	var d = levels[site]
	if d.height<2: return null
	var dir = 1 if p.x>=site.x else -1
	var at = site+Vector2(dir*(d.x-1),d.z-2)
	if stairways.has(at) and p.distance_to(at)<2.08: return stairways[at]
	return null

func climb(w,flight_data):
	w.traverse.stairs_begin(w,flight_data)

func arrive(w,flight_data):
	var dest = flight_data.to
	var base_flight=flight_data.has("exit")
	var level=levels.get(dest,{})
	var base=flight_data.exit if base_flight else dest+Vector2(-flight_data.dir*(level.x-2),level.z-2)
	var landing = w.free_place(base,w.hero)
	if landing==null or (not dest in w.forts and room(landing)!=dest): return
	w.activities.stop(w)
	var from = w.player
	w.player = landing
	w.hero.position = w.pos(landing)
	w.hero.rotation.y = PI/2 if flight_data.dir==1 else -PI/2
	w.shooting = false
	w.aim_time = 0.
	for g in ([] if base_flight else w.members()):
		if g.order!="follow" or g.hp<=0 or g.in_car or from.distance_to(g.p)>4.5: continue
		var q = w.free_place(landing,g.body)
		if q!=null and room(q)==dest:
			g.p = q
			g.body.position = w.pos(q)
			g.next = q
			g.repath = 0.
	if not base_flight and level.storey>0 and not visited.has(dest):
		visited[dest] = true
		if level.kind>=3: w.spawn(dest+Vector2(0,-1))
	w.follow()
	w.notice = w.shelters[dest] if dest in w.forts else title(dest)
	w.notice_time = 2.6
	if w.auto_save: w.checkpoint()

func title(site):
	if site in landmarks: return preload("res://coastlands.gd").NAMES[landmarks[site]]
	var d = levels[site]
	if d.has("loft"): return "ห้องนอนฐาน • ชั้น 2"
	if d.root in avenues.ruin: return "บ้านร้าง"
	if d.kind==12: return avenues.GROUPS[buildings[d.root].district]
	return KINDS[d.kind]+("  •  ชั้น %d/%d"%[d.storey+1,d.height] if d.height>1 else "")

func facade(w,root,kind,x,z,count,n):
	var accent = skyline.ROOF[skyline.variety(Vector2(root.position.x,root.position.z),n)] if kind<3 else TRIM[kind]
	var paint = skyline.SIDING[skyline.variety(Vector2(root.position.x,root.position.z),n)] if kind<3 else PAINT[kind]
	if kind==7:
		var style = skyline.variety(Vector2(root.position.x,root.position.z),n)
		paint = ["856459","8d8373","6b766d","977969","9a9086"][style]
		accent = ["343f42","385661","4b4640","5a4b41","415151"][style]
	var public_site = kind>=3 and kind<=6
	var site = Vector2(root.position.x,root.position.z)
	var sash = false
	for s in [-1,1]:
		w.block(root,Vector3(.801*s,1.21,z+.17),Vector3(.148,2.46,.26),accent)
		w.block(root,Vector3(s*x,1.46,-z),Vector3(.39,2.94,.38),accent)
	w.block(root,Vector3(0,2.31,z+.18),Vector3(1.81,.21,.28),accent)
	w.block(root,Vector3(0,2.43,z+.51),Vector3(2.54,.115,1.08),accent).rotation.x=.12
	w.block(root,Vector3(0,2.83,-z),Vector3(x*2+.4,.19,.33),accent)
	for i in count:
		var base = i*2.88
		if i>0:
			w.block(root,Vector3(0,base+1.43,0),Vector3(x*2,2.86,z*2),paint)
		else:
			if not wings.has(Vector2(root.position.x,root.position.z)):
				w.block(root,Vector3(x,1.7,0),Vector3(.32,2.34,z*2),paint)
			for s in [-1,1]:
				w.block(root,Vector3(s*(x+.82)*.5,1.68,z),Vector3(x-.82,2.31,.32),paint)
			w.block(root,Vector3(0,2.63,z),Vector3(1.76,.55,.32),accent)
		for j in range(-x+2,x,3):
			if i==0 and abs(j)<2: continue
			if i==0 and kind<8 and not sash and abs(j)>=2 and not w.grid.is_point_solid(Vector2i(site+Vector2(j,z-1))):
				var point = site+Vector2(j,z)
				w.openings.add(w,point,true)
				w.prop(w.pos(point+Vector2(0,.245),1.51),Vector3(1.69,1.41,.082),"142124")
				w.prop(w.pos(point+Vector2(0,.31),.83),Vector3(1.94,.095,.36),"cfb695")
				sash = true
				continue
			var panel = w.block(root,Vector3(j,base+1.51,z+.2),Vector3(1.91,1.46,.1),"253e43")
			if (j+i+n)%4==0: panel.material_override = w.glass
			for h in [-.73,.73]: w.block(panel,Vector3(0,h,.04),Vector3(2.04,.1,.24),"dbc9aa")
			w.block(panel,Vector3(0,0,.07),Vector3(.068,1.46,.07),"bdb290")
		for j in range(-z+2,z,3):
			if j>=0 and wings.has(Vector2(root.position.x,root.position.z)): continue
			w.block(root,Vector3(x+.21,base+1.56,j),Vector3(.09,1.35,1.74),"283739")
			w.block(root,Vector3(x+.25,base+.84,j),Vector3(.24,.1,1.81),"c3b694")
		w.block(root,Vector3(0,base+2.85,0),Vector3(x*2+.51,.18,z*2+.55),accent)
		for s in [-1,1]: w.block(root,Vector3(s*x,base+1.41,z+.19),Vector3(.31,2.84,.32),accent)
	var top = count*2.88
	if kind<=2:
		for s in [-1,1]:
			var pitch = .31 if n%2 else .42
			w.block(root,Vector3(0,top+z*tan(pitch)/2,s*z*.5),Vector3(x*2+.65,.19,(z+.67)/cos(pitch)),accent).rotation.x = s*pitch
			for j in range(-x,x+1):
				w.block(root,Vector3(j,top+.096+z*tan(pitch)/2,s*z*.5),Vector3(.045,.062,(z+.67)/cos(pitch)),"5e6057").rotation.x = s*pitch
			for j in range(-z,z):
				var h = maxf(.1,(z-absf(j+.5))*tan(pitch))
				w.block(root,Vector3(x*s,top+h*.5,j+.5),Vector3(.22,h,1.02),paint)
		w.block(root,Vector3(-x*.63,top+.71,1.64),Vector3(.82,2.46,.83),"84533b")
	else:
		for side in [-1,1]:
			w.block(root,Vector3(0,top+.2,z*side),Vector3(x*2,.39,.15),paint)
			w.block(root,Vector3(x*side,top+.2,0),Vector3(.15,.39,z*2),paint)
		for j in 2:
			var ac = w.block(root,Vector3(-x+1.81+j*2.25,top+.49,-1.44),Vector3(1.94,.85,1.6),"828781")
			w.oval(ac,Vector3(0,.45,0),Vector3(1.27,.05,1.27),"293336")
			for k in 6: w.block(ac,Vector3(0,.48,k*.19-.48),Vector3(1.14,.043,.06),"9fa49a")
	if kind>=13: return
	if kind>=8:
		avenues.facade(w,root,kind,x,z,top,n)
	elif public_site or kind==7:
		w.block(root,Vector3(0,2.94,z+.42),Vector3(7.06,1.18,.31),accent)
		w.district_art.sign_text(w,root,KINDS[kind],Vector3(0,2.95,z+.61),.009)
		w.block(root,Vector3(0,2.3,z+.87),Vector3(7.49,.11,1.77),"c9b899")
		if kind==5:
			for dim in [Vector3(1.4,.12,4.64),Vector3(4.64,.13,1.4)]:
				w.block(root,Vector3(1.6,top+.18,1.),dim,"b83227")
		if kind==4:
			for side in [-1,1]:
				for i in 12: w.block(root,Vector3(side*3.5,.15+.19*i,z+.36),Vector3(3.74,.18,.12),"a1412c" if i not in [6,7] else "476063")
		if kind==3:
			w.block(root,Vector3(3.,top+1.68,1.),Vector3(.08,3.4,.08),"526569")
			for h in [2.34,2.77,3.17]: w.block(root,Vector3(3.,top+h,1.),Vector3(1.19,.05,.05),"7a7d72")
	elif site not in landmarks:
		w.homes.porch(w,root,x,z,top,posmod(n+kind+int(root.position.x),3))

func extension(w,p,root,x,z,kind):
	var span = wings[p]
	var edge = x+span
	var depth = z if z==4 else z-1
	var paint = skyline.SIDING[skyline.variety(Vector2(root.position.x,root.position.z),buildings[p].district)] if kind<3 else PAINT[kind]
	var trim = TRIM[kind]
	for a in range(x,edge+1):
		for b in range(depth+1):
			var cell = Vector2i(p)+Vector2i(a,b)
			var boundary = a==edge or b==0 or b==depth
			w.grid.set_point_solid(cell,boundary)
			if not boundary: cells[cell] = p
	w.prop(w.pos(p+Vector2(x,-z*.5),1.43),Vector3(.32,2.86,z),paint)
	if z>depth: w.prop(w.pos(p+Vector2(x,z-.5),1.43),Vector3(.32,2.86,1.),paint)
	for b in depth:
		w.prop(w.pos(p+Vector2(x+span*.5,b+.5),.058),Vector3(span,.07,.99),"8e633e" if b%2 else "986a47")
	for b in [0,depth]:
		w.prop(w.pos(p+Vector2(x+span*.5,b),.30),Vector3(span+.16,.6,.32),paint)
		w.block(root,Vector3(x+span*.5,1.66,b),Vector3(span+.16,2.26,.32),paint)
	w.prop(w.pos(p+Vector2(edge,depth*.5),.3),Vector3(.32,.6,depth),paint)
	w.block(root,Vector3(edge,1.66,depth*.5),Vector3(.32,2.26,depth),paint)
	for j in [1,2,3]:
		w.block(root,Vector3(edge+.19,1.54,j),Vector3(.094,1.61,.86),"314349")
		w.block(root,Vector3(edge+.24,.74,j),Vector3(.23,.098,.97),"dfd2b7")
	for sign_x in [-1,1]:
		w.block(root,Vector3(x+span*.45,3.12,2+sign_x),Vector3(span+1.04,.16,2.61),trim).rotation.x = sign_x*.39
		for j in 5:
			var h = (2-j*.4)*.41
			w.block(root,Vector3(edge,2.76+h*.5,2+sign_x*(j+.5)*.4),Vector3(.24,h,.411),paint)
	# Study and laundry wings share an open passage into the lounge.
	if span==3:
		desk(w,p+Vector2(edge-1,1),true)
		fixture(w,p,edge-1,3,"DRAWERS",{"Parts":2,"Coffee":1})
	else:
		fixture(w,p,edge-1,1,"PANTRY",{"Snack":1,"Food":1})
		w.prop(w.pos(p+Vector2(edge-1,1),1.09),Vector3(.62,.25,.51),"c6bc99",Vector3.ZERO,true)
	w.prop(w.pos(p+Vector2(x+.33,2.04),.112),Vector3(1.19,.029,2.3),"5f8778")

func fixture(w,p,x,z,kind,goods):
	var key = p+Vector2(x,z)
	w.furnish(p,Vector2(x,z),kind)
	w.caches[key].items = goods

func divide(w,p,x,z,horizontal):
	var q = p+Vector2(x,z)
	w.grid.set_point_solid(Vector2i(q))
	var dims = Vector3(1.02,.54,.21) if horizontal else Vector3(.21,.54,1.02)
	w.prop(w.pos(q,.36),dims,"b9ae92")
	var wall = w.block(w,w.pos(q,1.49),Vector3(dims.x,1.75,dims.z),"9d9c88")
	var axis = Vector2.RIGHT if horizontal else Vector2.DOWN
	w.interior_walls.append([q-axis*.49,wall,q+axis*.49])
	w.prop(w.pos(q,.642),Vector3(dims.x,.06,dims.z),"51433a")

func bed(w,p,hospital):
	if not hospital:
		w.rig.low[Vector2i(p)]=1.17
		w.rig.low[Vector2i(p)+Vector2i.DOWN]=.85
	for i in [0,1]:
		w.grid.set_point_solid(Vector2i(p+Vector2(0,i)))
		w.prop(w.pos(p+Vector2(0,i),.39),Vector3(1.15,.53,.995),"dad5c1")
		w.prop(w.pos(p+Vector2(0,i),.18),Vector3(1.18,.16,1.),"65594a")
	w.prop(w.pos(p+Vector2(0,-.42),.63),Vector3(1.22,1.06,.09),"947552")
	w.prop(w.pos(p,.73),Vector3(.87,.22,.58),"f0e5d2",Vector3.ZERO,true)
	w.prop(w.pos(p+Vector2(0,.92),.69),Vector3(1.17,.12,1.21),"719e9d" if hospital else "6d4042")
	if hospital:
		w.prop(w.pos(p+Vector2(.54,.1),1.1),Vector3(.04,2.08,.04),"929994")
		w.prop(w.pos(p+Vector2(.46,.11),1.84),Vector3(.22,.3,.1),"b0d4c6")
		for sign_x in [-.6,.6]: w.prop(w.pos(p+Vector2(sign_x,.53),.77),Vector3(.044,.21,1.33),"a2a497")

func desk(w,p,monitor):
	if not monitor: w.rig.low[Vector2i(p)]=1.2
	w.grid.set_point_solid(Vector2i(p))
	w.prop(w.pos(p,.866),Vector3(1.12,.1,.83),"896344")
	for x in [-.45,.45]:
		for z in [-.32,.32]: w.prop(w.pos(p+Vector2(x,z),.48),Vector3(.069,.74,.069),"584736")
	w.prop(w.pos(p+Vector2(-.13,.21),.921),Vector3(.34,.02,.28),"dfd3b6",Vector3(0,.15,0))
	if monitor:
		w.prop(w.pos(p+Vector2(0,-.14),1.12),Vector3(.086,.44,.092),"22272b")
		w.prop(w.pos(p+Vector2(0,-.17),1.31),Vector3(.73,.46,.08),"233037")
		w.prop(w.pos(p+Vector2(0,-.12),1.31),Vector3(.68,.4,.02),"5d8580")

func decorate(w,p,kind,x,z,storey,n):
	var back = 1-z
	var left = 1-x
	var right = x-1
	var light = OmniLight3D.new()
	w.add_child(light)
	light.position = w.pos(p,2.38)
	light.light_color = Color("ffda99" if kind<3 else "d1e9f5")
	light.omni_range = 6.8
	light.light_energy = 1.34
	if kind>=13:
		skyline.workshop(w,p,kind,z)
		return
	if kind>=8:
		avenues.interior(w,p,kind,x,z)
		return
	if kind<3 or kind==7:
		# The central aisle connects bedroom, bathroom, kitchen and lounge.
		for side in [-1,1]:
			for a in range(1,x):
				if a!=2: divide(w,p,a*side,0,true)
			for j in range(back,0): divide(w,p,side,j,false)
		var wide = x>4
		bed(w,p+Vector2(left,back),false)
		if x>5: bed(w,p+Vector2(left+1,back),false)
		fixture(w,p,-2,back,"ตู้เสื้อผ้า" if wide else "NIGHTSTAND",{"Bandage":1,"Alarm":1} if storey else {"Alarm":1,"Bandage":1})
		fixture(w,p,right,back,"VANITY",{"Bandage":2,"Medkit":1})
		for a in range(2,x):
			for b in range(back,0):
				w.prop(w.pos(p+Vector2(a,b),.105),Vector3(.982,.022,.982),"86a4a2" if (a+b)%2 else "6e8c89")
		w.grid.set_point_solid(Vector2i(p+Vector2(right,-1)))
		w.prop(w.pos(p+Vector2(right+.24,-1),.61),Vector3(.28,.96,.53),"e3dccb")
		w.prop(w.pos(p+Vector2(right,-1),.41),Vector3(.87,.59,.61),"eee7d8",Vector3.ZERO,true)
		w.prop(w.pos(p+Vector2(right,-1),.66),Vector3(.52,.11,.39),"64787a",Vector3.ZERO,true)
		w.prop(w.pos(p+Vector2(right,back),.98),Vector3(.76,.2,.61),"dbdace",Vector3.ZERO,true)
		w.prop(w.pos(p+Vector2(right,back),1.04),Vector3(.53,.125,.44),"64797e",Vector3.ZERO,true)
		w.prop(w.pos(p+Vector2(2,back-.54),1.26),Vector3(.04,2.26,.045),"afb1a8")
		w.prop(w.pos(p+Vector2(2,back-.36),2.39),Vector3(.28,.08,.36),"adb4a6")
		if storey==0:
			fixture(w,p,left,1,"FRIDGE",{"Water":1,"Food":2})
			var hob = Vector2(left+1,1) if wide else Vector2(left,2)
			fixture(w,p,hob.x,hob.y,"PANTRY",{"Coffee":1,"Snack":1})
			for a in [-.21,.21]:
				w.prop(w.pos(p+hob+Vector2(a,0),1.),Vector3(.32,.06,.32),"242d2f",Vector3.ZERO,true)
		else:
			fixture(w,p,-2,z-1,"ENDTABLE",{"Alarm":1,"Coffee":1})
		if wide: desk(w,p+Vector2(-1 if storey>0 else -2,2),storey>0)
		else: desk(w,p+Vector2(-1,2),false)
		w.prop(w.pos(p+Vector2(1.7,2),.107),Vector3(2.94,.02,2.43),"944936" if (n+storey)%2 else "406156")
		for j in [2,3]:
			var q = p+Vector2(1 if x==4 and storey==0 and levels[p].height>1 else 3 if x>5 else 2,j)
			w.grid.set_point_solid(Vector2i(q))
			w.prop(w.pos(q,.39),Vector3(.88,.56,.99),"4c665c")
			w.prop(w.pos(q+Vector2(.37,0),.77),Vector3(.21,.84,1.),"375549")
		if x>=6: fixture(w,p,1,3,"ENDTABLE",{"Snack":1,"Alarm":1})
		return
	if kind==6:
		for a in [-5,-3,0,3,5]:
			for b in range(-2,2):
				if a==0: continue
				var q = p+Vector2(a,b)
				w.grid.set_point_solid(Vector2i(q))
				w.prop(w.pos(q,.83),Vector3(.075,1.44,1.),"516268")
				for h in [.32,.86,1.41]:
					w.prop(w.pos(q,h),Vector3(.88,.069,.99),"8b9284")
					for k in 3:
						if posmod(a*4+b+k+int(h*10),5)==0: continue
						w.prop(w.pos(q+Vector2(.202,.31*k-.31),h+.16),Vector3(.24,.28,.23),["c79e43","9f4933","e3d6ab","769692"][posmod(a+b+k,4)])
			if a!=0: fixture(w,p,a,2,"ชั้นสินค้า",{"Snack":2,"Coffee":1} if a>0 else {"Water":2,"Food":1})
		for a in [-4,0,4]: fixture(w,p,a,back,"FRIDGE",{"Food":2,"Water":1})
		for a in [-2,2]: desk(w,p+Vector2(a,3),true)
		return
	if kind==3:
		police(w,p,storey)
		return
	# A counter separates the public entrance and the staff area.
	for a in range(left,right+1):
		if abs(a) in [0,3]: continue
		if abs(a)<3: desk(w,p+Vector2(a,1),abs(a)==2)
		else: divide(w,p,a,1,true)
	match kind:
		4:
			for a in [left,-2,2,right]:
				fixture(w,p,a,-1 if abs(a)==right else back,"TOOLBOX",{"Axe":1,"Parts":3} if a<0 else {"Crowbar":1,"Medkit":1})
			for side in [-1,1]:
				for b in [-2,-1,0]:
					var q = p+Vector2(side*4,b)
					w.grid.set_point_solid(Vector2i(q))
					for h in [.25,.54,.83]:
						w.prop(w.pos(q,h),Vector3(.85,.28,.86),"b3422c",Vector3.ZERO,true)
				w.prop(w.pos(p+Vector2(side*4.6,3),1.57),Vector3(.091,2.97,.091),"b99c57")
				w.grid.set_point_solid(Vector2i(p+Vector2(side*5,3)))
		5:
			for a in [-5,-2,2,5]:
				bed(w,p+Vector2(a,-2),true)
				fixture(w,p,a,back,"MEDICINE",{"Medkit":2,"Bandage":2} if storey!=1 else {"Water":2,"Bandage":3})
			for a in [-4,4]:
				for j in range(back,-1): divide(w,p,a,j,false)
			fixture(w,p,0,back,"ตู้เวชภัณฑ์",{"Bandage":3,"Medkit":2})

func draw(w,rect,origin,scale_px):
	for p in buildings:
		var b = buildings[p]
		if b.kind==12 and p not in w.outskirts.discovered: continue
		if p in landmarks:
			if p not in w.coastlands.found: continue
			if w.map_open:
				var at=origin+p*scale_px
				if rect.grow(-6).has_point(at):
					w.hud.draw_circle(at,5,Color("ffcd74"))
					var label=(at+Vector2(-68,-12)).clamp(rect.position+Vector2(3,17),rect.end-Vector2(140,4))
					w.journey.chat.fit(w,label,title(p),136,14,Color("ffe6ad"))
				continue
		if w.map_open and (not w.frontier.known(w,p) or b.kind not in [3,5]): continue
		var q = origin+p*scale_px
		if not rect.grow(-9).has_point(q): continue
		var half = Vector2(b.x,b.z)*scale_px
		var tint = ["b9ac8e","c3b190","e2c59f","70bdff","ff795c","94ffcc","ffda67","c2b2da","f69764","c3b0ff","85d6ea","e8ca83","68f3d8","d98754","97adc2"][b.kind]
		w.hud.draw_rect(Rect2(q-half,half*2).intersection(rect),Color(tint))
		if b.kind in [3,4,5,6] and (w.map_open or rect.grow(-24).has_point(q)):
			w.label_at(q+Vector2(-5,5),["P","F","H","S"][b.kind-3],14,Color.WHITE)
	if w.map_open:
		for n in 4:
			if not w.frontier.known(w,HUBS[n]): continue
			var offset = Vector2(-47,35 if n==2 else -32)
			w.label_at(origin+HUBS[n]*scale_px+offset,NAMES[n]+(" • "+["มหานคร","โรงงาน","ชนบท","เมืองท่า"][n] if regional else ""),16,Color("ffe8c3"))
		var mid = w.hud.size/2
		w.label_at(mid+Vector2(359,0),"P  ตำรวจ    H  โรงพยาบาล",17,Color("a6ddc5"))
		
	if target!=null:
		var pin_pos = origin+target*scale_px
		if rect.grow(-12).has_point(pin_pos):
			w.hud.draw_arc(pin_pos,11,0,TAU,30,Color("fdf6ac"),2.2,true)

func mark(w,point):
	var goal = (point-w.hud.size/2)/w.frontier.SCALE
	var best = null
	var distance = 12.
	for i in 2:
		var center=w.crossings.ISLES[i]
		if goal.distance_to(center)<10. and w.frontier.known(w,center):
			var dest=w.crossings.rooms[4*i]
			target=null if target==dest else dest
			w.notice="ยกเลิกหมุด" if target==null else w.crossings.NAMES[i]+" • ใช้สะพานทางใต้ของเกาะ"
			w.notice_time=3.
			return
	for site in buildings:
		if site in landmarks:
			if site not in w.coastlands.found: continue
		elif buildings[site].kind==12 or not w.frontier.known(w,site): continue
		var d = goal.distance_to(site)
		if d<distance:
			best = site
			distance = d
	if best!=null:
		target = null if target==best else best
		w.notice = "ยกเลิกหมุด" if target==null else "ปักหมุด  •  "+title(target)
		w.notice_time = 2.2

func police(w,p,storey):
	# Keep the central corridor and both stair approaches clear.
	for side in [-1,1]:
		var jail = side<0 and storey==0
		for j in range(-4,0): divide(w,p,2*side,j,false)
		for x in [2,4,5]:
			var tile = p+Vector2(side*x,0)
			if jail:
				w.grid.set_point_solid(Vector2i(tile))
				for i in 6: w.prop(w.pos(tile+Vector2(i/6.-.42,0),1.23),Vector3(.048,2.31,.063),"313f45")
				for h in [.2,1.2,2.33]: w.prop(w.pos(tile,h),Vector3(1.,.067,.075),"536262")
			else: divide(w,p,side*x,0,true)
		var gate = p+Vector2(side*3,0)
		w.openings.add(w,gate,false)
		w.prop(w.pos(gate,2.39),Vector3(1.81,.38,.14),"273837")
		w.district_art.sign_text(w,w,("ห้องขัง" if jail else "ห้องสอบสวน" if side<0 else "คลังอาวุธ" if storey==0 else "ของกลาง"),w.pos(gate+Vector2(0,.08),2.39),.0037)
		for x in [1,2]: desk(w,p+Vector2(side*x,1),x==1)
	if storey==0:
		# Wall-mounted washbasin beside the cell's existing cot and toilet.
		var basin=p+Vector2(-5,-4)
		w.grid.set_point_solid(Vector2i(basin))
		w.prop(w.pos(basin+Vector2(0,-.18),.84),Vector3(.75,.21,.54),"899698")
		w.prop(w.pos(basin+Vector2(0,-.18),.95),Vector3(.54,.03,.34),"465e63",Vector3.ZERO,true)
		w.prop(w.pos(basin+Vector2(0,-.4),1.05),Vector3(.06,.3,.05),"56686d")
		w.prop(w.pos(basin+Vector2(0,-.32),1.18),Vector3(.055,.06,.21),"aabac0")
	else:
		for x in [-5,-4]: fixture(w,p,x,-4,"DRAWERS",{"Bandage":2,"Alarm":1})
	fixture(w,p,5,-4,"AMMO",{"Vest":1,"Helmet":1,"Pistol rounds":12})
	fixture(w,p,4,-4,"GUN LOCKER",{"Pistol":1,"Pistol rounds":12})
	fixture(w,p,5,-1,"GUN LOCKER",{"Shotgun":1,"Shells":6} if storey==0 else {"Rifle":1,"Rifle rounds":12})
	for z in [-3,-2]:
		var q = p+Vector2(5,z)
		w.grid.set_point_solid(Vector2i(q))
		w.prop(w.pos(q,1.),Vector3(.16,1.9,1.),"475458")
		for k in 3:
			var a = q+Vector2(-.18,k*.29-.28)
			w.prop(w.pos(a,1.23),Vector3(.06,1.2,.065),"1c2225")
			w.prop(w.pos(a,.72),Vector3(.13,.57,.15),"784831")
			w.prop(w.pos(a,1.04),Vector3(.09,.13,.32),"24272b")
	if storey:
		desk(w,p+Vector2(-4,-2),true)
		desk(w,p+Vector2(-4,-1),false)
	else:
		for z in [-2,-1]:
			var q = p+Vector2(-5,z)
			w.grid.set_point_solid(Vector2i(q))
			w.prop(w.pos(q,.36),Vector3(.85,.49,.99),"626966")
			w.prop(w.pos(q,.64),Vector3(.82,.1,.99),"9a916b")
		var wc = p+Vector2(-3,-4)
		w.grid.set_point_solid(Vector2i(wc))
		w.prop(w.pos(wc,.35),Vector3(.52,.48,.7),"dddacf",Vector3.ZERO,true)
		w.prop(w.pos(wc+Vector2(0,-.28),.64),Vector3(.56,.6,.21),"ebe8dc")
