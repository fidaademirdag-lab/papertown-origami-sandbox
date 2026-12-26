extends RefCounted
const L=preload("res://scripts/landmarks.gd")
const R=preload("res://scripts/itinerary.gd")
const Ch=preload("res://scripts/chapter.gd")

static func _flat_dist(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

static func next(g: Ch) -> Vector3:
	var t:=g.goal_pos
	var p:=g.player.global_position
	var route: Array=[]
	match g.goal_key:
		"gate","steps","plaza":route=[L.GATE]+R.TOWN
		"mid":
			if p.x>1.8:
				route=[Vector3(4.48,5.1,-6.36),Vector3(6.15,5.1,-12.16),Vector3(10.34,5.1,-15.42),Vector3(12.55,5.1,-16.67),Vector3(12.55,7.6,-26.4),Vector3(7.57,7.60,-29.3)]
			else:route=[R.TOWN[-1]]+R.PLAZA
		"launch":route=[R.PLAZA[-1]]+R.TO_HALL
		"home":route=[L.HALL]+R.TO_HOME
		"frog":route=[R.HOME]+R.COTTAGE.slice(0,3)+[R.BY_BOOK]
		"green":route=[R.BY_BOOK,R.BY_POT]
		"hearth":
			if p.x<8. and p.y>9.7:route=[R.ART,R.ARCH,L.FORK,R.WINDOW,L.LOFT,R.BY_FIRE]
			else:route=[R.BY_BOOK,R.BY_FIRE]
		"sill":route=[L.LOFT]+R.WEST+[L.FORK,L.EAST]
		"blueprint":route=[R.ARCH,Vector3(3.14,10.8,-39.29),R.ART]
		"branch":route=[R.ART,Vector3(3.14,10.8,-39.29),R.ARCH,L.FORK]
		"knot2":route=[R.ARCH]+R.AROUND
		"lamp":route=[R.AROUND[-1],R.LAMP]
		"knot3":route=[R.LAMP]+R.STAIR_ROUTE
		"north","outdoor":route=[R.STAIR_ROUTE[-1]]+R.ASCENT.slice(0,7)
		"round","pull":route=[R.THRESHOLD,R.PORCH,R.WELL,R.TOP,R.NE,R.PULL]
		"back_knot","descend":route=[R.PULL,R.NE,R.TOP]
		"west":route=R.DESCENT.slice(1,8)
		"east":route=R.DESCENT.slice(6,12)
		"south":route=R.DESCENT.slice(10)
		"yard":route=[R.DESCENT[-1]]+R.TO_YARD
		"villager":route=R.TO_YARD
		"mark":route=[R.TO_YARD[-1]]+R.TO_MARK
		"front":route=[R.TO_MARK[-1]]+R.SCHOOL
		"dog":route=[R.SCHOOL[-1]]+R.CLASSROOM
		"rear":route=[R.CLASSROOM[-1]]+R.CORRIDOR
		"prints":route=[R.CORRIDOR[-1]]+R.EAST_DOOR
		"path":route=[R.EAST_DOOR[-1]]+R.BACK
		"harvest":route=[L.NEAR]+R.HARVEST
		"high":route=[R.LOW,R.LOW_STEP,R.HIGH]
		"bridge":route=[R.HIGH,R.LOW_STEP,L.NEAR]+R.CROSS
	if route.is_empty():return t
	var best:=INF
	var closest:=0
	for i in range(1,route.size()):
		var foot:=Geometry3D.get_closest_point_to_segment(p,route[i-1],route[i])
		var d:=p.distance_squared_to(foot)+pow(p.y-foot.y,2.)*1.75
		if d<best:
			best=d
			closest=i
	if _flat_dist(p,route[closest])<.62:
		closest+=1
	if closest>=route.size():
		return route[-1] if p.distance_to(route[-1])<1.3 else t
	return route[closest]
