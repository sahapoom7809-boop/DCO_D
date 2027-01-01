extends RefCounted

# Durations use the same six game minutes per simulation second as construction.
const WAIT = 0
const OFFER = 1
const TRAVEL = 2
const FIGHT = 3
const BREAK = 4
const GOLD = Color("ffd485")
const RED = Color("ff8366")
var state = WAIT
var faction = -1
var left = 10.
var wave = 0
var cleared = 0
var rotation = 0
var attackers = []
var pulse = 0.
var away = 0.
var assisted = false

func save(w):
	var ids = []
	for e in attackers:
		var i = w.enemies.find(e)
		if i>=0: ids.append(i)
	return [state,faction,left,wave,cleared,rotation,ids,away,assisted]

func restore(w,data):
	if data.is_empty(): return
	state = data[0]
	faction = data[1]
	left = data[2]
	wave = data[3]
	cleared = data[4]
	rotation = data[5]
	for i in data[6]:
		if i<w.enemies.size(): attackers.append(w.enemies[i])
	away = data[7]
	assisted = data[8]
	if wave==2:
		for e in attackers: e.rush = true

func valid(row,foes,defenses):
	if not row is Array: return false
	if row.is_empty(): return true
	if row.size()!=9 or not row[8] is bool: return false
	for i in [0,1,3,4,5]:
		if not row[i] is int: return false
	if row[0] not in range(5) or row[1] not in range(-1,4) or row[5] not in range(4) or row[4]<0: return false
	if (row[0]==WAIT)!=(row[1]==-1): return false
	if row[3] not in [0,1,2] or (row[0]<FIGHT)!=(row[3]==0) or (row[0]==BREAK and row[3]!=1): return false
	if not row[2] is float or not (row[2]>=0. and row[2]<=360.): return false
	if not row[7] is float or not (row[7]>=0. and row[7]<=20.): return false
	if not row[6] is Array or row[6].size()>8 or (row[0]!=FIGHT and not row[6].is_empty()): return false
	for i in row[6]:
		if not i is int or i<0 or i>=foes.size() or row[6].count(i)!=1: return false
		if not defenses.is_empty() and i in defenses[4]: return false
	return true

func gate(w):
	return w.townsfolk.groups[faction].base+Vector2(0,7)

func active():
	return state>=TRAVEL

func send(w,line):
	w.notice = line
	w.notice_time = 4.
	if w.auto_save: w.checkpoint()

func invite(w):
	for i in 4:
		var f = w.townsfolk.groups[(rotation+i)%4]
		if f.base not in w.outskirts.discovered or f.state!="ally" or not f.members.any(func(g):return g.hp>0 and not g.in_car): continue
		faction = f.id
		rotation = (faction+1)%4
		state = OFFER
		left = 180.
		send(w,f.name+" ขอให้ช่วยป้องกันค่าย")
		return

func accept(w):
	if state!=OFFER: return
	state = TRAVEL
	send(w,"ตามลูกศรไปที่ประตูค่าย "+w.townsfolk.groups[faction].name)

func hit(enemy):
	if state==FIGHT and not assisted and enemy in attackers:
		assisted = true

func finish(w,won):
	var f = w.townsfolk.groups[faction]
	var msg = ""
	if won:
		f.goods += 1
		if assisted:
			for g in f.members:
				if g.hp>0: g.hp = mini(100,g.hp+25)
			cleared += 1
			w.tenure.earn(200)
			w.parts += 3
			w.meals += 2
			msg = "ช่วยค่ายสำเร็จ • อะไหล่ +3  อาหาร +2"
		else:
			w.meals += 1
			msg = "ค่ายรับมือได้เอง • อาหาร +1"
	elif f.state=="ally":
		var lost = mini(1,f.goods)
		f.goods -= lost
		msg = f.name+" เสียเสบียง %d หน่วย"%lost
	else: msg = f.name+" ขาดการติดต่อ"
	# Living zombies remain in the world and use normal behaviour again.
	for e in attackers: e.erase("rush")
	attackers.clear()
	assisted = false
	state = WAIT
	faction = -1
	wave = 0
	left = 360.
	away = 0.
	send(w,msg)

func begin_wave(w):
	var entry = gate(w)
	var side = 1 if (faction+cleared+w.run_seed)%2 else -1
	var number = 5 if wave==0 else 7
	# First attack uses the front road. The second comes from both side lanes.
	for j in number:
		for attempt in 24:
			var q = entry+Vector2(((j+attempt)%7-3)*1.65,4+attempt%4)
			if wave==1:
				var lane = side*(-1 if j%2 else 1)
				# Sweep along the same road when a parked car blocks a flank.
				q = entry+Vector2(lane*(9+attempt/8),posmod(2*int(j/2)+attempt,8)-5)
			if q.distance_to(w.player)<3.5 or not w.floor_clear(q) or w.occupied_by_actor(q,null): continue
			if w.route_around(w.safe_tile(q),w.safe_tile(entry)).is_empty(): continue
			var count = w.enemies.size()
			w.spawn(q)
			if w.enemies.size()>count:
				var e = w.enemies.back()
				if wave==1:
					e.hp = 3
					e.rush = true
				e.mode = "search"
				e.last = entry
				e.memory = 12.
				attackers.append(e)
				break
	if attackers.is_empty():
		finish(w,false)
		return
	wave += 1
	state = FIGHT
	left = 90.
	send(w,"ระวังถนนหน้าค่าย!" if wave==1 else "ฝูงที่สองมาจากทั้งสองข้าง!")

func tick(w,dt):
	if state==WAIT:
		if w.rescue.active()!=null or w.relief.alert(w) or w.relief.faction>=0: return
		if not w.townsfolk.groups.any(func(f):return f.state=="ally"): return
		left = maxf(0.,left-dt)
		if left<=0.:
			left = 10.
			invite(w)
		return
	var f = w.townsfolk.groups[faction]
	if f.state!="ally":
		finish(w,false)
		return
	left = maxf(0.,left-dt)
	var distance = w.player.distance_to(gate(w))
	if state==OFFER or state==TRAVEL:
		if state==TRAVEL and distance<=16. and not w.city.upstairs(w.player): begin_wave(w)
		elif left<=0.: finish(w,false)
		return
	away = away+dt if distance>40. else 0.
	if away>=20.:
		finish(w,false)
		return
	if state==BREAK:
		if left<=0. and distance<=40.: begin_wave(w)
		return
	pulse -= dt
	if pulse>0.: return
	pulse = .4
	for e in attackers.duplicate():
		if e not in w.enemies:
			attackers.erase(e)
		elif e.get("mode","idle") in ["scan","idle"]:
			e.mode = "search"
			e.memory = 8.
			e.last = gate(w)
	if attackers.is_empty() and distance<=40.:
		if wave==2: finish(w,true)
		else:
			state = BREAK
			left = 5.
			send(w,"ฝูงแรกหมดแล้ว • อีก 30 นาทีจะมีฝูงใหม่")
	elif left<=0.: finish(w,false)

func card(w):
	if w.map_open: return Rect2(w.hud.size*.5+Vector2(-616,254),Vector2(265,70))
	return Rect2(Vector2(w.hud.size.x*.5-206,145),Vector2(412,50))

func visible(w):
	return state!=WAIT and (w.map_open or w.rescue.active()==null or w.city.target!=w.rescue.goal(w,w.rescue.active()))

func draw(w):
	if not visible(w): return
	var r = card(w)
	var name = w.townsfolk.groups[faction].name
	var title = name
	var time = w.construction.duration_text(left*w.GAME_MINUTES_PER_SECOND)
	var line = "[J] รับงาน • "+time
	if state==TRAVEL: line = "%d ม. • %s"%[roundi(w.city.surface(w.player).distance_to(gate(w))),time]
	elif away>0.: line = "กลับค่ายใน "+w.construction.duration_text(maxf(0.,20.-away)*w.GAME_MINUTES_PER_SECOND)
	elif state==FIGHT:
		line = "ฝูง %d/2 • %d ตัว • "%[wave,attackers.size()]+("ร่วมสู้แล้ว" if assisted else "ช่วยโจมตี")
		if left<10.: line = "เหลือ %d ตัว • %s"%[attackers.size(),time]
	elif state==BREAK: line = "ฝูงต่อไปใน "+time
	var ink = RED if state==FIGHT or away>0. else GOLD
	w.hud.draw_rect(r,Color("102429f5"))
	w.hud.draw_rect(Rect2(r.position,Vector2(4,r.size.y)),ink)
	if w.map_open:
		w.hud.draw_string(w.ui_font,r.position+Vector2(4,25),"ช่วย "+title,HORIZONTAL_ALIGNMENT_CENTER,256,18,ink)
		w.hud.draw_string(w.ui_font,r.position+Vector2(4,53),line,HORIZONTAL_ALIGNMENT_CENTER,256,16,Color.WHITE)
	else:
		w.hud.draw_string(w.ui_font,r.position+Vector2(8,31),"ช่วย "+title+"   "+line,HORIZONTAL_ALIGNMENT_CENTER,396,18,ink)

func mark(w,rect,origin,scale_px):
	if state==WAIT or w.townsfolk.groups[faction].base not in w.outskirts.discovered: return
	var p = origin+gate(w)*scale_px
	if rect.grow(-16).has_point(p):
		w.hud.draw_arc(p,15,0,TAU,32,GOLD,2.5,true)
		w.hud.draw_circle(p,4,GOLD)
	for e in attackers:
		var q = origin+e.p*scale_px
		if rect.grow(-7).has_point(q): w.hud.draw_arc(q,6,0,TAU,16,RED,1.7,true)
