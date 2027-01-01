extends RefCounted

# Menu illustration, in design coordinates relative to the horizon.
var h
var origin
var rng=RandomNumberGenerator.new()
func poly(pts,c):
	var path=PackedVector2Array()
	for p in pts: path.append(origin+Vector2(p[0],p[1]))
	h.draw_colored_polygon(path,Color(c))

func line(a,b,c,width=2.):
	h.draw_line(origin+Vector2(a[0],a[1]),origin+Vector2(b[0],b[1]),Color(c),width,true)

func tree(x,y,s,c):
	line([x,y],[x,y-s],c,maxf(1.,s*.026))
	for i in 6:
		var w=s*(.047+i*.019)
		var v=y-s+i*.126*s
		poly([[x,v],[x+w,v+s*.24],[x,v+s*.19],[x-w,v+s*.24]],c)

func ridge(start,end,base,amplitude,c,trees):
	var points=[]
	for i in range(start,end+25,24):
		var y=base+amplitude*(sin(i*.012+base)+.27*sin(i*.04))+rng.randf_range(-5,5)
		points.append([i,y])
		if trees:
			for j in 2: tree(i+j*10,y+6,rng.randf_range(11.,39.),c)
	points.append([end+25,510])
	points.append([start,510])
	poly(points,c)

func tower():
	var ink="102329"
	for x in [42,125]:
		line([x,-183],[x+(-14 if x==42 else 14),111],ink,9)
	for i in 4:
		var y=-178+i*65
		var left=42-3*i
		var right=125+3*i
		line([left,y],[right+3,y+65],ink,4)
		line([right,y],[left-3,y+65],ink,4)
		line([left,y],[right,y],ink,4)
	poly([[14,-185],[153,-185],[153,-175],[14,-175]],ink)
	for x in range(16,154,17): line([x,-203],[x,-182],ink,2)
	line([15,-204],[153,-204],ink,2)
	poly([[31,-186],[31,-237],[137,-237],[137,-186]],ink)
	for i in 5:
		var x=37+19*i
		poly([[x,-231],[x+15,-231],[x+15,-211],[x,-211]],"ffcf83" if i<3 else "c27952")
	poly([[17,-236],[82,-260],[152,-238],[152,-233],[17,-233]],ink)
	line([86,-247],[86,-324],ink,3)
	line([70,-296],[102,-296],ink,2)
	line([90,-321],[164,-52],ink,1.1)
	h.draw_circle(origin+Vector2(86,-324),10,Color("ff664d33"))
	h.draw_circle(origin+Vector2(86,-324),3.8,Color("ff7965"))
	for i in 19:
		var t=float(i)/18
		var x=156+180*t
		line([x-10,-205+55*(t-.056)+35*sin((t-.056)*PI)],[x,-205+55*t+35*sin(t*PI)],ink,1.7)
		if i%3==2: h.draw_circle(origin+Vector2(x,-200+55*t+35*sin(t*PI)),2.7,Color("ffcd78"))

func draw(canvas):
	h=canvas
	origin=canvas.size*.5+Vector2(253,93)
	rng.seed=560
	var start=-ceili(origin.x)-35
	var end=ceili(h.size.x-origin.x)+40
	var top=-origin.y
	var colors=[Color("0e242e"),Color("29505b"),Color("a07161"),Color("faad61"),Color("f8c27c")]
	for i in 160:
		var t=4.*i/160
		h.draw_rect(Rect2(0,i*(50.-top)/160.,h.size.x,(50.-top)/160.+1),colors[int(t)].lerp(colors[int(t)+1],fmod(t,1.)))
	var sun=origin+Vector2(-16,-143)
	for i in range(9,0,-1): h.draw_circle(sun,149+i*16,Color("ff984610"))
	h.draw_circle(sun,149,Color("ffde98"))
	for i in 35:
		var x=rng.randf_range(-470,500)
		var y=rng.randf_range(-330,-33)
		var size=rng.randf_range(35,180)
		poly([[x,y],[x+size*.44,y-4],[x+size,y+2],[x+15,y+2]],"fbd4a22b")
	for i in 8:
		var x=rng.randf_range(-263,-69)
		var y=rng.randf_range(-269,-165)
		var s=rng.randf_range(4.,11.)
		line([x-s,y-s*.35],[x,y],"233940",1.7)
		line([x,y],[x+s*.7,y-s*.49],"233940",1.7)
	ridge(start,end,-61,37,"92675c",false)
	for i in 28:
		var x=-410+i*16
		var y=rng.randi_range(-83,-25)
		h.draw_rect(Rect2(origin+Vector2(x,y),Vector2(15,120)) ,Color("70585a"))
		if i%4==0: line([x+7,y],[x+7,y-23],"70585a",1.6)
	ridge(start,end,-12,29,"495357",false)
	ridge(start,end,53,40,"293f43",true)
	tower()
	for x in range(215,end,33): tree(x,78,rng.randf_range(130,320),"172e33")
	tree(330,84,399,"12262c")
	for i in 20:
		var x=-430+rng.randi_range(-50,172)
		tree(x,114,rng.randf_range(70,256),"11282f")
	poly([[-15,45],[190,14],[end,15],[end,450],[-15,450]],"102329")
	for i in 6: h.draw_rect(Rect2(origin+Vector2(12+i*28,57),Vector2(14,10)),Color("ffbd6f"))
	poly([[-430,68],[-180,118],[0,94],[238,79],[end,45],[end,510],[-430,510]],"0b1b22")
	for x in range(-85,end,50):
		line([x,94],[x,49],"0b1b22",4.)
		line([x,55],[x+50,55],"0b1b22",1.6)
		line([x,67],[x+50,67],"0b1b22",1.6)
	# Darken only the menu side of the illustration.
	h.draw_rect(Rect2(0,0,origin.x-482,h.size.y),Color("0b1920"))
	for i in 180:
		var a=1.-smoothstep(0.,1.,float(i)/179)
		h.draw_rect(Rect2(origin.x-482+i*2,0,2,h.size.y),Color(.043,.098,.125,a))
	h=null
