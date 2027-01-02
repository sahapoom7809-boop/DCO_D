extends RefCounted

# A road has a 3.15 m half-width. Reserve an extra margin for corners and walls.
var blocked={}
var pending=[]

func reserve(center,x,z):
	for i in range(-x-4,x+5):
		for j in range(-z-4,z+5):
			if Vector2(maxi(0,absi(i)-x),maxi(0,absi(j)-z)).length_squared()<16:
				blocked[Vector2i(center)+Vector2i(i,j)]=true

func clear_segment(a,b):
	var count=maxi(1,ceili(a.distance_to(b)*3.))
	for j in count+1:
		if Vector2i(a.lerp(b,float(j)/count).round()) in blocked: return false
	return true

func detour(a,b):
	var start=Vector2i(a.round())
	var end=Vector2i(b.round())
	var grid=AStarGrid2D.new()
	grid.region=Rect2i(start,Vector2i.ONE).expand(end).grow(24)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for i in range(grid.region.position.x,grid.region.end.x):
		for j in range(grid.region.position.y,grid.region.end.y):
			var cell=Vector2i(i,j)
			if cell in blocked: grid.set_point_solid(cell)
	var path=grid.get_point_path(start,end)
	if path.is_empty(): return []
	path[0]=a
	path[-1]=b
	var result=[]
	var at=0
	while at<path.size()-1:
		var next=path.size()-1
		while next>at and not clear_segment(path[at],path[next]): next-=1
		if next==at: return []
		var n=ceili(path[at].distance_to(path[next])/1.3)
		for i in n: result.append(path[at].lerp(path[next],float(i+1)/n))
		at=next
	return result

func flush(w):
	for p in w.roofs: reserve(p,4,4)
	for p in w.city.buildings:
		var b=w.city.buildings[p]
		reserve(p,b.x+1,b.z+1)
	for p in w.forts:
		var edge=Vector2.ZERO
		for v in w.forts[p].outline: edge=edge.max(v.abs())
		reserve(p,ceili(edge.x)+1,ceili(edge.y)+1)
	for raw in pending:
		var line=PackedVector2Array()
		for pt in raw:
			if Vector2i(pt.round()) in blocked: continue
			if line.is_empty() or clear_segment(line[-1],pt):
				line.append(pt)
				continue
			var bypass=detour(line[-1],pt)
			if bypass.is_empty():
				if line.size()>1: w.paint_road(line)
				line=PackedVector2Array([pt])
			else: line.append_array(PackedVector2Array(bypass))
		if line.size()>1: w.paint_road(line)
	pending.clear()
	blocked.clear()
