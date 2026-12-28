extends Node3D

var runs = []
var pylons = []
var height: float

func create(world,row):
	var kit = preload("res://shapes.gd").new()
	var a = Vector2(row[0][0],row[0][1])
	var b = Vector2(row[1][0],row[1][1])
	height = maxf(world.ground(a),world.ground(b))+7.35
	for i in 21:
		height = maxf(height,world.ground(a.lerp(b,i/20.))+7.25)
	runs.append([a,b,height,height])
	for i in 2:
		var foot = Vector2(row[i+2][0],row[i+2][1])
		var landing = [a,b][i]
		runs.append([foot,landing,world.ground(foot),height])
		pylons.append(landing)
		var base = world.point(landing)
		kit.rod(base,Vector3(base.x,height-.35,base.z),.82,"aeaba4")
		kit.box(Vector3(base.x,height-.55,base.z),Vector3(2,.38,2),"777776")
		kit.box(Vector3(base.x,height-.18,base.z),Vector3(2.5,.36,2.5),"c4c3b9")
	for r in runs:
		var d = r[1]-r[0]
		var length = d.length()
		var basis = Basis(Vector3.UP,atan2(d.x,d.y))
		var origin = Vector3(r[0].x,r[2],r[0].y)
		var steps = maxi(1,ceili((r[3]-r[2])/.178))
		for j in steps:
			var mid = origin + basis*Vector3(0,(r[3]-r[2])*(j+1)/steps-.16,length*(j+.5)/steps)
			kit.box(mid,Vector3(2.4,.32,length/steps+.01),"bab8ac" if j%2==0 else "999991",basis)
		for x in [-1.14,1.14]:
			for y in [.44,1.1]:
				var start = origin+basis*Vector3(x,y,0)
				kit.rod(start,start+basis*Vector3(0,r[3]-r[2],length),.088,"215f61")
			var count = ceili(length/1.5)
			for j in count+1:
				var p = origin+basis*Vector3(x,(r[3]-r[2])*j/count,length*j/count)
				kit.rod(p,p+Vector3.UP*1.1,.064,"224848")
	kit.finish(self)


func level(at: Vector2,previous: float):
	for r in runs:
		var nearest = Geometry2D.get_closest_point_to_segment(at,r[0],r[1])
		if at.distance_to(nearest)<1.16:
			var y = lerpf(r[2],r[3],nearest.distance_to(r[0])/r[0].distance_to(r[1]))
			if absf(previous-y)<.65:
				return y
	return INF
