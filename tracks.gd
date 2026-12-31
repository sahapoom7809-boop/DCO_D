extends RefCounted

# One byte per three-metre square. Bits 0..3 store unique undirected
# links, bit 4 marks visits. Repeated journeys do not grow the save.
const SIDE=249
const HALF=124
const DIR=[Vector2i(1,0),Vector2i(1,1),Vector2i(0,1),Vector2i(-1,1)]
var bits=PackedByteArray()
var lines=PackedVector2Array()
var previous=null
var body=null

func _init():
	bits.resize(SIDE*SIDE)

func cell(p):
	return Vector2i((p/3.).round())

func index_of(c):
	return (c.y+HALF)*SIDE+c.x+HALF

func restore(data):
	if not data is PackedByteArray or data.size()!=SIDE*SIDE: return
	bits=data.duplicate()
	lines.clear()
	previous=null
	for i in bits.size():
		if not (bits[i]&15): continue
		var c=Vector2i(i%SIDE-HALF,int(i/SIDE)-HALF)
		for j in 4:
			if bits[i]&(1<<j):
				lines.append(Vector2(c)*3.)
				lines.append(Vector2(c+DIR[j])*3.)

func record(w):
	var c=cell(w.city.surface(w.player))
	if absi(c.x)>=HALF or absi(c.y)>=HALF or w.city.upstairs(w.player):
		previous=null
		return
	if body!=w.hero:
		previous=null
		body=w.hero
	if previous==c: return
	var a=previous
	previous=c
	bits[index_of(c)]|=16
	if a==null: return
	var d=c-a
	if absi(d.x)>1 or absi(d.y)>1: return
	if d.y<0 or (d.y==0 and d.x<0):
		a=c
		d=-d
	var flag=1<<DIR.find(d)
	var idx=index_of(a)
	if bits[idx]&flag: return
	bits[idx]|=flag
	lines.append(Vector2(a)*3.)
	lines.append(Vector2(a+d)*3.)

func draw(w,origin,scale_px):
	if lines.is_empty(): return
	w.hud.draw_set_transform(origin,0.,Vector2.ONE*scale_px)
	w.hud.draw_multiline(lines,Color("122f31"),4.1/scale_px)
	w.hud.draw_multiline(lines,Color("7ef0cf"),2.05/scale_px)
	w.hud.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	w.label_at(origin+Vector2(-603,208),"เส้นสีเขียว • เส้นทางที่เคยผ่าน",16,Color("7ef0cf"))
