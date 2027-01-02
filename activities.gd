extends RefCounted

const IDLE=-2
const BUILD=-1
var active=IDLE
var actor={}
var anchor=Vector2.ZERO
var started=-1
var action_time=0.

func near(w,p):
	var d=w.player.distance_to(p)
	if d>3.45: return false
	return d<=1.28 or w.clear_line(w.player,w.player.move_toward(p,d-1.28))

func allowed(w):
	return not w.driving and not w.homestead.alarm and w.hp>0 and w.searching==null and w.frontier.climb<0 and w.openings.vault.is_empty() and not w.danger(w.player) and w.swing_time<=0 and w.loading<=0 and not w.shooting

func options(w):
	var choices=[]
	if active!=IDLE: return [active]
	if w.driving or w.searching!=null or w.homestead.alarm: return choices
	if not w.construction.job.is_empty() and near(w,w.construction.job.at): choices.append(BUILD)
	if w.recovery_team.treatment(w): choices.append(6)
	if w.camp==w.HOME: return choices
	var best=INF
	var id=-1
	for k in w.command.batches:
		var p=w.pad_at(w.camp,k)
		var d=w.player.distance_to(p)
		if d<best and near(w,p) and (k!=3 or w.rooms.at_station(w,w.player,3)):
			id=k
			best=d
	if id>=0: choices.insert(0,id)
	if choices.size()<3 and w.daily.can_sleep(w) and w.rooms.at_station(w,w.player,2): choices.append(7)
	return choices

func rect(w,i):
	return Rect2(w.hud.size.x*.5-331,289+i*64,274,58)

func draw(w):
	if w.map_open or w.pack or w.opened!=null or w.managing or w.team_open: return
	var ids=options(w)
	for i in ids.size():
		var k=ids[i]
		var label="นอนพัก" if k==7 else "เข้ารักษา" if k==6 else "เข้าร่วมก่อสร้าง" if k==BUILD else "ช่วย"+w.command.RECIPES[k][5]
		if active==k:
			label="ตื่น" if k==7 else "หยุดรักษา" if k==6 else "หยุดก่อสร้าง" if k==BUILD else "หยุดช่วยผลิต  %d%%"%int(100-100*w.command.batches[k]/w.command.RECIPES[k][4])
		w.chip(rect(w,i),label+[" [F]"," [Y]"," [N]"][i])

func handle(w,e):
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if not tap and key not in [KEY_F,KEY_Y,KEY_N]: return false
	var ids=options(w)
	for i in ids.size():
		if key!=[KEY_F,KEY_Y,KEY_N][i] and not (tap and rect(w,i).has_point(e.position)): continue
		if active!=IDLE: stop(w)
		elif not allowed(w):
			w.notice="หยุดเดินและเคลียร์ภัยใกล้ตัวก่อนทำงาน"
			w.notice_time=2.
		else: start(w,ids[i])
		w.hud.queue_redraw()
		return true
	return false

func start(w,k):
	stop(w)
	if k in [3,7] and not w.rooms.at_station(w,w.player,2 if k==7 else 3): return
	if k==6 and not w.recovery_team.treatment(w) or k==7 and not w.daily.can_sleep(w): return
	if k in [6,7] and w.recovery_team.handover(w,k): return
	active=k
	started=w.construction.job.kind if k==BUILD else k
	if k==7:
		anchor=w.loft.rooms[w.camp]+Vector2(2,-1) if w.loft.at_bed(w,w.player) else w.pad_at(w.camp,2)
	else:
		anchor=w.recovery_team.ward(w) if k==6 else w.construction.job.at if k==BUILD else w.pad_at(w.camp,k)
	action_time=0.
	var tool=Node3D.new()
	var props=Node3D.new()
	w.hero.add_child(tool)
	w.add_child(props)
	actor={"id":0,"body":w.hero,"tool":tool,"p":w.player,"prop_root":props,"life":{"job":6 if k==7 else 0 if k==6 else 9 if k==BUILD else k,"time":0.},"fixture":null}
	var dir=w.player.direction_to(anchor)
	if not dir.is_zero_approx(): w.hero.rotation.y=atan2(-dir.x,-dir.y)
	props.position=w.pos(w.player,.06)
	props.rotation.y=w.hero.rotation.y
	w.fieldwork.prepare(w,actor)
	w.aim_time=0.
	w.ready_time=0.
	w.notice_time=0.

func stop(w):
	if active==IDLE: return
	active=IDLE
	for node in [actor.tool,actor.prop_root]:
		if is_instance_valid(node):
			node.hide()
			node.queue_free()
	if is_instance_valid(actor.body):
		actor.body.rotation=Vector3.ZERO
		actor.body.get_node("Contact").show()
		actor.body.position=w.pos(w.player) if actor.body==w.hero else actor.body.position
		w.stride(actor.body,0.,0.)
	actor={}

func tick(w,dt,moving,attack):
	if active==IDLE: return
	if moving or attack or actor.body!=w.hero or not allowed(w) or not near(w,anchor):
		stop(w)
		return
	if active==BUILD:
		if w.construction.job.is_empty() or w.construction.job.kind!=started or w.construction.job.at!=anchor: stop(w)
	elif active==7:
		if not w.rooms.at_station(w,w.player,2) or action_time>=8.: stop(w)
		else: w.energy=minf(w.skills.max_energy(w),w.energy+dt*15.)
	elif active==3 and not w.rooms.at_station(w,w.player,3): stop(w)
	elif active==6:
		if not w.recovery_team.treatment(w): stop(w)
	elif w.camp==w.HOME or not w.command.batches.has(active) or w.pad_at(w.camp,active)!=anchor: stop(w)
	if active!=IDLE:
		action_time+=dt
		actor.life.time=action_time

func pose(w):
	if active==IDLE: return
	for node in w.hand_models.values(): node.visible=false
	w.hero.get_node("Gun").hide()
	w.hero.rotation.y=actor.prop_root.rotation.y
	w.fieldwork.animate(w,actor)

# Shift tools and movements are shared by the player and the building crew.
func equipment(k):
	return [4,1,2,3,4,5,2,2,4,1,2,4][k]

func build_pose(w,g,kind):
	var t=g.tool
	var b=g.body
	var phase=g.life.time*(3.4+kind*.21)+g.id
	var pulse=.5+.5*sin(phase)
	var stroke=smoothstep(.22,.86,pulse)
	var left=Vector3(-.17,1.,-.49)
	var right=Vector3(.18,1.,-.46)
	t.visible=true
	t.rotation=Vector3.ZERO
	match kind:
		0: # Fit medical shelving
			right=Vector3(.12+.16*cos(phase),1.24+.22*pulse,-.48)
			left=Vector3(-.15,1.29,-.45)
			t.rotation.z=phase
		1: # Turn the planting bed
			right=Vector3(.15,.94+.22*pulse,-.38-.12*sin(phase))
			t.rotation.x=.15+.49*pulse
		2: # Hammer at waist height
			right.y+=.48*stroke
			t.rotation.x=-2.15+2.64*stroke
		3: # Fit small parts on a rack
			right=Vector3(.15+.16*sin(phase),1.18+.11*cos(phase),-.5)
			t.rotation.y=phase
			left.y=1.19
		4: # Stack salvage
			right=Vector3(.27*cos(phase),.91+.24*pulse,-.43)
			left=right+Vector3(-.14,0,0)
		5: # Tune the aerial
			right=Vector3(.19,1.32+.19*pulse,-.32)
			left=Vector3(-.16,1.47+.15*cos(phase),-.42)
			t.rotation.z=-.35*pulse
		6: # Overhead fastening
			right=Vector3(.18,1.48+.29*stroke,-.32)
			left=Vector3(-.17,1.48,-.38)
			t.rotation.x=-1.67+2.1*stroke
		7: # Fit hinge
			right=Vector3(.28,1.16,-.34-.23*stroke)
			t.rotation.z=.95+1.52*stroke
		8: # Attach the clinic sign
			right=Vector3(.22*sin(phase),1.48,-.45)
			left=Vector3(-.19,1.43,-.4)
			t.rotation.y=phase
		9: # Tamp spikes
			right=Vector3(.07,.9+.39*stroke,-.48)
			t.rotation.z=-.09
		10: # Hammer along boards
			right.x=.13+.15*cos(phase*.44)
			right.y=1.18+.28*stroke
			t.rotation.x=-1.97+2.34*stroke
		11: # Tighten armor plates
			right=Vector3(.23,1.14+.14*cos(phase),-.49+.07*sin(phase))
			left.y=1.15
			t.rotation.z=phase*1.6
	t.position=right
	if kind in [1,9]: left=t.transform*Vector3(0,-.21,0)
	w.fieldwork.hands(w,b,left,right)
