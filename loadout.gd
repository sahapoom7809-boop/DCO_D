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
	if key in ["Pistol","Knife","Revolver"]:
		node.position = Vector3(.223*node.get_parent().get_meta("shape")[3],.927,.056)
		node.basis = Basis(Vector3.RIGHT,-1.52)*Basis(Vector3.FORWARD,PI/2)
		var len = .396 if key=="Knife" else .184
		w.block(node,Vector3(0,.015 if key=="Knife" else .062,-len*.5-.035),Vector3(.103,.092,len),"43352a")
		w.block(node,Vector3(0,.026,-.053),Vector3(.108,.114,.058),"67472d")
		return
	var rifle = key in ["Rifle","Shotgun"]
	var angle = -.67 if rifle else -.58
	node.basis = Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,PI/2)
	node.position = Vector3(-.073,1.09,.463) if rifle else Vector3(-.222,.843,.47)
	if key=="Axe":
		node.position.x += .044
		node.position.y -= .056
	# Leather loops are attached to the same rigid frame as the carried tool.
	for offset in ([-.13,.226] if rifle else [.208,.56]):
		var local = Vector3(0,.059 if rifle else 0,-offset)
		w.block(node,local,Vector3(.114,.142,.055),"5a3d28")
		w.block(node,local+Vector3(.0,.071,.0),Vector3(.077,.013,.033),"c39454")

func hands(w,body):
	var gun = body.get_node("Gun")
	var rifle = gun.get_node("Rifle").visible or (body==w.hero and w.selected=="Shotgun")
	var recoil = gun.get_meta("kick")
	var load_t = 0.0
	if body==w.hero and w.loading>0: load_t = sin(PI*clampf(w.loading/w.reload_seconds(),0,1))
	gun.position = Vector3(.142,1.326,-.389) if rifle else Vector3(.072,1.343,-.568)
	gun.position += Vector3(.0,.021*recoil-.157*load_t,.061*recoil+.13*load_t)
	gun.rotation = Vector3(.127*recoil-.405*load_t,0,.374*load_t)
	var right = gun.position
	var left = gun.transform*(Vector3(-.015,.018,-.313) if rifle else Vector3(-.063,-.012,-.045))
	left = left.lerp(Vector3(-.156,.948,-.211),load_t)
	grip(w,body,1,right)
	grip(w,body,0,left)

func grip(w,body,side,wrist):
	var s = side*2-1
	var shoulder = Vector3(s*.216*body.get_meta("shape")[1],1.39,-.01)
	var line = wrist-shoulder
	var guide = Vector3(s*.67,-1,.18).slide(line.normalized()).normalized()
	var reach = clampf(line.length(),.07,.724)
	var bend = sqrt(maxf(.001,.363*.363-reach*reach*.25))
	w.bend_arm(body,side,shoulder.lerp(wrist,.5)+guide*bend,wrist)
