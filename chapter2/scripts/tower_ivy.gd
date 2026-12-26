extends Node3D
## Traces are baked from the measured V4C wall planes. Each branch has one independent
## meristem. The host only supplies attachment and schedules the original vine simulation.
const V=preload("res://scripts/origami_vine.gd")
const LIGHT=preload("res://scripts/strong_light_source.gd")
var runners:Array[V]=[]
var anchors:Array[float]=[]
var parents:Array[int]=[]
var wake:Array[float]=[]
var wait:Array[float]=[]
var buds:Array[float]=[]
var growing:bool=false
var tick:=0
var clear:=false
var warm:=false
var was_day:=false
var initial_tick:=true
var response_count:=0
var primary:=0

func build():
	name="TowerIvy"
	var rows:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/tower_ivy.json"))
	for row in rows:
		var v:=V.new()
		var parent:=int(row[3])
		var r:=float(row[2])
		var seed_value:=float(row[5])
		var twig:=parent>=0
		v.name="Ink_"+str(row[0])
		v.vine_id=String(v.name)
		v.stable_tip=true
		v.surface_out={"S":Vector3.BACK,"s":Vector3.FORWARD,"N":Vector3.FORWARD,"n":Vector3.BACK,"E":Vector3.RIGHT,"e":Vector3.LEFT,"W":Vector3.LEFT,"w":Vector3.RIGHT,"B":Vector3.RIGHT,"P":Vector3.BACK}.get(row[1],Vector3.ZERO)
		v.stem_radius=r
		v.segment_length=.173 if twig else .20
		v.grow_speed=.74+seed_value*.66
		v.retract_speed=1.44+seed_value*1.17
		v.creep_seed=seed_value*34.23
		v.curl_zone_min=.13
		v.curl_zone_max=.47 if twig else .71
		v.curl_tightness=7.8+seed_value*2.
		v.rest_tip_curl=.15+seed_value*.28
		v.stem_twist_rate=1.1+seed_value*2.
		v.leaf_spacing=(.24+seed_value*.19) if twig else (.28+seed_value*.23)
		v.leaf_scale=clampf(.25+7.25*r+seed_value*.23,.39,1.19)
		v.enable_tendrils=r>.036 and seed_value>.22
		v.min_length=.085
		v.light_lookahead=.046
		var path:=Path3D.new()
		path.name="Spine"
		path.curve=Curve3D.new()
		path.curve.bake_interval=.07
		for point in row[6]:
			var a:=Vector3(point[0],point[1],point[2])
			if path.curve.point_count==0:
				# Sink the butt into the masonry. Daughter tips start on their host instead.
				if not twig:a-=v.surface_out*(r+.063)
				v.position=a
			path.curve.add_point(a-v.position)
		v.max_length=path.curve.get_baked_length()
		var bud:=twig and seed_value<.31 and v.max_length>.68
		buds.append((.3+seed_value*14.0) if bud else -1.)
		v.initial_length=v.max_length-minf(.61,v.max_length*.42) if bud else v.max_length
		if bud:v.grow_speed=.11+.52*seed_value
		v.add_child(path)
		add_child(v)
		v.set_physics_process(false)
		v.dark_time=1.
		v._tip_spark.scale=Vector3.ONE*.42
		v._tip_spark.mesh.radius=.025
		v._tip_spark.mesh.height=.05
		var color_choices:=[Color("#241b34"),Color("#2a2347"),Color("#201e36"),Color("#312240"),Color("#1b1c39")]
		var hue:Color=color_choices[mini(4,int(seed_value*5.))]
		v._shader_mat.set_shader_parameter("paper_color",hue)
		v._shader_mat.set_shader_parameter("back_paper_color",hue.lightened(.105))
		v._shader_mat.set_shader_parameter("breeze_strength",.009+.019*seed_value)
		# The four high pillar spurs are free-form, with a junction on the preceding path.
		if String(row[0]).begins_with("PillarBud"):
			parent=runners.size()-1
			row[4]=12
		parents.append(parent)
		if not twig:primary+=1
		if parent>=0:
			var host:=runners[parent]
			var rail:=host._path_3d.curve
			var attachment:=0.
			for i in int(row[4]):
				attachment+=rail.get_point_position(i).distance_to(rail.get_point_position(i+1))
			anchors.append(attachment)
		else:
			anchors.append(0.)
		runners.append(v)
		wake.append(0.)
		wait.append(0.)
		v.tip_world_position=v.to_global(path.curve.sample_baked(v.current_length))
	print("TOWER_IVY trunks=",primary," forks=",runners.size()-primary," buds=",buds.size()-buds.count(-1.))

func remember() -> Dictionary:
	var d:={}
	d["_growing"]=growing
	for v in runners:
		if v.current_length<v.max_length-.002:
			d[v.vine_id]=[v.current_length,v.curl_amount]
	return d

func reload(lengths:Dictionary={}):
	tick=0
	response_count=0
	warm=false
	was_day=false
	initial_tick=true
	growing=lengths.get("_growing",false)
	for i in runners.size():
		var v:=runners[i]
		var data:Array=lengths.get(v.vine_id,[v.initial_length if lengths.is_empty() else v.max_length,0.])
		if buds[i]>=0.:buds[i]=0. if growing else .30+14.*v.creep_seed/34.23
		v.visible=true
		if absf(v.current_length-float(data[0]))>.0001 or v.curl_amount>.002:
			v.reset_vine(float(data[0]))
			v.curl_amount=float(data[1])
		v.tip_world_position=v.to_global(v._path_3d.curve.sample_baked(v.current_length))
		v.dark_time=1.
		wake[i]=0.
		wait[i]=0.

func update(dt:float,protected:bool,day:bool):
	tick+=1
	var lamps:Array[LIGHT]=[]
	for light:LIGHT in get_tree().get_nodes_in_group("strong_lights"):
		if light.light_kind==LIGHT.LightKind.DIRECTIONAL or not light.is_active or not light.is_visible_in_tree():continue
		if light.global_position.distance_squared_to(Vector3(1.15,15.5,-38.5))<289.:lamps.append(light)
	if not initial_tick and not warm and not day and lamps.is_empty() and protected!=clear:return
	if not protected or not lamps.is_empty():growing=true
	if day!=was_day or protected==clear:initial_tick=true
	clear=not protected
	was_day=day
	warm=false
	# Sleep out-of-range growth. At most one rebuild per moving stem per sampling interval.
	for i in runners.size():
		var v:=runners[i]
		var host:=parents[i]
		if host>=0:
			var stem:=runners[host]
			# The outer turns of a rolled-up stem no longer lie on the stone.
			var roll:=lerpf(stem.curl_zone_min,stem.curl_zone_max,stem.curl_amount)*stem.curl_amount
			var connected:=stem.current_length-roll>=anchors[i]
			if not connected:
				if v.visible:
					v.visible=false
					v.reset_vine(v.min_length)
				continue
			elif not v.visible:
				v.visible=true
				wake[i]=.95
		v.mist_protected=protected
		if buds[i]>0.:
			if growing:
				buds[i]=maxf(0.,buds[i]-dt)
				warm=true
			v.growth_unlocked=buds[i]<=0.
		else:
			v.growth_unlocked=true
		wait[i]=minf(.10,wait[i]+dt)
		if initial_tick:wake[i]=.72
		var near:=false
		for light in lamps:
			if light.global_position.distance_squared_to(v.tip_world_position)<pow(light.effective_range+.22,2):
				near=true
				break
		if near:wake[i]=.78
		var restoring:=v.growth_unlocked and v.current_length<v.max_length-.0005 and not v.is_lit and not v.lookahead_lit
		if wake[i]<=0. and not restoring and not (day and (tick+i*3)%49==0):continue
		warm=true
		if (tick+i)%3!=0:continue
		var before:=v.current_length
		var curl:=v.curl_amount
		var delta:=minf(.052,wait[i])
		wait[i]=0.
		v._physics_process(delta)
		if v.is_lit:
			response_count+=1
		if absf(v.current_length-before)>.0001 or absf(v.curl_amount-curl)>.0004:
			wake[i]=.72
		else:
			wake[i]=maxf(0.,wake[i]-delta)
	initial_tick=false
