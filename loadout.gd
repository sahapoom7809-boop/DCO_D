extends RefCounted

# Root of both firearms is the trigger hand. Support grips and muzzle are
# evaluated in that local frame, including while reloading or recoiling.
func arm(w,body):
	var gun = Node3D.new()
	body.add_child(gun)
	gun.name = "Gun"
	for key in w.stock.GUNS:
		if body.get_meta("survivor_id",-1)!=0 and key!="Rifle": continue
		var piece = Node3D.new()
		gun.add_child(piece)
		piece.name = key
		piece.visible = key=="Rifle"
		w.armory.gun(w,piece,key)
	gun.set_meta("kick",0.)
	gun.visible = false
	if body!=w.hero and body.get_meta("survivor_id",0)>0:
		var spare = gun.get_node("Rifle").duplicate()
		body.add_child(spare)
		spare.name = "Slung"
		mount(w,spare,"Rifle")

func mount(w,node,key):
	# Back mounts slope across the pack. Belt weapons point down in a sheath.
	if key=="Hammer":
		node.position = Vector3(.274,.855,.068)
		node.rotation = Vector3(1.33,-.17,1.52)
		w.block(node,Vector3(0,0,-.30),Vector3(.121,.10,.066),"5a3925")
		return
	if key in ["Machete","Cleaver"]:
		node.position = Vector3(.284,.973,.075)
		node.rotation = Vector3(-1.92,.23,.1)
		w.block(node,Vector3(0,0,-.389),Vector3(.143,.067,.57),"5a3925")
		return
	if key in ["Pistol","Knife","Revolver"]:
		node.position = Vector3(.223*node.get_parent().get_meta("shape")[3],.927,.056)
		node.basis = Basis(Vector3.RIGHT,-1.52)*Basis(Vector3.FORWARD,PI/2)
		var len = .396 if key=="Knife" else .184
		w.block(node,Vector3(0,.015 if key=="Knife" else .062,-len*.5-.035),Vector3(.103,.092,len),"43352a")
		w.block(node,Vector3(0,.026,-.053),Vector3(.108,.114,.058),"67472d")
		return
	var rifle = key in ["Rifle","Shotgun","SMG","DMR"]
	var angle = -.592 if rifle else {"Saber":-.53,"Sledge":-.49,"Baton":-.75,"Bat":-.58,"Crowbar":-.38,"Spade":-.22,"Pipe":-.85,"Axe":-.54}[key]
	node.basis = Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,PI/2)
	node.position = Vector3(-.068,1.006,.463) if rifle else Vector3(-.222,.843,.47)
	if key=="Axe":
		node.position.x += .044
		node.position.y -= .056
	# Leather loops are attached to the same rigid frame as the carried tool.
	for offset in ([-.13,.226] if rifle else [.208,.56]):
		var local = Vector3(0,.059 if rifle else 0,-offset)
		w.block(node,local,Vector3(.114,.142,.055),"5a3d28")
		w.block(node,local+Vector3(.0,.071,.0),Vector3(.077,.013,.033),"c39454")

# Belt sheaths follow the pelvis. Shoulder straps, long tools and rifles
# share the jacket transform, without accumulating a frame-to-frame offset.
func carrier(body,rack):
	if not rack.visible: return
	if not rack.has_meta("mount"): rack.set_meta("mount",rack.transform)
	var anchor = rack.get_meta("mount")
	if anchor.origin.z>.31:
		anchor.origin.z = .418
		rack.transform = body.get_node("Coat").transform*anchor
	else:
		rack.transform = anchor
		rack.rotation.z += .045*body.get_meta("moving",0.)*sin(body.get_meta("gait",0.))

func hands(w,body):
	var gun = body.get_node("Gun")
	var rifle = gun.get_node("Rifle").visible or (body==w.hero and w.selected in ["Shotgun","SMG","DMR"])
	var recoil = gun.get_meta("kick")
	var load_t = body.get_meta("guard_reload",0.)
	if body==w.hero and w.loading>0: load_t = sin(PI*clampf(w.loading/w.reload_seconds(),0,1))
	gun.position = Vector3(.142,1.326,-.389) if rifle else Vector3(.072,1.343,-.568)
	gun.position += Vector3(.0,.021*recoil-.157*load_t,.061*recoil+.13*load_t)
	gun.rotation = Vector3(.127*recoil-.405*load_t,0,.374*load_t)
	var phase = body.get_meta("gait",0.)
	var pace = body.get_meta("moving",0.)
	gun.position += Vector3(.013*sin(phase),.014*cos(phase*2.),.013*sin(phase*2.))*pace
	gun.position.y += .005*sin(w.breath*2.+body.get_meta("offset"))
	var right = gun.position
	var left = gun.transform*(Vector3(-.015,.018,-.313) if rifle else Vector3(-.063,-.012,-.045))
	left = left.lerp(Vector3(-.156,.948,-.211),load_t)
	grip(w,body,1,right)
	grip(w,body,0,left)
	var arms = body.get_meta("limbs")
	arms[5].basis = gun.basis*Basis(Vector3.RIGHT,.17)
	arms[2].basis = gun.basis*Basis(Vector3.FORWARD,lerpf(1.57,.6,load_t) if rifle else .48)

func grip(w,body,side,wrist):
	var s = side*2-1
	var shoulder = w.shoulder_at(body,side)
	var line = wrist-shoulder
	var guide = Vector3(s*.67,-1,.18).slide(line.normalized()).normalized()
	var reach = clampf(line.length(),.07,.724)
	var bend = sqrt(maxf(.001,.363*.363-reach*reach*.25))
	w.bend_arm(body,side,shoulder.lerp(wrist,.5)+guide*bend,wrist)

# Wrist, local pitch/yaw/roll, second hand spacing and horizontal swing.
const GRIPS = {
	"Cleaver":[Vector3(.29,1.04,-.23),Vector3(-.34,-.41,-.12),0.,1.46],
	"Saber":[Vector3(.31,1.,-.22),Vector3(-.34,-.41,-.12),0.,1.46],
	"Baton":[Vector3(.29,1.05,-.23),Vector3(.29,-.32,.78),0.,1.24],
	"Sledge":[Vector3(.168,.998,-.307),Vector3(.64,.64,1.53),.224,0.],
	"Fists":[Vector3(.22,1.26,-.29),Vector3.ZERO,0.,0.],
	"Knife":[Vector3(.257,1.13,-.35),Vector3(.14,-.21,-.23),0.,0.],
	"Hammer":[Vector3(.31,1.035,-.26),Vector3(.68,-.39,1.52),0.,0.],
	"Machete":[Vector3(.304,.99,-.21),Vector3(-.34,-.41,-.12),0.,1.46],
	"Bat":[Vector3(.122,1.16,-.337),Vector3(1.09,-.94,.12),.136,1.64],
	"Axe":[Vector3(.168,.998,-.307),Vector3(.64,.64,1.53),.224,0.],
	"Spade":[Vector3(.211,1.05,-.241),Vector3(.29,.96,.42),.314,1.31],
	"Pipe":[Vector3(.203,1.154,-.369),Vector3(.82,.48,.26),.163,1.55],
	"Crowbar":[Vector3(.29,1.05,-.23),Vector3(.29,-.32,.78),0.,1.24]}

func align_hands(w,key):
	var wrists = w.hero.get_meta("limbs")
	var basis = w.hand_models[key].basis
	wrists[5].basis = basis
	if GRIPS[key][2]>0.: wrists[2].basis = basis*Basis(Vector3.FORWARD,PI)

func ready_pose(w):
	var key = w.selected
	var tool = w.hand_models[key]
	var pose = GRIPS[key]
	tool.visible = true
	var pace = w.hero.get_meta("moving",0.)
	var phase = w.hero.get_meta("gait",0.)
	var run = w.hero.get_meta("run",0.)
	var two = pose[2]>0.
	var sway = cos(phase+.5)*pace
	var offset = Vector3(.016*sway,.009*sin(w.breath*3.1)+.029*pace*cos(phase*2.)+.073*run,-.055*sway)
	var frame = w.hero.get_node("Coat").transform
	tool.position = frame*(pose[0]+offset)
	tool.basis = frame.basis*Basis.from_euler(pose[1]+Vector3(.075*sway+.14*run,.06*sway if two else .12*sway,0.))
	grip(w,w.hero,1,tool.position)
	if two: grip(w,w.hero,0,tool.transform*Vector3(0,0,-pose[2]))
	align_hands(w,key)
