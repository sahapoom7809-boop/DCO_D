extends RefCounted

# The drawn boulders are rotated ellipsoids. Keep the metre grid for
# routing only. At contact use the actual horizontal silhouette.
var cells = {}
var blocked = {}

func register(rock,radius):
	var center = rock[0]
	var a = rock[1]
	var b = a*.8125
	var pose = Basis.from_euler(Vector3(.13,center.x,.1))*Basis.from_scale(Vector3(a,.40625*a,b))
	var m = pose*pose.transposed()
	var angle = .5*atan2(2*m.x.z,m.x.x-m.z.z)
	var d = Vector3(cos(angle),0,sin(angle))
	var major = d.dot(m*d)
	var axes = Vector2(sqrt(major),sqrt(m.x.x+m.z.z-major))
	var shape = [center,angle,axes]
	for x in range(-3,4):
		for z in range(-3,4):
			var key = Vector2i(center)+Vector2i(x,z)
			if not cells.has(key): cells[key] = []
			cells[key].append(shape)
			# Include sideways clearance for paths between grid points.
			if touches(shape,Vector2(key),radius+.13): blocked[key] = true

func touches(shape,p,pad):
	var local = (p-shape[0]).rotated(-shape[1])
	return (local/(shape[2]+Vector2.ONE*pad)).length_squared()<1.

func hits(p,pad):
	var key = Vector2i(p.round())
	if cells.has(key):
		for shape in cells[key]:
			if touches(shape,p,pad): return true
	return false

func truck(p,yaw,half_size):
	var key = Vector2i(p.round())
	if not cells.has(key): return false
	for shape in cells[key]:
		if p.distance_squared_to(shape[0])>10: continue
		if ((shape[0]-p).rotated(yaw).abs()-half_size).max(Vector2.ZERO).length_squared()==0: return true
		# In ellipse space each edge is a segment against a unit circle.
		var previous = Vector2.ZERO
		for i in 5:
			var corner = half_size*Vector2(1 if i%4 in [0,1] else -1,1 if i%4 in [1,2] else -1)
			var q = (p+corner.rotated(-yaw)-shape[0]).rotated(-shape[1])/shape[2]
			if i>0 and Geometry2D.get_closest_point_to_segment(Vector2.ZERO,previous,q).length_squared()<1: return true
			previous = q
	return false
