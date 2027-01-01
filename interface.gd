extends RefCounted

const INK=Color("0d1a20")
const PANEL=Color("14272e")
const TILE=Color("1d353c")
const MINT=Color("82dcc8")
const PALE=Color("abc6c8")
const CREAM=Color("f9f3e5")
const GOLD=Color("ffc16a")
const CORAL=Color("ff9477")

static func box(h,r,c,b=7.):
	b=minf(b,minf(r.size.x,r.size.y)*.4)
	var d=r.size
	var pts=PackedVector2Array()
	for v in [Vector2(b,0),Vector2(d.x-b,0),Vector2(d.x,b),Vector2(d.x,d.y-b),Vector2(d.x-b,d.y),Vector2(b,d.y),Vector2(0,d.y-b),Vector2(0,b)]:
		pts.append(r.position+v)
	h.draw_colored_polygon(pts,c)

static func label(h,font,r,txt,n=21,c=CREAM,align=HORIZONTAL_ALIGNMENT_CENTER):
	while n>14 and font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>r.size.x: n-=1
	h.draw_string(font,r.position+Vector2(0,roundf((r.size.y+font.get_ascent(n)-font.get_descent(n))*.5)),txt,align,r.size.x,n,c)

static func keycap(h,font,r,txt,lit=false):
	box(h,r,GOLD if lit else Color("28434a"),6.)
	label(h,font,r.grow(-6),txt,22,INK if lit else CREAM)

static func stroke(h,pt,points,c,k=1.,weight=2.4):
	var path=PackedVector2Array()
	for v in points: path.append(pt+Vector2(v[0],v[1])*k)
	h.draw_polyline(path,c,k*weight,true)

static func icon(h,pt,id,c,k=1.):
	match id:
		0:
			stroke(h,pt,[[-14,13],[-14,7],[-8,2],[4,2],[10,7],[10,13]],c,k)
			h.draw_arc(pt+Vector2(-2,-7)*k,6*k,0,TAU,22,c,2.4*k,true)
			stroke(h,pt,[[9,-12],[13,-9],[13,-5],[10,-2]],c,k)
			stroke(h,pt,[[12,2],[16,6],[16,11]],c,k)
		1:
			h.draw_arc(pt,14*k,0,TAU,36,c,2.4*k,true)
			stroke(h,pt,[[7,-7],[2,2],[-7,7],[-2,-2],[7,-7]],c,k,2)
		2:
			stroke(h,pt,[[-16,-3],[0,-15],[16,-3],[13,-3],[13,13],[-13,13],[-13,-3]],c,k)
			stroke(h,pt,[[-6,13],[-6,1],[6,1],[6,13]],c,k)
		3:
			stroke(h,pt,[[-5,-14],[5,-14],[5,-5],[14,-5],[14,5],[5,5],[5,14],[-5,14],[-5,5],[-14,5],[-14,-5],[-5,-5],[-5,-14]],c,k)
		4:
			for x in [-10,0,10]:
				stroke(h,pt,[[x-3,13],[x-3,-7],[x,-13],[x+3,-7],[x+3,13],[x-3,13]],c,k,2)
				stroke(h,pt,[[x-3,8],[x+3,8]],c,k,2)
		5:
			for y in [-7,3]: stroke(h,pt,[[-14,y+6],[0,y-3],[14,y+6]],c,k,3.)
		6:
			for x in [-6,6]: h.draw_arc(pt+Vector2(x,0)*k,9*k,0,TAU,30,c,2.4*k,true)
		7:
			stroke(h,pt,[[-11,0],[11,0]],c,k,3.)
			stroke(h,pt,[[0,-11],[0,11]],c,k,3.)
		8:
			stroke(h,pt,[[-7,-12],[10,0],[-7,12],[-7,-12]],c,k)
		9:
			for y in [-8,0,8]:
				var x=5 if y==0 else -5
				stroke(h,pt,[[-13,y],[13,y]],c,k)
				h.draw_circle(pt+Vector2(x,y)*k,3.5*k,c)
		10: stroke(h,pt,[[0,-6],[6,0],[0,6]],c,k)
		11:
			stroke(h,pt,[[-15,10],[-3,-11],[8,10]],c,k,3.)
			stroke(h,pt,[[2,2],[8,-8],[17,10]],c,k,3.)
			h.draw_circle(pt+Vector2(-12,-9)*k,3*k,c)
