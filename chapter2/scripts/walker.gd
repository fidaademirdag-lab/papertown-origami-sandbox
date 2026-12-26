extends RefCounted
const Actor=preload("res://scripts/chloe.gd")
var points: Array=[]
var active:=false
var trouble:=""
var max_distance:=0.
var remaining:=0.
var speed:=3.25
var start: Vector3
var walked:=0.
var last_reached:=Vector3.ZERO

func plan(destinations: Array, who: Actor, rate: float):
	points=destinations.duplicate()
	active=not points.is_empty()
	speed=rate
	trouble=""
	if active:_next(who)

func _next(who: Actor):
	start=who.global_position
	max_distance=start.distance_to(points[0])
	remaining=2.1+max_distance*2.05/speed

func tick(dt: float, who: Actor):
	if not active:
		who.drive(dt,Vector3.ZERO,0.)
		return
	var goal: Vector3=points[0]
	var flat:=goal-who.global_position
	flat.y=0
	var dist:=flat.length()
	remaining-=dt
	if dist<.083 and absf(goal.y-who.global_position.y)<.37 and who.grounded:
		last_reached=points.pop_front()
		if points.is_empty():
			active=false
			who.drive(dt,Vector3.ZERO,0.)
			return
		_next(who)
		goal=points[0]
		flat=goal-who.global_position
		flat.y=0.
		dist=flat.length()
	var prev:=who.global_position
	who.drive(dt,flat.normalized(),minf(speed,sqrt(36.*dist)))
	walked+=who.global_position.distance_to(prev)
	if remaining<0.0:
		var names: Array=[]
		for i in who.get_slide_collision_count():
			var info:=who.get_slide_collision(i)
			names.append([info.get_collider().name,info.get_normal().snapped(Vector3.ONE*.01)])
		trouble="from %s to %s stuck %s %s" % [start,goal,who.global_position,names]
		active=false
