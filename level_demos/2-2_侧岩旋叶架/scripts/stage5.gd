extends "res://scripts/cavern.gd"

# Picking refills the same stock once the previous raw sheet is folded.
var harvested=false
var shoot
var young_leaf
var leaf_point
var leaf_glint
var saw_shoot=false

func set_up():
	variant=2
	build_cave()
	grow_shoot()

func grow_shoot():
	var branch=Vector3(7.94,1.58,1.18)
	var elbow=Vector3(7.66,1.13,.98)
	var leaf_base=Vector3(7.32,.79,.89)
	rod(branch,elbow,.053,"#588747")
	rod(elbow,leaf_base,.046,"#6e9943")
	twig(elbow,.45,1.08,self,"#65964c")
	leaf_point=Vector3(7.04,0.,.92)
	shoot=group(leaf_base)
	young_leaf=group(Vector3.ZERO,shoot)
	var tip=Vector3(-.14,.95,-.09)
	var ridge=Vector3(.01,.46,.16)
	var left=Vector3(-.36,.48,.01)
	var right=Vector3(.29,.56,-.05)
	poly([Vector3.ZERO,ridge,left],ink("#a9d63e",.18),young_leaf)
	poly([ridge,tip,left],ink("#c9e657",.2),young_leaf)
	poly([Vector3.ZERO,right,ridge],ink("#83b835",.13),young_leaf)
	poly([ridge,right,tip],ink("#a1d045",.18),young_leaf)
	rod(Vector3.ZERO,ridge,.014,ink("#ffe694",.38),young_leaf)
	rod(ridge,tip,.01,ink("#f6eb86",.3),young_leaf)
	leaf_glint=C.lamp(shoot,"FreshTip",Vector3(-.24,.48,.43),Color("#e7fc82"),.42,1.41)

func focus():
	var center=super.focus()
	# Keep the shoot and hands clear of the interaction prompts even when zoomed in.
	var near_vine=smoothstep(2.1,6.1,hero.position.x)*(1.-smoothstep(.25,2.34,hero.position.y))
	center.y-=1.67*near_vine
	return center

func at_shoot():
	return hero.grounded and hero.action.is_empty() and near(leaf_point,1.5,.54)
func stage_action():
	var main=super.stage_action()
	if not main.is_empty():return main
	if at_shoot():return ["pluck","摘嫩叶"]
	return []
func harvest_point(action):
	if action=="pluck" and not green:return young_leaf.to_global(Vector3(-.035,.54,.08))
	return null
func stage_take():
	if not at_shoot():return super.stage_take()
	if stash_raw(7):
		harvested=true
		contact_time=.42
		fingers=shoot.global_position+Vector3(-.16,.24,0)
		shoot.scale=Vector3.ONE*.18
	return true
func stage_step(dt):
	super.stage_step(dt)
	# Keep both the poised frog and the top of the rock above the controls.
	var low=1.-smoothstep(.05,2.7,hero.position.y)
	detail_at=Vector3(.71,3.61-low*1.18,-.53+low*.98)
	if not saw_shoot and hero.position.x>1.8 and hero.position.y<1. and hero.grounded and time_note<=0.:
		saw_shoot=true
		feedback("前面的绿藤垂到石路旁，藤梢上长着一片嫩叶。",2.65)
	young_leaf.rotation.z=.61+sin(elapsed*1.83)*.065
	shoot.scale=shoot.scale.lerp(Vector3.ONE,minf(1.,dt*2.1))
	leaf_glint.light_energy=.42+.11*cos(elapsed*2.41)
func hint():
	if mounted or hero.position.y>9.1:return super.hint()
	if carried==3:return "站在矮岩朝溪的一侧，按 G 放下绿蛙。它可以把拿着荷叶的你弹上去。"
	if not harvested and not green:return "沿溪往右走，按 E 摘下绿藤上的嫩叶，带回石台。"
	if floating_form(4):return "先把绿蛙放在矮岩前。空手去捞荷叶，再回到绿蛙身旁。"
	if carried==4:
		if not wet:return "到溪边按 E 放荷叶，叶面展开后再捞。"
		if can_touch():return "按 E 把荷叶扣在岩架上。"
		if floor_item(3,80.):return "站到绿蛙旁，拿着荷叶朝矮岩按方向和空格。"
		return "把荷叶留在水面上，再折一只绿蛙放到矮岩前。"
	if floor_item(3,80.):return "在石台折荷叶，放进溪水里展开。"
	return "把一张木纸折成绿蛙，另一张折成荷叶。绿藤下可以补木纸。"
