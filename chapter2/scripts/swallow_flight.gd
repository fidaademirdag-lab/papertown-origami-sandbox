extends RefCounted
const C=preload("res://scripts/paper_craft.gd")
const FX=preload("res://scripts/ch2_vfx_and_props.gd")

# One click uses the original full reach. Preview and projectile share this curve.
const REACH:=10.5
const LIFT:=.13
const DROP:=.047
static func solve(plants,from:Vector3,dir:Vector3,arm:Vector3)->Dictionary:
	var world:World3D=plants.get_world_3d()
	var d:=dir.normalized()
	var lift:=Vector3.UP*LIFT
	var drop:=Vector3.DOWN*DROP
	var slope:=d+lift
	var prev:=from
	var target:=""
	var part:=""
	var flown:=0.
	var h:=C.cast(arm,from,world,2)
	if not h.is_empty():return {"from":arm,"control":arm.lerp(h.position,.5),"end":h.position,"target":"","part":str(h.collider.name),"range":0.,"dots":[]}
	var bronze:TriangleMesh=plants.bell_shape
	var bell:MeshInstance3D=plants.town.bell
	var dots:=[]
	for i in range(1,49):
		var r:=REACH*i/48.
		var next:=from+slope*r+drop*r*r
		var frac:=1.
		var cast:=C.cast(prev,next,world,2)
		if not cast.is_empty():
			part=str(cast.collider.name)
			frac=prev.distance_to(cast.position)/maxf(.001,prev.distance_to(next))
		if bronze and prev.distance_squared_to(bell.global_position)<5.:
			var hit:=bronze.intersect_segment(bell.to_local(prev),bell.to_local(next))
			if not hit.is_empty():
				var k:=prev.distance_to(bell.to_global(hit.position))/maxf(.001,prev.distance_to(next))
				if k<frac:
					frac=k
					part="Bell"
		for id in plants.knots:
			var obj=plants.knots[id]
			if obj.is_burned:continue
			var at:Vector3=obj.global_position
			var rad:float=obj.knot_radius+.043
			var a:=prev-at
			var v:=next-prev
			var b:=a.dot(v)
			var delta:=b*b-v.length_squared()*(a.length_squared()-rad*rad)
			if delta<0.:continue
			var t:=0. if a.length_squared()<=rad*rad else (-b-sqrt(delta))/maxf(.00001,v.length_squared())
			if t>=0. and t<=frac:
				# The forgiving sphere overlaps the shell. Only its exposed side takes fire.
				if bronze and id=="BellBack":
					var surface:=prev.lerp(next,t)
					if not bronze.intersect_segment(bell.to_local(surface),bell.to_local(at)).is_empty():
						continue
				frac=t
				target=id
				part="Knot"
		flown=lerpf(flown,r,frac)
		prev=prev.lerp(next,frac)
		if (i%3==0 and r>.28) or part!="":dots.append(prev)
		if not part.is_empty():break
	return {"from":from,"control":from+slope*flown*.5,"end":prev,"target":target,"part":part,"range":flown,"dots":dots}

static func launch(plants,path:Dictionary)->bool:
	if is_instance_valid(plants.lit_shot):return false
	if path.range<.075:return false
	var shot=FX.FireSwallowVFX.new()
	shot.name="FireSwallow"
	plants.add_child(shot)
	plants.lit_shot=shot
	var hit=plants.knots.get(path.target)
	shot.launch(path.from,path.control,path.end,clampf(.25+path.range*.123,.35,1.48),func():
		if is_instance_valid(hit) and not hit.is_burned:hit.ignite())
	return true
