extends RefCounted

const TITLES = ["การยิง","ไหวพริบ","ความอึด","ต่อสู้ประชิด","งานชุมชน"]
const JOBS = ["จัดเสบียง","สื่อสาร","ฝึกกำลังพล","กู้ภัย","รักษาการณ์","นำทาง"]
const TRAIN = ["ยิงโดนเป้าหมาย","ค้นตู้ใหม่","เดินทางด้วยเท้า","โจมตีระยะใกล้โดน","ซ่อม สร้าง หรือชวนสมาชิก"]
const BRANCH = [
	["เจาะเกราะ • ยิงแรง +1","มือฉับไว • เติมกระสุนไวขึ้น 35%"],
	["นักรื้อค้น • ค้นไวขึ้นอีก 25%","ช่างแยกชิ้น • ค้นพบอะไหล่ +1"],
	["ฝีเท้าจัด • เร็วขึ้นอีก 12%","นักวิ่งไกล • วิ่งไม่เสียกำลัง"],
	["จู่โจม • โจมตีแรง +1","ตั้งรับ • ลดความเสียหาย 3"],
	["เสบียง • ได้อาหารเพิ่มทุกงวด","เวชภัณฑ์ • ได้ยาเพิ่มทุกงวด"]]
const GOLD = Color("ffce83")
const MINT = Color("93d7c4")
const MUTED = Color("a9bdbe")
var branches = [0,0,0,0,0]
var shown = false
var page = 0
var focus = 2

func initial(bio):
	var points = [0,0,0.,0,0]
	points[[2,1,3,4,0,2][bio.perk]] = 16
	points[(bio.face+1)%5] += 4
	return points

func seed_member(g):
	var life = g.life
	if not life.has("run"): life.run = (g.bio.face*7+g.id)%22
	if not life.has("sense"): life.sense = (g.bio.face*11+7)%21
	if not life.has("fight"): life.fight = (g.bio.face*5+g.id)%19

func award(w,i,points):
	var previous = w.rank_of(w.xp[i])
	w.xp[i] = minf(56,w.xp[i]+points)
	var current = w.rank_of(w.xp[i])
	if previous!=current:
		w.notice = TITLES[i]+"  •  ระดับ %d"%current+("   เลือกสายที่ชุมชน" if current==7 else "")
		w.notice_time = 3

func toggle_rect(w):
	return Rect2(w.hud.size/2+Vector2(182,-308),Vector2(196,55))

func row(w,i):
	return Rect2(w.hud.size/2+Vector2(-126,-236+72*i),Vector2(666,66))

func select_rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-130+342*i,218),Vector2(330,62))

func change_rect(w,i):
	return Rect2(w.hud.size/2+Vector2(-542+198*i,217),Vector2(180,62))

func handle(w,e,key,tap):
	if key==KEY_K or (tap and toggle_rect(w).has_point(e.position)):
		shown = not shown
		page = 0
		w.hud.queue_redraw()
		return true
	if not shown: return false
	for i in 2:
		if key==[KEY_LEFT,KEY_RIGHT][i] or (tap and change_rect(w,i).has_point(e.position)):
			page = posmod(page+2*i-1,w.members().size()+1)
		elif page==0 and branches[focus]==0 and w.rank_of(w.xp[focus])==7 and (key==[KEY_Q,KEY_E][i] or tap and select_rect(w,i).has_point(e.position)):
			branches[focus] = i+1
			if w.auto_save: w.checkpoint()
	for i in 5:
		if key==KEY_1+i or (tap and row(w,i).has_point(e.position)): focus = i
	w.hud.queue_redraw()
	return true

func bonus(i,n,own):
	var effects = ["ยิงเร็วขึ้น %d%%"%roundi(4.5*n),"ค้นเร็วขึ้น %d%%"%roundi(6.5*n),"ใช้กำลังลดลง %d%%"%(7*n),"ประหยัดแรง %d%%"%(6*n),"ผลิตเร็วขึ้น %d%%"%(4*n)] if own else ["ยิงเร็วขึ้น %d%%"%(5*n),"ค้นเร็วขึ้น %d%%"%(6*n),"วิ่งเร็วขึ้น %d%%"%(2*n),"สวนกลับเร็วขึ้น %d%%"%(5*n),"ทำงานเร็วขึ้น %d%%"%roundi(6.5*n)]
	return effects[i]

func draw(w):
	var p = w.hud.size*.5
	var ui = w.hud
	var roster = w.members()
	var own = page==0
	var g = null if own else roster[page-1]
	var bio = w.people[0] if own else g.bio
	var life = {} if own else g.life
	var values = w.xp if own else [life.shots,life.sense,life.run,life.fight,life.work]
	var stats = [w.hp,w.energy,w.food,w.protection()] if own else [g.hp,life.energy,life.food,life.mood]
	w.label_at(p+Vector2(-540,-271),"แฟ้มผู้รอดชีวิต   /   %d จาก %d"%[page+1,roster.size()+1],25,GOLD)
	w.tailor.cast.picture(ui,bio.face,Rect2(p+Vector2(-540,-232),Vector2(374,202)))
	w.label_at(p+Vector2(-540,7),bio.name+"   /   "+(w.journey.VOCATIONS[bio.perk] if own else w.ROLES[g.id]),24,Color.WHITE)
	w.label_at(p+Vector2(-540,40)," • ".join(w.HERO_TALENTS[bio.perk]) if own else w.TRAITS[bio.perk],18,MINT)
	for i in 4:
		var at = p+Vector2(-540,87+i*32)
		w.label_at(at,["ชีวิต","กำลัง","ความอิ่ม","เกราะ" if own else "ขวัญ"][i],18,MUTED)
		var v = stats[i]
		var origin = at+Vector2(105,-11)
		ui.draw_rect(Rect2(origin,Vector2(207,8)),Color("38494b"))
		ui.draw_rect(Rect2(origin,Vector2(207*clampf(v/(3. if i==3 and own else 100.),0,1),8)),[Color("e77d65"),GOLD,MINT,Color("99b5d4")][i])
		w.label_at(at+Vector2(329,0),str(int(v)),17,Color.WHITE)
	for i in 2: w.chip(change_rect(w,i),["ก่อนหน้า  [←]","ถัดไป  [→]"][i])
	for i in 5:
		var box = row(w,i)
		var a = box.position+Vector2(17,30)
		var n = w.rank_of(values[i])
		ui.draw_rect(box,Color("29423f" if focus==i else "1b3034"))
		var title = TITLES[i] if i<4 else ("ชุมชน • "+JOBS[bio.perk] if own else "ชุมชน • "+w.ROLES[g.id])
		w.label_at(a,str(i+1)+"   "+title,19,Color.WHITE)
		w.label_at(a+Vector2(254,0),"%d / 7"%n,18,GOLD)
		w.label_at(a+Vector2(416,0),bonus(i,n,own),18,MINT)
		for j in 7:
			var origin = a+Vector2(j*91,14)
			ui.draw_rect(Rect2(origin,Vector2(86,6)),Color("43575a"))
			ui.draw_rect(Rect2(origin,Vector2(86*clampf(values[i]/8.-j,0.,1.),6)),GOLD if own and branches[i] else MINT)
	var pt = p+Vector2(-123,164)
	var action = TRAIN[focus] if own else ["ยิงโดน","ค้นบ้าน","เดินทาง","สวนกลับเมื่อกระสุนหมด","ทำงานที่ฐาน"][focus]
	var maxed = values[focus]>=56
	w.label_at(pt,TITLES[focus]+"  /  "+action+("   •   เต็มระดับ" if maxed else "   •   %d / 8"%int(fmod(values[focus],8))),18,MUTED)
	if own and branches[focus]:
		w.label_at(pt+Vector2(0,81),"สายที่เลือก   /   "+BRANCH[focus][branches[focus]-1],21,GOLD)
	elif own and maxed:
		w.label_at(pt+Vector2(0,38),"เลือกสายถาวรหนึ่งสาย",17,GOLD)
		for i in 2: w.chip(select_rect(w,i),["[Q] ","[E] "][i]+BRANCH[focus][i])
	else:
		w.label_at(pt+Vector2(0,55),"ระดับ 7 เลือกสายได้หนึ่งครั้ง" if own else "พัฒนาตามกิจกรรมของสมาชิก",19,GOLD)
		w.label_at(pt+Vector2(0,95),"แตะแถวทักษะหรือกด 1–5 เพื่อดูวิธีฝึก",17,MUTED)
