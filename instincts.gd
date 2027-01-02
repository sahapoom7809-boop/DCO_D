extends RefCounted

# Derive a stable temperament from the saved roll, independent of outfit.
const NAMES=["ใจเย็น","ห่วงเพื่อน","กล้าชน","รอบคอบ","รักสงบ","ขยัน"]
const PLUS=["ลดเวลารอยิง 10%","ช่วยคุ้มกันคนเจ็บ • ขวัญทีมดีขึ้น","ประชิดแรงขึ้น 1 หน่วย","เสียงฝีเท้าลด 30%","ฟื้นกำลังเร็วขึ้น 25%","ฝึกวิชาชีพเร็วขึ้น 25%"]
const MINUS=["เดินช้าลง 5%","เสียขวัญเมื่อเพื่อนบาดเจ็บ","ใช้แรงวิ่งเพิ่ม 20%","ถอยเร็วเมื่อศัตรูเข้าประชิด","รอยิงนานขึ้น 12%","ใช้แรงวิ่งเพิ่ม 15%"]

func temperament(b):
	return preload("res://character79.gd").nature(b)

func name_of(b):
	return NAMES[temperament(b)]

func cadence(b):
	return [0.9,1.,1.,1.,1.12,1.][temperament(b)]

func stamina(b):
	return [1.,1.,1.2,1.,1.,1.15][temperament(b)]

func steps(b):
	return .7 if temperament(b)==3 else 1.

func pace(b):
	return .95 if temperament(b)==0 else 1.

func resolve(b):
	return [2.6,2.4,1.48,3.55,3.05,2.3][temperament(b)]

func team_spirit(w,g,dt):
	var offset=0.
	for peer in w.guards:
		if not peer.joined or peer.id==g.id or g.p.distance_squared_to(peer.p)>81.: continue
		if peer.hp>0 and temperament(peer.bio)==1: offset+=.22
		if peer.hp<35 and temperament(g.bio)==1: offset-=.36
	if w.player.distance_squared_to(g.p)<81. and temperament(w.people[0])==1: offset+=.22
	g.life.mood=clampf(g.life.mood+dt*clampf(offset,-.5,.4),0.,100.)

func bite(w,g=null):
	if g==null: return maxi(1,10-w.protection()-(5 if w.inherited(2) else 2 if w.talent(3) else 0)-w.skills.block_hit()-int(w.skills.unlocked(w,3)))
	var resist=2 if g.bio.get("founder",false) and g.bio.perk==3 else 5 if not g.bio.get("founder",false) and g.bio.perk==2 else 0
	var armor=0
	if not g.has("faction") and w.personal.packs.has(g.id):
		var worn=w.personal.packs[g.id].worn
		armor=int("Helmet" in worn)+2*int("Vest" in worn)
	return maxi(1,10-resist-armor-w.skills.block_hit(g)-int(w.skills.unlocked(w,3,g)))

func shot(w,index,dist,g=null,human=false):
	var profile=w.people[0] if g==null else g.bio
	var close=w.inherited(8) if g==null else profile.perk==8
	var power=[1,2,2,3,1,5][index]*(2 if close and dist<3.5 else 1)
	power+=w.skills.hit_bonus(0,g)
	return power*(9 if human else 1)

func punch(w,base,g=null,human=false):
	var b=w.people[0] if g==null else g.bio
	return (base+w.skills.hit_bonus(3,g)+int(temperament(b)==2))*(9 if human else 1)

func target(w,g,mobilized,reach):
	var best=null
	var score=INF
	var post=w.homestead.posts.get(g.id) if mobilized else null
	var caring=temperament(g.bio)==1
	var enemies=w.enemies
	if g.joined and not w.townsfolk.hostile.is_empty(): enemies=enemies+w.townsfolk.hostile
	for e in enemies:
		if e.hp<=0 or e.get("in_car",false): continue
		var d=e.p.distance_to(g.p)
		if d>reach: continue
		# A crouching leader can bypass a quiet street. Break silence to
		# protect the group from a closing attacker or a direct threat.
		if g.joined and g.order=="follow" and w.patrol.stance!=0 and w.senses.quiet and not mobilized and not e.has("faction"):
			if e.get("mode","idle")!="chase" and d>2.4 and e.p.distance_to(w.player)>2.4: continue
		if mobilized and not w.homestead.intruders.is_empty() and e not in w.homestead.intruders and d>2.2: continue
		if mobilized and not w.patrol.can_shoot(g) and not w.homestead.inside(w,w.camp,e.p) and d>1.13: continue
		var cost=d
		if post!=null and post.hp>0 and d>2.2 and not e.has("faction"):
			if e==post: cost-=7.
			elif w.homestead.sector(e.p-w.camp)!=w.homestead.sector(post.p-w.camp): continue
		if e.get("variant",0)==3: cost-=3.
		if e.get("variant",0)==4 and d<3. and g.ammo>0: cost+=3.
		if d<1.65: cost-=12.
		if g.joined:
			if not w.driving and e.p.distance_squared_to(w.player)<4.: cost-=5.5
			for peer in w.guards:
				if peer==g or not peer.joined or peer.in_car or peer.hp<=0 or peer.p.distance_squared_to(e.p)>3.61: continue
				cost-=6. if caring or peer.hp<46 else 3.
				break
		if e.hp<=1: cost-=.6
		if cost<score and (w.daily.shot(w,g.p,e.p) if w.patrol.can_shoot(g) and g.joined else w.clear_line(g.p,e.p)):
			score=cost
			best=e
	return best

func retreat(w,g,threat,dt):
	var away=threat.direction_to(g.p)
	if away.is_zero_approx(): away=Vector2.UP
	var best=Vector2.ZERO
	var high=-INF
	var refuge=w.player if g.joined and g.get("order","")=="follow" else g.home
	for a in [0.,.66,-.66,1.24,-1.24,1.75,-1.75,2.36,-2.36]:
		var dir=away.rotated(a)
		var q=g.p+dir*1.3
		if not w.floor_clear(q) or not w.clear_line(g.p,q) or w.occupied_by_actor(q,g.body): continue
		var score=dir.dot(away)*2.+dir.dot(g.p.direction_to(refuge))*.55
		if g.joined and g.order=="follow" and q.distance_squared_to(w.player)<1.69: score-=2.
		for enemy in w.enemies:
			var gap=q.distance_squared_to(enemy.p)
			if gap<9.: score-=3.5/(.35+gap)
		if w.clear_line(q,threat): score+=.5
		if score>high:
			best=dir
			high=score
	if best.is_zero_approx(): return false
	w.move_member(g,best*dt*3.45*w.pace(g))
	g.body.position=w.pos(g.p)
	g.task="ถอยตั้งหลัก"
	g.repath=0.
	w.stride(g.body,dt,1.)
	return true

func outnumbered(w,g):
	var n=0
	for e in w.enemies:
		if g.p.distance_squared_to(e.p)<12.25: n+=1
	return n>=3

func seek_bullets(w,g,dt):
	if not g.joined or w.camp==w.HOME or not w.supply.automatic or w.supply.stored(w)<=0: return false
	if w.supply.on_site(w,g):
		w.supply.issue(w,g)
		return g.ammo>0
	if g.order!="base" or g.p.distance_squared_to(w.camp)>1225.: return false
	g.task="กลับไปเติมกระสุน"
	w.go_to(g,w.gate(w.camp)+Vector2.UP,dt,3.55,.3)
	return true
