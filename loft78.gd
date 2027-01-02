extends RefCounted

# As with town buildings, simulate each upper room on an isolated grid.
# The addresses are fixed so old saves never shift the town's floor IDs.
const ADDRESSES={3:Vector2(-332,332),6:Vector2(332,332),11:Vector2(332,-332)}
var lamps={}
var rooms={}
var up={}
var down={}

func build(w):
	w.city.loft=self
	for i in ADDRESSES:
		if i>=w.SITES.size(): continue
		var site=w.SITES[i]
		var p=ADDRESSES[i]
		rooms[site]=p
		var entry=site+Vector2(-3,-4)
		var landing=p+Vector2(-2,0)
		up[site]={"at":entry,"room":site,"to":p,"dir":1,"exit":landing}
		down[p]={"at":p+Vector2(-3,0),"room":p,"to":site,"dir":-1,"exit":entry+Vector2.LEFT}
		w.city.levels[p]={"root":site,"storey":1,"kind":0,"x":4,"z":2,"height":2,"loft":true}
		for x in range(-4,5):
			for z in range(-2,3):
				var cell=Vector2i(p)+Vector2i(x,z)
				var wall=absi(x)==4 or absi(z)==2
				w.grid.set_point_solid(cell,wall)
				if not wall: w.city.cells[cell]=p
		w.city.flight(w,p,4,2,-1,site)
		w.city.stairways[down[p].at]=down[p]
		exterior(w,site,entry)
		interior(w,p)

func exterior(w,site,entry):
	var roof=w.forts[site].roof
	var t=Node3D.new()
	roof.add_child(t)
	t.position=Vector3(2,2.53,-4)
	w.block(t,Vector3(0,1.32,0),Vector3(8.16,3.54,4.15),"947d60")
	for s in [-1,1]:
		for x in [-3.97,3.97]:
			w.block(t,Vector3(x,1.48,s*2.04),Vector3(.29,3.32,.27),"433933")
		for x in [-2.52,0,2.52]:
			window(w,t,Vector3(x,1.64,2.09*s))
		for h in [.08,2.96]:
			w.block(t,Vector3(0,h,2.09*s),Vector3(8.35,.18,.21),"51473c")
	w.block(t,Vector3(-4.1,1.22,-1.08),Vector3(.12,2.46,1.24),"483b32")
	w.block(t,Vector3(-4.19,1.19,-1.08),Vector3(.08,2.25,1.03),"38534d")
	w.block(t,Vector3(0,3.13,0),Vector3(8.77,.21,4.67),"445b56")
	for n in 21:
		w.block(t,Vector3(-4.2+.42*n,3.25,0),Vector3(.054,.065,4.68),"72857e")
	for j in 3: w.grid.set_point_solid(Vector2i(entry+Vector2(0,j-1)))
	for j in 14:
		var q=entry+Vector2(0,1.62-j*.218)
		var h=.26*(j+1)
		w.prop(w.pos(q,h-.055),Vector3(1.65,.126,.24),"9f7448")
		if j%3==0: w.prop(w.pos(q+Vector2(-.76,0),h+.43),Vector3(.075,.94,.075),"354343")
	for side in [-1,1]:
		w.prop(w.pos(entry+Vector2(side*.75,.2),1.74),Vector3(.112,.16,4.68),"42372d",Vector3(.873,0,0))
	w.prop(w.pos(entry+Vector2(-.76,.2),2.84),Vector3(.097,.11,4.59),"494139",Vector3(.873,0,0))
	w.prop(w.pos(entry+Vector2(.12,-1.39),3.65),Vector3(1.96,.14,.72),"69533f")

func window(w,t,at):
	w.block(t,at,Vector3(1.63,1.35,.088),"d7b989")
	w.block(t,at,Vector3(1.47,1.18,.112),"2e4549")
	for size in [Vector3(.054,1.2,.146),Vector3(1.5,.055,.146)]:
		w.block(t,at,size,"bca97e")

func interior(w,p):
	var t=Node3D.new()
	w.add_child(t)
	t.position=w.pos(p)
	var cover=Node3D.new()
	t.add_child(cover)
	cover.hide()
	w.upper_cover.append(cover)
	var backdrop=w.block(t,Vector3(0,.016,0),Vector3(58,.045,54),"141f24")
	var matte=StandardMaterial3D.new()
	matte.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	matte.albedo_color=Color("121c20")
	backdrop.material_override=matte
	w.block(t,Vector3(0,.21,2),Vector3(8.25,.42,.23),"604731")
	w.block(t,Vector3(4,.21,0),Vector3(.23,.42,4.18),"604731")
	w.block(t,Vector3(0,.44,2),Vector3(8.31,.065,.28),"b58f62")
	w.block(t,Vector3(4,.44,0),Vector3(.28,.065,4.2),"b58f62")
	for j in 12:
		w.block(t,Vector3(0,.04,-1.83+j/3.),Vector3(8,.08,.334),"916949" if j%2 else "835d40")
	w.block(t,Vector3(0,1.6,-2),Vector3(8.25,3.2,.23),"a49b81")
	w.block(t,Vector3(-4,1.6,0),Vector3(.23,3.2,4.18),"797967")
	w.block(cover,Vector3(0,1.6,2),Vector3(8.25,3.2,.23),"a49b81")
	w.block(cover,Vector3(4,1.6,0),Vector3(.23,3.2,4.18),"797967")
	w.block(cover,Vector3(0,3.24,0),Vector3(8.3,.14,4.3),"b6ab92")
	for x in [-2.52,0,2.52]:
		window(w,t,Vector3(x,1.68,-1.84))
	# A wall map with wood battens, district lines and two pinned notes.
	w.block(t,Vector3(3.83,1.64,0),Vector3(.08,1.41,2.23),"69472f")
	w.block(t,Vector3(3.78,1.64,0),Vector3(.035,1.26,2.07),"b6ac83")
	for j in 4:
		w.block(t,Vector3(3.75,1.27+j*.23,0),Vector3(.021,.027,1.93),"547974").rotation.x=.15-j*.1
		w.block(t,Vector3(3.74,1.64,-.81+j*.45),Vector3(.022,1.12,.031),"765545").rotation.x=-.2+j*.09
	for j in [-1,1]:
		w.block(t,Vector3(3.71,1.69+j*.19,j*.6),Vector3(.021,.29,.24),"e4d097").rotation.x=.16*j
		w.oval(t,Vector3(3.68,1.79+j*.19,j*.6),Vector3(.06,.06,.06),"a32f2c")
	w.block(t,Vector3(0,.095,.38),Vector3(2.67,.02,1.41),"704138")
	for side in [-1,1]:
		w.block(t,Vector3(0,.11,.38+side*.59),Vector3(2.57,.015,.048),"c5a776")
	var bed=Node3D.new()
	t.add_child(bed)
	bed.position=Vector3(2.86,.09,-1)
	bed.rotation.y=PI
	for n in [1,2]: w.rooms.bunk(w,bed,n,0.,false)
	for x in [-.9,.9]:
		for z in [-.36,.36]: w.block(bed,Vector3(x,.91,z),Vector3(.07,1.8,.07),"394243")
	for j in 5: w.block(bed,Vector3(.68,.31+j*.26,.45),Vector3(.39,.047,.074),"af976e")
	for x in [1,2,3]: w.grid.set_point_solid(Vector2i(p+Vector2(x,-1)))
	for x in [-1,0]:
		w.grid.set_point_solid(Vector2i(p+Vector2(x,-1)))
		w.block(t,Vector3(x,.52,-1.42),Vector3(.98,.9,.79),"554435")
		for h in [.27,.56,.84]:
			w.block(t,Vector3(x,h,-1.01),Vector3(.92,.24,.05),"9e7754")
			w.block(t,Vector3(x,h,-.96),Vector3(.21,.044,.063),"d8b377")
	w.block(t,Vector3(-.63,.99,-1.34),Vector3(.63,.04,.41),"e2d3ad")
	w.drum(t,Vector3(.21,1.23,-1.31),.07,.51,"343732")
	w.drum(t,Vector3(.21,1.53,-1.31),.23,.27,"e4bb78",.14)

	var lamp=OmniLight3D.new()
	t.add_child(lamp)
	lamp.position=Vector3(.21,1.57,-1.02)
	lamp.light_color=Color("ffcb8a")
	lamp.light_energy=1.18
	lamp.omni_range=5.
	lamp.hide()
	lamps[p]=lamp

func light(w):
	for room in lamps:
		lamps[room].visible=rooms.get(w.camp)==room and w.current_room==room and w.ops.powered()

func stairs(p):
	for flight in up.values():
		var v=p-flight.at
		if v.x<-.65 and v.length()<1.94: return flight
	return null

func at_bed(w,p):
	return rooms.has(w.camp) and p.distance_to(rooms[w.camp]+Vector2(2.5,0))<1.05

func escort(w,g,dt):
	if g.in_car or g.hp<=0 or g.order=="wait" or g.life.has("trip"): return false
	var here=w.city.room(g.p)
	var dest=w.city.room(w.player)
	var flight=null
	if here in down:
		if g.order=="follow" and dest==here: return false
		flight=down[here]
	elif dest in down and g.order=="follow" and not w.city.upstairs(g.p):
		flight=up[down[dest].to]
	if flight==null: return false
	var start=flight.at+Vector2.LEFT*flight.dir
	g.task="เดินไปบันได"
	if not w.go_to(g,start,dt,4.3,.92): return true
	var q=w.free_place(flight.exit,g.body)
	if q==null or (flight.dir>0 and w.city.room(q)!=flight.to): return true
	g.p=q
	g.next=q
	g.repath=0.
	g.body.position=w.pos(q)
	return true
