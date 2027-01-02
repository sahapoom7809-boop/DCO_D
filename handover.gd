extends RefCounted

var catalog=preload("res://catalog.gd").new()
const FIELDS={"Medkit":"kits","Food":"meals","Parts":"parts"}
const GOLD=Color("f4ca84")
const MINT=Color("99e4c8")
var shown=false
var cursor=0
var message=""

func blocked(w,g):
	if not w.supply.on_site(w,g) or not w.homestead.inside(w,w.camp,w.player): return "ทั้งสองคนต้องอยู่ในฐาน"
	if w.driving or w.searching!=null or w.loading>0 or w.swing_time>0 or not w.openings.vault.is_empty(): return "หยุดกิจกรรมก่อนส่งของ"
	if w.homestead.alarm or w.danger(w.player) or w.danger(g.p): return "รอให้บริเวณฐานปลอดภัยก่อน"
	return ""

func count(b,k):
	if k in FIELDS: return b[FIELDS[k]]
	if k in b.counts: return b.counts[k]-int(k in b.worn)
	if k in b.gear: return b.gear[k]-int(k in b.worn)
	if k in ["Pistol rounds","Rifle rounds"]: return b.reserve[int(k=="Rifle rounds")]
	return int(k in b.owned)

func add(b,k,n):
	if k in FIELDS: b[FIELDS[k]]+=n
	elif k in b.counts: b.counts[k]+=n
	elif k in b.gear: b.gear[k]+=n
	else: b.reserve[int(k=="Rifle rounds")]+=n

func loaded(b,k):
	var i=catalog.GUNS.find(k)
	return b.rounds[i] if i<2 else b.cylinders[i-2]

func move_item(w,g,whole):
	message=blocked(w,g)
	if message!="": return
	var bags=[w.personal.capture(w),w.personal.kit(g).duplicate(true)]
	var side=int(cursor>=64)
	var a=bags[side]
	var b=bags[1-side]
	var k=a.pockets[cursor%64]
	var amount=count(a,k)
	if amount<=0:
		message="เลือกสิ่งของในกระเป๋าก่อน"
		return
	if not whole: amount=1
	if k in a.owned:
		if k in b.owned:
			message="ผู้รับมีอาวุธชนิดนี้อยู่แล้ว"
			return
		if k in catalog.GUNS:
			var i=catalog.GUNS.find(k)
			var field="rounds" if i<2 else "cylinders"
			b[field][i if i<2 else i-2]=loaded(a,k)
			a[field][i if i<2 else i-2]=0
		a.owned.erase(k)
		b.owned.append(k)
		if a.preferred==k: a.preferred="Fists"
		if a.selected==k:
			a.selected=a.preferred
			if a.selected=="Fists":
				for tool in a.owned:
					if tool in w.CLOSE:
						a.selected=tool
						a.preferred=tool
						break
	else:
		add(a,k,-amount)
		add(b,k,amount)
	var used=w.outfit.usage(w,b)
	var cap=w.outfit.limit(b.worn)
	if used[0]>cap[0] or used[1]>cap[1]:
		message="กระเป๋าผู้รับเต็ม • ลองส่งทีละชิ้น"
		return
	var prev=w.selected
	w.personal.apply_bag(w,bags[0])
	w.personal.packs[g.id]=bags[1]
	if prev!=w.selected: w.choose_weapon(w.selected)
	var names=[w.people[0].name,g.title]
	message="%s ส่ง%s ×%d ให้ %s แล้ว"%[names[side],w.thai(k),amount,names[1-side]]
	if w.auto_save: w.checkpoint()

func rect(w,i):
	var p=w.hud.size*.5
	if i==-1: return Rect2(p+Vector2(-538,-306),Vector2(220,54))
	if i==-2: return Rect2(p+Vector2(-512,200),Vector2(496,70))
	if i==-3: return Rect2(p+Vector2(16,200),Vector2(496,70))
	var j=i%64
	return Rect2(p+Vector2((-529 if i<64 else 29)+(j%8)*62,-165+floori(j/8.)*39),Vector2(60,38))

func input(w,g,key,pt):
	if key in [KEY_G,KEY_V] or rect(w,-1).has_point(pt):
		shown=false
	elif key==KEY_ENTER or rect(w,-2).has_point(pt): move_item(w,g,false)
	elif key==KEY_SPACE or rect(w,-3).has_point(pt): move_item(w,g,true)
	else:
		var old=cursor
		match key:
			KEY_LEFT: cursor=posmod(cursor-1,128)
			KEY_RIGHT: cursor=(cursor+1)%128
			KEY_UP: cursor=posmod(cursor-8,128)
			KEY_DOWN: cursor=(cursor+8)%128
			KEY_TAB: cursor=(cursor+64)%128
		for i in 128:
			if rect(w,i).has_point(pt): cursor=i
		if old!=cursor: message=""
	w.hud.queue_redraw()
	return true

func draw(w,g,p):
	w.chip(rect(w,-1),"กลับ [G]")
	w.label_at(p+Vector2(-267,-271),"ส่งของในฐาน",25,GOLD)
	w.label_at(p+Vector2(-48,-271),"เลือกของจากฝั่งผู้ให้",19,MINT)
	var bags=[w.personal.capture(w),w.personal.kit(g)]
	var names=[w.people[0].name,g.title]
	for side in 2:
		var b=bags[side]
		var pos=rect(w,64*side).position
		var who="คุณ • " if side==0 else "สมาชิก • "
		w.tailor.cast.picture(w.hud,[w.people[0],g.bio][side].face,Rect2(pos-Vector2(0,74),Vector2(58,58)))
		w.journey.chat.fit(w,pos+Vector2(72,-40),who+names[side],410,22,GOLD if side==int(cursor>=64) else MINT)
		w.journey.chat.fit(w,pos+Vector2(72,-12),"ถืออยู่ • "+w.thai(b.selected),410,16,Color("c1cecc"))
		for j in 64:
			var r=rect(w,j+side*64)
			var k=b.pockets[j]
			var n=count(b,k)
			var focus=cursor==j+side*64
			w.hud.draw_rect(r,Color("574432") if focus else Color("21383c" if n else "192a30"))
			w.hud.draw_rect(r,GOLD if focus else Color("405b5c"),false,3 if focus else 1)
			if n<=0: continue
			w.item_art(r.get_center(),k,.54)
			if n>1 or k in catalog.GUNS:
				var s=str(loaded(b,k) if k in catalog.GUNS else n)
				w.hud.draw_rect(Rect2(r.end-Vector2(33,20),Vector2(32,19)),Color("081215e6"))
				w.label_at(r.end-Vector2(30,4),s,16,MINT)
	var side=int(cursor>=64)
	var source=bags[side]
	var k=source.pockets[cursor%64]
	var hint="แตะช่องสิ่งของ • ใช้ลูกศรหรือ Tab เพื่อเปลี่ยนฝั่ง"
	if count(source,k)>0:
		hint="ส่ง%sให้ %s"%[w.thai(k),names[1-side]]
		if k in catalog.GUNS: hint+="  •  กระสุนในปืน %d นัด"%loaded(source,k)
	w.journey.chat.fit(w,p+Vector2(-512,167),message if message!="" else hint,1024,21,MINT)
	w.chip(rect(w,-2),"ส่ง 1 ชิ้น [Enter]")
	w.chip(rect(w,-3),"ส่งทั้งกอง [Space]")
