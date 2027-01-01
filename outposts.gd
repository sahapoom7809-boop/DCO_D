extends RefCounted

const TYPES={3:"Rifle rounds",5:"Medkit",6:"Food",8:"Food",10:"fuel"}
const YIELD={"Rifle rounds":12,"Food":3,"Medkit":1,"fuel":45}
const LABEL={"Rifle rounds":"กระสุนไรเฟิล 12","Food":"อาหาร 3","Medkit":"ยา 1","fuel":"น้ำมัน 45%"}
const LIMIT=4
const RADIUS=16.
var sites={}
var paid=0
var fuel=0

func item(w,p):
	if p in w.city.landmarks: return {0:"Food",1:"Medkit"}.get(w.city.landmarks[p])
	return TYPES.get(w.city.buildings[p].kind) if p in w.city.buildings else null

func here(w):
	var room=w.city.room(w.player)
	if room==null: return null
	var p=w.city.levels[room].root
	return p if item(w,p)!=null else null

func covers(w,pos,pump=false):
	if sites.is_empty(): return false
	var point=w.city.surface(pos)
	for p in sites:
		if (not pump or sites[p]=="fuel") and p.distance_squared_to(point)<RADIUS*RADIUS: return true
	return false

func claim(w,p):
	if p==null or here(w)!=p: return "เข้าอาคารก่อน"
	if p in sites: return "ฐานย่อย • "+LABEL[sites[p]]+" ต่อวัน • เขตปลอดภัย 16 ม."
	if w.camp==w.HOME: return "ตั้งฐานหลักก่อน"
	if sites.size()>=LIMIT: return "ฐานย่อยครบ 4 แห่งแล้ว"
	if w.driving or w.homestead.alarm or p in w.tenure.nests or p in w.outskirts.active: return "ลงจากรถและจัดการภัยคุกคามก่อน"
	for e in w.enemies:
		if w.city.surface(e.p).distance_to(p)<RADIUS: return "กำจัดซอมบี้ทุกชั้นและรอบอาคารในรัศมี 16 ม."
	if w.tenure.influence<100 or w.stash.get("Parts",0)<3: return "ต้องมีอิทธิพล 100 และอะไหล่ในคลัง 3"
	w.tenure.influence-=100
	w.supply.withdraw(w,"Parts",3)
	sites[p]=item(w,p)
	paid=w.defense.day
	return "ยึดสำเร็จ • เริ่มรับ"+LABEL[sites[p]]+" วันพรุ่งนี้"

func pay(w):
	if sites.is_empty() or w.camp==w.HOME or paid>=w.defense.day: return
	paid=w.defense.day
	var report=[]
	for key in sites.values():
		if key=="fuel":
			fuel=mini(100,fuel+YIELD[key])
			report.append("น้ำมันสำรอง "+str(fuel)+"%")
		else:
			w.supply.store(w,key,YIELD[key])
			report.append(LABEL[key])
	w.bonds.news(w,"ฐานย่อย • "+" / ".join(report))

func save():
	return [sites.keys(),paid,fuel]

func valid(data):
	if not data is Array or data.size()!=3 or not data[0] is Array or data[0].size()>LIMIT: return false
	for p in data[0]:
		if not p is Vector2 or not p.is_finite() or p.length()>550 or data[0].count(p)>1: return false
	return data[1] is int and data[1]>=0 and data[2] is int and data[2]>=0 and data[2]<=100

func restore(w,data):
	sites.clear()
	for p in data[0]:
		if item(w,p)!=null: sites[p]=item(w,p)
	paid=data[1]
	fuel=data[2] if "fuel" in sites.values() else 0
