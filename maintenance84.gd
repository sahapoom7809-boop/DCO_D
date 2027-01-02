extends RefCounted

# A policy for the active community. Automatic orders spend only stock on hand.
const LIMITS=[-1,2,5,10,0]
var reserve=-1
var delay=0.
var worker=-1

func caption():
	return "ซ่อมรั้วอัตโนมัติ • ปิด" if reserve<0 else "ซ่อมอัตโนมัติ • สำรอง %d ชิ้น"%reserve

func cycle(w):
	reserve=LIMITS[(LIMITS.find(reserve)+1)%LIMITS.size()]
	delay=0.
	if w.auto_save: w.checkpoint()
	if reserve<0: return "ปิดรับงานใหม่ • งานที่จ่ายแล้วทำต่อจนเสร็จ"
	return "ใช้ 1 อะไหล่จากคลัง • เก็บไว้ %d • แตะเพื่อเปลี่ยน"%reserve

func eligible(w,g):
	if g.order!="base" or not w.supply.on_site(w,g) or g.life.has("trip"): return false
	if g.get("tower",false) or g.life.preference==8 or w.patrol.shift(w,g)!=0: return false
	if g.life.job in [6,7] or g.hp<55 or g.life.energy<22 or w.recovery_team.resting(g): return false
	if g.life.food<34 and w.stash.get("Food",0)>0: return false
	if g.life.job==0 and w.command.needs_doctor(w): return false
	return g.p.distance_to(w.gate(w.camp))<=19.

func choose(w):
	var best=null
	var score=-INF
	for g in w.members():
		if not eligible(w,g): continue
		var value=w.skills.expertise(w,4,g)+.1*w.rank_of(g.life.work)+(.21 if g.bio.perk==5 else 0.)
		if g.life.job==9: return g
		if g.life.job in w.command.batches: value-=1.
		if value>score:
			best=g
			score=value
	return best

func tick(w,dt):
	var c=w.construction
	var paid=c.job.get("maintenance84",false)
	if not paid and (reserve<0 or not c.job.is_empty() or not c.pending.is_empty()): return
	if w.camp==w.HOME or w.homestead.alarm:
		delay=2.
		return
	delay-=dt
	if delay>0.: return
	delay=1.
	if not paid and (w.stash.get("Parts",0)<=reserve or not w.defense.needs_repair(w,w.camp)): return
	if w.danger(w.gate(w.camp)) or not w.homestead.approach_clear(w,w.camp): return
	var g=choose(w)
	worker=g.id if g!=null else -1
	if paid or worker<0: return
	if w.supply.withdraw(w,"Parts",1)!=1: return
	c.begin(w,10,w.camp,w.gate(w.camp),120)
	c.job.maintenance84=true
	w.bonds.news(w,g.title+" รับงานซ่อมรั้วและประตู • ใช้ 1 อะไหล่จากคลัง")
	if w.auto_save: w.checkpoint()

func status(w):
	if w.homestead.alarm: return "รอให้ฐานปลอดภัย"
	if w.stash.get("Parts",0)<=reserve: return "รออะไหล่เกินยอดสำรอง"
	return "รอคนพร้อมเข้าเวรซ่อม"
