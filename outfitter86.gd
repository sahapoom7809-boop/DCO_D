extends RefCounted

const MELEE=["Cleaver","Sledge","Saber","Baton"]
const ITEMS=["ToolKit","ProKit","Spare","Hardhat","CombatHelm","Jacket","Plate","Gloves","Gauntlets","Hikers","Boots","Daypack","Ruck","Juice","Ration","Beans","Saline","Painkiller","Gauze","Electrolyte"]
const GROUPS=[["Helmet","Hardhat","CombatHelm"],["Vest","Jacket","Plate"],[],["Gloves","Gauntlets"],["Hikers","Boots"],["Daypack","Ruck"]]
const ARMOR={"Helmet":1,"Hardhat":1,"CombatHelm":2,"Jacket":1,"Vest":2,"Plate":3,"Gauntlets":1,"Boots":1}
const DATA={
	"Cleaver":["มีดปังตอ",.62,"ฟันเร็ว • ใช้แรง 5"],
	"Sledge":["ค้อนปอนด์",4.2,"ทุบหนัก • กวาด 2 ตัว"],
	"Saber":["ดาบลาดตระเวน",1.2,"ระยะ 2 ม. • ฟัน 3 ตัว"],
	"Baton":["กระบองยาม",.55,"ผลักถอย • ตี 2 ตัว"],
	"ToolKit":["ชุดซ่อมรถ",2.1,"จอดรถแล้วกดซ่อม [R]"],
	"ProKit":["ชุดซ่อมรถหนัก",3.6,"ซ่อมเพิ่ม 35 • ใช้เมื่อชุดปกติหมด"],
	"Spare":["ยางอะไหล่",7.,"เปลี่ยนในเมนูรถ"],
	"Hardhat":["หมวกช่าง",.55,"เกราะ +1"],
	"CombatHelm":["หมวกยุทธวิธี",1.65,"เกราะ +2"],
	"Jacket":["เสื้อหนัง",1.1,"เกราะ +1"],
	"Plate":["เกราะแผ่นเหล็ก",5.8,"เกราะ +3"],
	"Gloves":["ถุงมือจับกระชับ",.16,"ตีใช้แรงน้อยลง 20%"],
	"Gauntlets":["ถุงมือเสริมเหล็ก",.64,"เกราะ +1"],
	"Hikers":["รองเท้าเดินป่า",.75,"ลดผลน้ำหนักต่อการวิ่ง 30%"],
	"Boots":["รองเท้าหุ้มข้อ",1.35,"เกราะ +1"],
	"Daypack":["เป้เดินทาง",.72,"16 ช่อง • 32 กก."],
	"Ruck":["เป้สนาม",1.45,"20 ช่อง • 42 กก."],
	"Juice":["น้ำผลไม้",.34,"อาหาร +10 • กำลัง +32"],
	"Ration":["เสบียงสนาม",.8,"อาหาร +70 • กำลัง +25"],
	"Beans":["ถั่วกระป๋อง",.44,"อาหาร +36"],
	"Saline":["น้ำเกลือ",.6,"ชีวิต +20 • กำลัง +20"],
	"Painkiller":["ยาแก้ปวด",.06,"ชีวิต +12"],
	"Gauze":["ผ้าก๊อซห้ามเลือด",.14,"ชีวิต +26"],
	"Electrolyte":["เกลือแร่",.45,"กำลัง +48"]}
const RECOVERY={"Juice":[10,32,0],"Ration":[70,25,0],"Beans":[36,0,0],"Saline":[0,20,20],"Painkiller":[0,0,12],"Gauze":[0,0,26],"Electrolyte":[0,48,0]}
const STACK_SIZE={"Pistol rounds":50,"Rifle rounds":30,"Shells":15,"Parts":5,"Food":4,"Medkit":3,"Bandage":5,"Water":3,"Snack":5,"Coffee":3,"Cure":3}
const AMMO=[.012,.023,.012,.04,.012,.023]
const LOADED=[8,12,6,3,15,5]
var remote_page=0
var message=""

func group(k):
	for i in GROUPS.size():
		if k in GROUPS[i]: return i
	return -1

func equipped(worn,i):
	for k in GROUPS[i]:
		if k in worn: return k
	return ""

func armor(worn):
	var n=0
	for k in worn: n+=ARMOR.get(k,0)
	return n

func limit(worn):
	return [20,42] if "Ruck" in worn else [16,32] if "Daypack" in worn else [12,24]

func stack(k):
	return STACK_SIZE.get(k,4 if k in RECOVERY else 1)

func kg(w,k):
	return DATA[k][1] if k in DATA else w.field.KG.get(k,.35)

func usage(w,b=null):
	var worn=w.worn if b==null else b.worn
	var n=0
	var mass=0.
	if b==null:
		mass=w.field.mass(w)
		var contents=w.carried()
		for k in contents: n+=ceili(maxi(0,contents[k]-int(k in worn))/float(stack(k)))
	else:
		for k in b.pockets:
			var amount=quantity(b,k)
			n+=ceili(maxi(0,amount-int(k in worn))/float(stack(k)))
			mass+=amount*kg(w,k)
		for i in 6: mass+=AMMO[i]*(b.rounds[i] if i<2 else b.cylinders[i-2])
	return [n,mass]

func quantity(b,k):
	if k in b.gear: return b.gear[k]
	if k in b.counts: return b.counts[k]
	if k in ["Pistol rounds","Rifle rounds"]: return b.reserve[int(k=="Rifle rounds")]
	if k in ["Food","Parts","Medkit"]: return b[{"Food":"meals","Parts":"parts","Medkit":"kits"}[k]]
	return int(k in b.owned)

func fits(w,k,amount,loaded=-1,b=null):
	if k=="Power cell": return amount
	var worn=w.worn if b==null else b.worn
	var current=usage(w,b)
	var cap=limit(worn)
	var size=stack(k)
	var count=(w.carried().get(k,0) if b==null else quantity(b,k))-int(k in worn)
	var space=(cap[0]-current[0])*size+posmod(-count,size)
	var i=w.stock.GUNS.find(k)
	var extra=AMMO[i]*(LOADED[i] if loaded<0 else loaded) if i>=0 else 0.
	var by_mass=floori((cap[1]-current[1]-extra+.00001)/kg(w,k))
	return maxi(0,mini(amount,mini(space,by_mass)))

func wear(w,k):
	var before=w.worn.duplicate()
	var old=equipped(before,group(k))
	w.worn.erase(old)
	if old!=k: w.worn.append(k)
	var cap=limit(w.worn)
	var load_now=usage(w)
	if (load_now[0]>cap[0] or load_now[1]>cap[1]) and (old==k or group(k)==5 and cap[0]<limit(before)[0]):
		w.worn=before
		message="ฝากของก่อน • เป้จะเกินความจุ"
		return
	w.show_armor()
	message=("ถอด " if old==k else "สวม ")+w.thai(k)

func consume(w,k):
	if k not in RECOVERY:
		message=DATA[k][2]
		return
	var a=RECOVERY[k]
	var prev=[w.food,w.energy,w.hp]
	w.food=minf(100.,w.food+a[0]) if a[0]>0 else w.food
	if a[1]>0: w.energy=maxf(w.energy,minf(w.skills.max_energy(w),w.energy+a[1]))
	if a[2]>0: w.hp=maxi(w.hp,mini(w.recovery_team.cap(w),w.hp+a[2]))
	if prev!=[w.food,w.energy,w.hp]:
		w.stock.counts[k]-=1
		message="ใช้ "+w.thai(k)+" แล้ว"
	else: message="ยังไม่ต้องใช้"

func supply(w):
	var rng=RandomNumberGenerator.new()
	rng.seed=w.run_seed+8600
	var pools=[["ToolKit","Spare","ProKit","Sledge","Hardhat","Gloves"],["Plate","CombatHelm","Baton","Saber","Gauntlets","Ration"],["Ruck","Boots","Daypack","Hikers","Jacket"],["Saline","Painkiller","Gauze","Electrolyte"],["Juice","Beans","Cleaver","Ration"]]
	var seq=[0,0,0,0,0]
	for c in w.caches.values():
		var i=-1
		match c.kind:
			"TOOLBOX","GARAGE","WORKBENCH": i=0
			"GUN LOCKER","AMMO": i=1
			"DRAWERS","WARDROBE","CLOSET": i=2
			"MEDICINE","ตู้เวชภัณฑ์","VANITY": i=3
			"PANTRY","FRIDGE": i=4
		if i<0 or (seq[i]>=pools[i].size() and rng.randf()>.56): continue
		var k=pools[i][seq[i]%pools[i].size()]
		if k=="Cleaver" and c.kind=="FRIDGE": continue
		c.items[k]=1
		seq[i]+=1

func valid_worn(row):
	var used=[]
	for k in row:
		var i=group(k)
		if i<0 or i in used: return false
		used.append(i)
	return true

func visuals(w):
	for k in GROUPS[3]+GROUPS[4]+GROUPS[5]:
		var tint={"Gloves":"a3754e","Gauntlets":"5f747b","Hikers":"a48553","Boots":"333d48","Daypack":"6d8c82","Ruck":"687047"}[k]
		for j in 2:
			var label=k+str(j)
			if not w.armor_models.has(label):
				var side=j*2-1
				match group(k):
					3:
						var hand=w.hero.get_meta("limbs")[j*3+2]
						w.armor_models[label]=w.oval(hand,Vector3(0,-.012,0),Vector3(.094,.15,.118),tint)
					4:
						var ankle=w.hero.get_child(j).get_child(1).get_node("Ankle")
						w.armor_models[label]=w.oval(ankle,Vector3(0,.033,-.017),Vector3(.145,.15,.178),tint)
					5:
						var height=.31 if k=="Ruck" else .19
						var pouch=w.block(w.hero,Vector3(.22*side,1.145,.25),Vector3(.118,height,.17),tint)
						w.block(pouch,Vector3(0,height*.24,0),Vector3(.125,.031,.18),"433e31")
						w.armor_models[label]=pouch
			w.armor_models[label].visible=k in w.worn

	for k in ["Hardhat","CombatHelm","Jacket","Plate"]:
		if not w.armor_models.has(k):
			var helmet=group(k)==0
			var color={"Hardhat":"dc9b32","CombatHelm":"36464c","Jacket":"633725","Plate":"34434a"}[k]
			var part=w.oval(w.hero.get_node("Head") if helmet else w.hero,Vector3(0,.085,.012) if helmet else Vector3(0,1.25,0),Vector3(.292,.205,.32) if helmet else Vector3(.59,.57,.43),color)
			w.armor_models[k]=part
			if helmet: w.block(part,Vector3(0,-.13,-.38),Vector3(.87,.12,.37),color)
			else: w.block(part,Vector3(0,0,-.42),Vector3(.58,.55,.19),color)
		w.armor_models[k].visible=k in w.worn

func icon(h,k,edge,gold):
	var dark=Color("21323b")
	var color=[Color("e7a545"),Color("72c8b4"),Color("8bb7db"),Color("df8367")][DATA.keys().find(k)%4]
	var i=group(k)
	if k in MELEE:
		h.draw_line(Vector2(-17,19),Vector2(13,-13),gold,6,true)
		if k=="Sledge": h.draw_line(Vector2(1,-21),Vector2(22,-3),edge,14,true)
		else: h.draw_line(Vector2(-6,6),Vector2(19,-19),edge,15 if k=="Cleaver" else 7,true)
	elif i==0:
		h.draw_circle(Vector2.ZERO,19,color)
		h.draw_rect(Rect2(-23,1,46,22),dark)
		h.draw_rect(Rect2(-22,0,44,5),edge)
	elif i==1 or i==5:
		h.draw_rect(Rect2(-18,-19,36,39),color)
		h.draw_rect(Rect2(-8,-20,16,11),dark)
		h.draw_rect(Rect2(-13,1,26,13),dark)
		if i==5: h.draw_rect(Rect2(-23,-7,46,7),edge)
	elif i==3:
		h.draw_rect(Rect2(-12,-4,28,22),color)
		for j in 4: h.draw_rect(Rect2(-12+7*j,-18+abs(j-1)*3,6,19),color)
		h.draw_line(Vector2(-10,10),Vector2(-20,-2),color,8)
	elif i==4:
		h.draw_rect(Rect2(-16,-19,19,32),color)
		h.draw_rect(Rect2(-16,4,37,13),color)
		h.draw_rect(Rect2(-18,15,41,4),edge)
	elif k=="Spare":
		h.draw_arc(Vector2.ZERO,15,0,TAU,32,edge,10)
	elif k in ["ToolKit","ProKit"]:
		h.draw_rect(Rect2(-10,-16,20,12),edge,false,4)
		h.draw_rect(Rect2(-22,-10,44,26),color)
		h.draw_rect(Rect2(-22,-2,44,4),dark)
		h.draw_rect(Rect2(-4,-4,8,9),edge)
	else:
		h.draw_rect(Rect2(-13,-19,26,38),color)
		h.draw_rect(Rect2(-14,-21,28,5),edge)
		h.draw_rect(Rect2(-10,-2,20,5),Color.WHITE)
		if RECOVERY[k][2]>0: h.draw_rect(Rect2(-2,-10,5,20),Color.WHITE)
