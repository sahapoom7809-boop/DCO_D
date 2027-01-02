extends RefCounted
const UI=preload("res://interface.gd")
const LABELS=["ทีมสำรวจและจัดเวร","โรงรถและสิ่งก่อสร้าง","รักษาและสลับตัว","จัดสรรกระสุน","ทักษะผู้รอดชีวิต","ความสัมพันธ์"]
const ICONS=[1,2,3,4,5,6]
var page=0
var selected=-1
const ORDERS=["follow","wait","base"]
const ACTIONS=["ติดตาม","รอที่เดิม","กลับฐาน"]

func quick(w,i):
	return Rect2(w.hud.size*.5+Vector2(-103+i*218,-81),Vector2(205,58))

func ready_for(w,g,i):
	if g.hp<=0 or g.in_car or g.life.has("trip") or w.bonds.partner(w,g)!=null: return false
	if w.recovery_team.infected(g.bio): return i==(1 if w.camp==w.HOME else 2)
	return i!=2 or w.camp!=w.HOME

func back(w):
	if w.crossings.shown: w.crossings.shown=false
	elif w.ops.choosing or w.ops.yard:
		w.ops.choosing=false
		w.ops.yard=false
		w.ops.reply=""
	elif w.ops.shown: w.ops.shown=false
	elif w.patrol.panel:
		if w.patrol.planning: w.patrol.planning=false
		elif w.patrol.overview: w.patrol.overview=false
		elif w.patrol.viewing>=0:
			w.patrol.viewing=-1
			w.patrol.overview=w.patrol.from_list
			w.patrol.from_list=false
		else: w.patrol.panel=false
	elif w.recovery_team.shown:
		if w.recovery_team.trade.shown: w.recovery_team.trade.shown=false
		else: w.recovery_team.shown=false
	elif w.bonds.shown: w.bonds.shown=false
	elif w.supply.shown: w.supply.shown=false
	elif w.skills.shown:
		if w.skills.studying or w.skills.history:
			w.skills.studying=false
			w.skills.history=false
		else:
			w.skills.shown=false
			w.fitting.clear()
	elif selected>=0: selected=-1
	else: w.team_open=false
	w.hud.queue_redraw()


func tab(w,i):
	return Rect2(w.hud.size*.5+Vector2(-540,-192+82*i),Vector2(400,70))

func row(w,i):
	return Rect2(w.hud.size*.5+Vector2(-106,-131+i*104),Vector2(646,94))

func arrow(w,i):
	return Rect2(w.hud.size*.5+Vector2(370+90*i,-202),Vector2(80,55))

func option(w,i):
	return Rect2(w.hud.size*.5+Vector2(-103+i%2*327,35+int(i/2)*56),Vector2(314,50))

func modes(w):
	var options=[-1]
	for k in [0,1,3,4,5]:
		if w.level(k)>0: options.append(k)
	options.append_array([7,8])
	if w.level(2)>0: options.append(6)
	return options

func caption(w,k):
	return "อัตโนมัติ" if k<0 else w.FAC[k] if k<6 and k!=2 else w.DUTY[6 if k==2 else k]

func active(w):
	return w.patrol.panel or w.ops.shown or w.crossings.shown or w.bonds.shown or w.supply.shown or w.skills.shown or w.recovery_team.shown

func handle(w,tap,pt,key):
	var people=w.members()
	if selected>=people.size(): selected=-1
	var i=key-KEY_1
	if i>=0 and i<people.size():
		selected=i
		page=int(i/4)
	if tap:
		if selected>=0:
			if arrow(w,0).merge(arrow(w,1)).has_point(pt):
				selected=-1
			else:
				var g=people[selected]
				if g.order=="follow" and weapon_rect(w).has_point(pt):
					g.bio.weapon80=2 if g.bio.get("weapon80",1)==1 else 1
					if w.auto_save: w.checkpoint()
					w.hud.queue_redraw()
					return true
				for j in 3:
					if quick(w,j).has_point(pt) and ready_for(w,g,j):
						if g.order!=ORDERS[j]: w.give_order(g,ORDERS[j])
						w.hud.queue_redraw()
						return true
				if w.camp!=w.HOME and g.order=="base" and g.hp>0 and not w.recovery_team.infected(g.bio):
					var options=modes(w)
					for j in options.size():
						if not option(w,j).has_point(pt): continue
						w.end_shift(g)
						g.life.preference=options[j]
						g.goal=w.camp
						g.task="รอเริ่มงาน"
						if w.auto_save: w.checkpoint()
						selected=-1
						break
		elif not people.is_empty():
			var count=ceili(people.size()/4.)
			if count>1:
				for j in 2:
					if arrow(w,j).has_point(pt): page=posmod(page+2*j-1,count)
			for j in mini(4,people.size()-page*4):
				if row(w,j).has_point(pt): selected=page*4+j
	w.hud.queue_redraw()
	return true

func text(w,x,y,width,label,n=21,c=UI.CREAM):
	UI.label(w.hud,w.ui_font,Rect2(w.hud.size*.5+Vector2(x,y),Vector2(width,40)),label,n,c,HORIZONTAL_ALIGNMENT_LEFT)

func weapon_rect(w):
	return Rect2(w.hud.size*.5+Vector2(-103,86),Vector2(580,62))

func draw(w):
	var h=w.hud
	var p=h.size*.5
	var people=w.members()
	var count=maxi(1,ceili(people.size()/4.))
	page=clampi(page,0,count-1)
	if selected>=people.size(): selected=-1
	var sos=people.any(func(g): return g.life.get("trip",{}).get("sos",0.)>0.)
	UI.icon(h,p+Vector2(-518,-267),11,UI.GOLD,1.35)
	text(w,-472,-287,307,w.shelters.get(w.camp,"ชุมชนของคุณ"),32)
	text(w,-101,-286,470,"วันที่ %d    •    สมาชิก %d คน    •    อิทธิพล %d"%[w.defense.day,people.size(),w.tenure.influence],21,UI.MINT)
	h.draw_line(p+Vector2(-540,-221),p+Vector2(540,-221),Color("355057"),1.)
	for i in 6:
		var r=tab(w,i)
		var tint=UI.CORAL if i==0 and sos else UI.MINT
		UI.box(h,r,Color("53312e") if i==0 and sos else UI.TILE)
		UI.icon(h,r.position+Vector2(36,35),ICONS[i],tint)
		UI.label(h,w.ui_font,Rect2(r.position+Vector2(73,0),Vector2(284,70)),"SOS • ทีมถูกล้อม" if i==0 and sos else LABELS[i],23,UI.CREAM,HORIZONTAL_ALIGNMENT_LEFT)
		UI.icon(h,r.end-Vector2(29,35),10,tint,.8)
	if selected>=0:
		var g=people[selected]
		var s=g.life
		text(w,-103,-195,450,g.title+"   •   "+w.recovery_team.role(w,g.bio,g.id),25,UI.GOLD)
		w.chip(arrow(w,0).merge(arrow(w,1)),"กลับรายชื่อ")
		text(w,-103,-140,640,"ชีวิต %d    กำลัง %d    อิ่ม %d    ขวัญ %d    ยิง %d    งาน %d"%[g.hp,s.energy,s.food,s.mood,w.rank_of(s.shots),w.rank_of(s.work)],20)
		for j in 3:
			if ready_for(w,g,j): UI.keycap(h,w.ui_font,quick(w,j),ACTIONS[j],g.order==ORDERS[j])
			else: UI.label(h,w.ui_font,quick(w,j),ACTIONS[j],20,Color("6f9094"))
		if g.life.has("trip"):
			text(w,-103,24,635,"กำลังสำรวจ • เปิดทีมสำรวจเพื่อเรียกกลับ",21,UI.MINT)
			return
		if w.recovery_team.infected(g.bio) or g.hp<=0:
			text(w,-103,24,635,"ตรวจอาการที่เมนูรักษาและสลับตัว",21,UI.CORAL)
			return
		if w.bonds.partner(w,g)!=null:
			text(w,-103,24,635,"กำลังทำงานเป็นคู่ • เรียกกลับที่เมนูความสัมพันธ์",21,UI.PALE)
			return
		if g.order=="follow":
			w.chip(weapon_rect(w),"อาวุธ • ประชิดเท่านั้น   (แตะเพื่อสลับ)" if w.patrol.melee(g) else "อาวุธ • ปืน  /  ประชิดเมื่อกระสุนหมด   (แตะเพื่อสลับ)")
		elif g.order!="base" or w.camp==w.HOME or g.hp<=0:
			text(w,-103,24,635,"มอบหมายงานได้เมื่อสมาชิกพร้อมและได้รับคำสั่งกลับฐาน",21,UI.PALE)
		else:
			text(w,-103,-13,636,"งานประจำฐาน    •    "+caption(w,s.preference),19,UI.MINT)
			var tasks=modes(w)
			for j in tasks.size(): UI.keycap(h,w.ui_font,option(w,j),caption(w,tasks[j]),tasks[j]==s.preference)
		return
	text(w,-105,-194,405,"สมาชิกในทีม"+("    %d / %d"%[page+1,count] if count>1 else ""),25,UI.GOLD)
	if count>1:
		for i in 2: w.chip(arrow(w,i),["ก่อน","ถัดไป"][i])
	if people.is_empty():
		UI.icon(h,p+Vector2(216,-29),0,UI.MINT,2.0)
		UI.label(h,w.ui_font,Rect2(p+Vector2(-100,29),Vector2(635,52)),"ยังเดินทางคนเดียว",26)
		UI.label(h,w.ui_font,Rect2(p+Vector2(-100,87),Vector2(635,52)),"ไปที่จุดสีม่วงบนแผนที่ แล้วแตะคุยเพื่อชวนเข้าทีม",20,UI.PALE)
	for j in mini(4,people.size()-page*4):
		var g=people[4*page+j]
		var r=row(w,j)
		var y=r.position.y-p.y
		UI.box(h,r,Color("192f35"))
		w.tailor.cast.picture(h,g.bio.face,Rect2(r.position+Vector2(8,8),Vector2(78,78)))
		text(w,-4,y+5,279,g.title,23)
		var label=w.thai(g.task) if g.active or g.order!="base" or w.homestead.alarm else caption(w,g.life.preference)
		if g.life.has("trip"): label=w.patrol.status(w.guards[g.life.trip.get("lead",g.id)].life.trip)
		text(w,-4,y+44,288,label,19,UI.PALE)
		for k in 2:
			var v=g.hp if k==0 else g.life.energy
			var x=292+k*109
			var tint=UI.CORAL if v<30 else UI.MINT if k==0 else UI.GOLD
			text(w,x,y+10,100,["ชีวิต ","กำลัง "][k]+str(int(v)),17,tint)
			var bar=Rect2(p+Vector2(x,y+58),Vector2(88,6))
			h.draw_rect(bar,Color("345158"))
			bar.size.x*=clampf(v/float(w.skills.max_hp(w,g) if k==0 else w.skills.max_energy(w,g)),0.,1.)
			h.draw_rect(bar,tint)
		UI.icon(h,r.end-Vector2(23,47),10,UI.PALE,.8)
	if not people.is_empty():
		var advice=w.command.advice(w)
		text(w,-105,275,640,advice if advice!="" else "แตะชื่อเพื่อดูสถานะและเลือกงานประจำฐาน",18,UI.GOLD if advice!="" else UI.PALE)
