extends RefCounted

# Append guard slots in acceptance order. Slots never move, even if their
# occupant dies, stays at the post or becomes the player.
const NAMES = ["เคซีย์","โรวัน"]
const TITLES = ["เสียงกริ่งครั้งสุดท้าย","มื้อเย็นที่ยังอุ่น"]
const STORIES = [
	["ฉันซ่อมวิทยุให้โรงเรียนในวันอพยพ","รถคันสุดท้ายออกไปก่อนฉันเปิดเครื่องได้","ฉันยังเก็บรายชื่อคนที่ตอบวิทยุคืนนั้นไว้"],
	["ฉันเป็นคนทำซุปให้ศูนย์พักพิงริมน้ำ","ตอนกลับไปเอาสมุดสูตร ฉันได้ยินคนเคาะประตูครัว","คนที่เคาะไม่เหลือเค้าเดิมของพี่ฉันแล้ว"]]
const SITES = ["โรงเรียนเรดโอ๊ก","มูนไลต์ ไดเนอร์"]
const GOLD = Color("ffca77")
const MINT = Color("90e3c7")
var records = []

func active() -> Variant:
	if records.is_empty() or records.back()[1] not in ["search","escort"]: return null
	return records.back()

func record(n) -> Variant:
	for r in records:
		if r[0]==n: return r
	return null

func survivor(w):
	return w.guards.back()

func site(w,n):
	return w.city.avenues.additions[3*n+1]

func gate(w,n):
	return w.city.avenues.camps[n]+Vector2(0,7)

func restore(w,rows):
	for row in rows:
		add(w,row.duplicate(),site(w,row[0]))

func add(w,row,at):
	records.append(row)
	var i = row[0] >> 1
	var bio = w.people[1+i].duplicate()
	bio.name = NAMES[i]
	bio.face = row[2]
	bio.height = w.tailor.cast.SHAPE[bio.face][0]
	bio.coat = ["a57439","33696c"][i]
	bio.look = [2,1][i]
	bio.perk = [6,5][i]
	bio.job = [4,5][i]
	bio.keen = [1,4][i]
	bio.weak = [3,0][i]
	bio.work = [36,42][i]
	bio.shots = [15,6][i]
	bio.mission = i
	preload("res://character79.gd").reconcile(bio,false)
	w.people.append(bio)
	w.add_guard(at,bio.name)
	var g = survivor(w)
	g.hp = 58
	g.ammo = 3
	g.order = "shelter"
	g.task = "รอความช่วยเหลือ"

func available(f):
	return f.id in [0,2] and f.state=="ally" and record(f.id)==null and active()==null

func offer(w,f):
	var n = f.id
	var p = site(w,n)
	var at = w.free_place(p+Vector2(1,1))
	if at==null or w.room_at(at)!=p:
		w.journey.line = "ตอนนี้วิทยุเงียบไป ลองติดต่ออีกครั้ง"
		return
	var used = w.people.map(func(b):return b.face)
	var face = range(24).filter(func(k):return k not in used and k!=f.members[0].bio.face).back()
	add(w,[n,"search",face],at)
	w.city.target = p
	var i = n >> 1
	w.journey.line = ["เคซีย์ไปตามเสียงวิทยุที่โรงเรียน แล้วขาดการติดต่อ","โรวันกลับไปร้านอาหารเพื่อเอาสมุดสูตร ยังไม่กลับเลย"][i]
	w.journey.topic = "ค้นหา"+NAMES[i]+"ที่"+SITES[i]+"  •  พากลับมาที่ประตูค่าย"

func from_camp(w,f):
	if available(f): return "รับภารกิจ • "+TITLES[f.id >> 1]
	var r = record(f.id)
	if r==null: return ""
	if r[1]=="search": return "ปักหมุดคนหายอีกครั้ง"
	if r[1]=="escort": return "ถามจุดนัดพบ"
	return "ถามถึง"+NAMES[f.id >> 1]

func reply(w,f):
	if available(f):
		offer(w,f)
		return
	var r = record(f.id)
	match r[1]:
		"search":
			w.city.target = site(w,f.id)
			w.journey.line = "สัญญาณสุดท้ายมาจาก"+SITES[f.id >> 1]
		"escort":
			w.city.target = null
			w.journey.line = "พากลับมาที่ประตู ลงรถแล้วคุยกันที่นั่น"
		"lost": w.journey.line = "ขอบคุณที่พยายาม เราจะเก็บชื่อไว้ในสมุดของค่าย"
		"joined": w.journey.line = "เรายังจำวันที่คุณพาคนของเรากลับมาได้"
		"post": w.journey.line = "ตั้งแต่คุณพาคนกลับมา เราแลกอาหารให้คุณได้มากขึ้น"
	w.journey.topic = TITLES[f.id >> 1]+"  •  "+f.name

func post(f):
	var r = record(f.id)
	return r!=null and r[1]=="post"

func special(g):
	return g.has("bio") and g.bio.has("mission") and not g.joined

func arrived(w,g):
	var p = gate(w,g.bio.mission*2)
	return not w.driving and not g.in_car and w.player.distance_to(p)<4.5 and g.p.distance_to(p)<4.5 and w.room_at(g.p)==null and w.room_at(w.player)==null

func actions(w,g):
	var a = ["พากลับค่าย","ถามเรื่องที่ผ่านมา","ใช้ชุดยารักษา","ถามทางกลับค่าย","คุยกับคนถัดไป","จบบทสนทนา"]
	if w.near_people().size()<2: a[4] = "ถามเรื่องทักษะ"
	if g.order=="post":
		a[0] = "ถามเรื่องเสบียง"
	elif g.order=="follow":
		if arrived(w,g):
			a[0] = "ชวนเข้าชุมชน"
			a[2] = "ให้อยู่ค่ายเดิม • เพิ่มสิทธิ์ค้า"
		else: a[0] = "ถามเส้นทางกลับ"
	return a

func greet(w,g):
	var i = g.bio.mission
	w.journey.line = ["ฉันได้ยินเสียงคุณทางวิทยุ พาฉันกลับไปได้ไหม?","ฉันหลบอยู่หลังเคาน์เตอร์มาตั้งแต่เมื่อคืน"][i]
	w.journey.topic = SITES[i]+"  •  ทางออกอาจไม่ปลอดภัย"
	if g.order=="post":
		w.journey.line = "ดีใจที่ได้เจออีก มาแลกอาหารกับคนของเราได้เลย"
		w.journey.topic = "ส่วนลดพันธมิตร • อะไหล่ 1 ชิ้น แลกได้สูงสุด 2 มื้อ"
	elif g.order=="follow":
		w.journey.line = "พาฉันไปที่ประตูค่ายก่อน เราค่อยตัดสินใจกัน"
		w.journey.topic = "ระวังอย่าทิ้งฉันไว้ไกลเกินไป"
		if arrived(w,g):
			w.journey.line = "เราถึงแล้ว คุณอยากให้ฉันไปอยู่ด้วยไหม?"
			w.journey.topic = "เลือกเพื่อนร่วมทีม หรือให้อยู่ที่นี่เพื่อเพิ่มอาหารเวลาแลกของ"

func answer(w,g,k):
	var j = w.journey
	var n = g.bio.mission*2
	var r = record(n)
	var camp = w.city.avenues.camps[n]
	if k==0 and r[1]=="search":
		r[1] = "escort"
		g.order = "follow"
		g.task = "กลับค่าย"
		g.next = g.p
		g.repath = 0.
		w.city.target = null
		var out = site(w,n)+Vector2(0,7)
		for x in [-5,5]:
			var at = out+Vector2(x,0)
			if w.player.distance_to(at)>4. and w.floor_clear(at) and w.enemies.size()<120: w.spawn(at)
		w.senses.noise(w,out,12.)
		j.close(w)
		w.notice = "มีเสียงข้างนอก • พา"+g.title+"กลับประตูค่าย"
		w.notice_time = 4.
	elif k in [0,2] and r[1]=="escort" and arrived(w,g):
		w.city.target = null
		w.parts += 2
		w.tenure.earn(150)
		w.skills.award(w,1,4)
		g.home = g.p
		if k==0:
			r[1] = "joined"
			w.give_order(g,"follow")
			j.line = "ตกลง ฉันจะไปกับคุณ"
			j.topic = "เข้าชุมชนแล้ว • ได้อะไหล่ 2 ชิ้น"
		else:
			r[1] = "post"
			g.order = "post"
			g.task = "ดูแลเสบียง"
			w.townsfolk.groups[n].goods += 4
			g.watch = g.p
			g.home = gate(w,n)+Vector2(2.6,.3)
			j.line = "ฉันจะคอยดูแลเสบียงให้ แวะมาเมื่อไรก็ได้"
			j.topic = "ได้อะไหล่ 2 ชิ้น • แลกอาหารได้สูงสุด 2 มื้อต่ออะไหล่"
	elif k==0 and r[1]=="post": greet(w,g)
	elif k==2:
		if w.kits<=0: j.line = "คุณไม่มีชุดยา"
		elif g.hp>=w.skills.max_hp(w,g): j.line = "เก็บยาไว้เถอะ ฉันสบายดี"
		else:
			w.kits -= 1
			if w.people[0].job==2: w.skills.work(w,0,2)
			g.hp = minf(w.skills.max_hp(w,g),g.hp+45)
			j.line = "ขอบคุณ ฉันรู้สึกดีขึ้นแล้ว"
		j.topic = "พลังชีวิต %d  •  ชุดยาคงเหลือ %d"%[g.hp,w.kits]
	else:
		w.city.target = null
		j.line = "ไปที่ประตู"+w.city.avenues.GROUPS[n]
		j.topic = "ลงจากรถแล้วคุยกับฉันที่ประตู"
	if w.auto_save: w.checkpoint()
	w.hud.queue_redraw()

func tick(w):
	var r = active()
	if r==null: return
	var g = survivor(w)
	if g.hp>0: return
	w.aftermath.fallen(w,g)
	r[1] = "lost"
	w.succession.retire(w,g)
	if w.city.target in [site(w,r[0]),w.city.avenues.camps[r[0]]]: w.city.target = null
	w.notice = "ภารกิจล้มเหลว • สูญเสีย"+g.title
	w.notice_time = 5.
	if w.auto_save: w.checkpoint()

func goal(w,r):
	return site(w,r[0]) if r[1]=="search" else w.city.avenues.camps[r[0]]

func card(w):
	return Rect2(w.hud.size*.5+Vector2(-616,98),Vector2(265,119))

func mark(w,pt):
	var r = active()
	if r==null or not card(w).has_point(pt): return false
	w.city.target = goal(w,r) if r[1]=="search" else null
	return true

func objective(w,g):
	if g.order=="shelter": return "ค้นหา"+g.title+" • "+SITES[g.bio.mission]
	if arrived(w,g): return "คุยกับ"+g.title+"ที่ประตูค่าย"
	if g.in_car: return "ถึงค่ายแล้วลงรถเพื่อคุยกัน"
	if w.player.distance_to(g.p)>7.: return "รอ"+g.title+" • ห่าง %d ม."%roundi(w.player.distance_to(g.p))
	return "พา"+g.title+"กลับประตูค่าย"

func draw(w,mid):
	var box = card(w)
	var r = active()
	w.hud.draw_rect(box,Color("172e36"))
	w.hud.draw_rect(Rect2(box.position,Vector2(4,box.size.y)),GOLD)
	var pt = box.position+Vector2(14,26)
	if r==null:
		var done = records.filter(func(a):return a[1] in ["joined","post"]).size()
		w.label_at(pt,"ภารกิจช่วยคน  •  %d / 2"%done,19,GOLD)
		if records.size()==2:
			w.label_at(pt+Vector2(0,36),"ปิดภารกิจครบทั้งสองค่าย",17,Color.WHITE)
			w.label_at(pt+Vector2(0,69),"ช่วยได้ %d  •  สูญเสีย %d"%[done,2-done],16,MINT)
		else:
			var next = "1 หรือ 3" if records.is_empty() else "3" if records[0][0]==0 else "1"
			w.label_at(pt+Vector2(0,36),"คุยกับค่าย "+next,17,Color.WHITE)
			w.label_at(pt+Vector2(0,69),"ช่วยค่ายแล้วเลือกข้อ 5",16,MINT)
		return
	var g = survivor(w)
	w.label_at(pt,TITLES[g.bio.mission],19,GOLD)
	w.label_at(pt+Vector2(0,32),objective(w,g),16,Color.WHITE)
	w.label_at(pt+Vector2(0,63),"ชีวิต %d  •  แตะเพื่อปักหมุด"%g.hp,16,MINT)
	var loc = mid+w.city.surface(g.p)*w.frontier.SCALE
	w.hud.draw_arc(loc,14,0,TAU,32,GOLD,2,true)
	w.hud.draw_circle(loc,4,GOLD)
