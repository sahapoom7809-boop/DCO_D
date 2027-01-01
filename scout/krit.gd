extends Node3D
# Retarget the same authoritative IK endpoints used by weapons, steps and interactions.
var actor
var world
var skeleton
var levels={}
var lod=-1
var timer=0.
var life_clock=0.
var breath=0.
var tree:AnimationTree
var skin_material:ShaderMaterial
var fabric_material:ShaderMaterial
var preview=false

func attach(w,a,menu):
	world=w
	actor=a
	preview=menu
	name="KritRig"
	a.add_child(self)
	if not select_level(0):
		queue_free()
		return
	for node in a.get_children():
		if node==self or node.name in ["Gun","Contact","Slung"]: continue
		for m in [node]+node.find_children("*","MeshInstance3D",true,false):
			if m is MeshInstance3D: m.mesh=null
	blend()
	update_pose()

func blend():
	var player=AnimationPlayer.new()
	add_child(player)
	var lib=AnimationLibrary.new()
	var space=AnimationNodeBlendSpace1D.new()
	for i in 3:
		var clip=Animation.new()
		clip.length=[3.6,2.1,1.3][i]
		clip.loop_mode=Animation.LOOP_LINEAR
		var track=clip.add_track(Animation.TYPE_VALUE)
		clip.track_set_path(track,NodePath(".:breath"))
		for j in 9: clip.track_insert_key(track,clip.length*j/8.,sin(j*PI*.25)*(.003+i*.002))
		var key=["Rest","Walk","Run"][i]
		lib.add_animation(key,clip)
		var node=AnimationNodeAnimation.new()
		node.animation=key
		if Engine.get_version_info().minor>=8: space.call("add_blend_point",node,i-1.,-1,key)
		else: space.add_blend_point(node,i-1.)
	player.add_animation_library("",lib)
	tree=AnimationTree.new()
	add_child(tree)
	tree.anim_player=tree.get_path_to(player)
	tree.tree_root=space
	tree.active=true

func select_level(index):
	if index==lod: return true
	if not levels.has(index):
		var path="res://scout/Krit%d.glb"%index
		var scene
		if FileAccess.file_exists(path):
			var doc=GLTFDocument.new()
			var state=GLTFState.new()
			if doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"",state)!=OK: return false
			scene=doc.generate_scene(state)
		elif ResourceLoader.exists(path):
			scene=load(path).instantiate()
		if scene==null: return false
		add_child(scene)
		var sk=scene.find_children("*","Skeleton3D",true,false)[0]
		for m in sk.find_children("*","MeshInstance3D",true,false):
			if not fabric_material:
				fabric_material=ShaderMaterial.new()
				fabric_material.shader=preload("res://scout/wear.gdshader")
				fabric_material.set_shader_parameter("atlas",m.get_active_material(0).albedo_texture)
				fabric_material.set_shader_parameter("normal_tex",m.get_active_material(0).normal_texture)
				fabric_material.set_shader_parameter("orm",m.get_active_material(0).roughness_texture)
				skin_material=fabric_material.duplicate()
				skin_material.set_shader_parameter("skin",true)
			m.material_override=skin_material if m.name in ["Face","ArmL","ArmR"] else fabric_material
			m.extra_cull_margin=1.2
			m.set_surface_override_material(0,m.material_override)
		levels[index]=[scene,sk]
	if lod>=0: levels[lod][0].hide()
	lod=index
	levels[index][0].show()
	skeleton=levels[index][1]
	return true

func bone(key,transform):
	var idx=skeleton.find_bone(key)
	if idx>=0: skeleton.set_bone_global_pose(idx,transform*skeleton.get_bone_global_rest(idx))

func align_joint(key,origin,tip,start,end):
	var axis=origin.direction_to(tip)
	var rot=Basis(Quaternion(axis,start.direction_to(end)))
	var stretch=start.distance_to(end)/origin.distance_to(tip)
	var delta=axis*(stretch-1.)
	var basis=rot*Basis(Vector3.RIGHT+axis*delta.x,Vector3.UP+axis*delta.y,Vector3.BACK+axis*delta.z)
	bone(key,Transform3D(basis,start-basis*origin))
	return rot

func _process(dt):
	if not is_visible_in_tree() or not skeleton: return
	timer+=dt
	life_clock+=dt
	if not preview:
		var cam=world.camera
		var distance=cam.global_position.distance_to(global_position) if world.shoulder else cam.size
		select_level(0 if distance<7. else 1 if distance<14. else 2 if distance<26. else 3)
		if timer<[0.,.032,.066,.13][lod]: return
	timer=0.
	update_pose()

func update_pose():
	var coat=actor.get_node("Coat").transform
	var head=actor.get_node("Head").transform.orthonormalized()
	var moving=actor.get_meta("moving",0.)
	tree.set("parameters/blend_position",clampf(moving+actor.get_meta("run",0.)-1.,-1.,1.))
	coat.origin.y+=breath
	bone("Pelvis",Transform3D.IDENTITY)
	bone("Chest",coat)
	var neck=Transform3D(head.basis,head.origin-head.basis*Vector3(0,1.624,-.052)+Vector3.UP*(breath-.018))
	bone("Head",neck)
	var blink=1.-smoothstep(0.,.092,absf(fposmod(life_clock,3.76)-1.81))
	var hurt=0. if preview else clampf(1.-world.hp/90.,0.,1.)
	for material in [skin_material,fabric_material]: material.set_shader_parameter("damage",hurt)
	var arms=actor.get_meta("limbs")
	for i in 2:
		var s=i*2-1
		var q="L" if i==0 else "R"
		bone("Lid"+q,neck.translated_local(Vector3(0,-.01*blink-.003*hurt,-.006*blink)))
		var thigh=actor.get_child(i)
		var knee=thigh.get_child(1)
		var foot=knee.get_child(1)
		var t=thigh.transform
		bone("Thigh"+q,Transform3D(t.basis,t.origin-t.basis*Vector3(s*.096,.89,0)))
		t=t*knee.transform
		bone("Shin"+q,Transform3D(t.basis,t.origin-t.basis*Vector3(s*.096,.477,-.025)))
		t=t*foot.transform
		bone("Boot"+q,Transform3D(t.basis,t.origin-t.basis*Vector3(s*.096,.127,-.025)))
		var start=world.shoulder_at(actor,i)
		var mid=arms[3*i].position*2.-start
		var wrist=arms[3*i+2].position
		var rest=Vector3(.265*s,1.065,0)
		var palm=Vector3(.288*s,.814,-.034)
		align_joint("Upper"+q,Vector3(.201*s,1.362,-.006),rest,start,mid)
		var basis=align_joint("Fore"+q,rest,palm,mid,wrist)
		bone("Hand"+q,Transform3D(basis,wrist-basis*palm))
