class_name OrigamiGuides
extends RefCounted
## All instructions are executable gestures, in metres on the current folded
## surface. Kits replay these same gestures before arranging the resulting parts.
const Grip := preload("res://scripts/paper_sheet.gd").Grip


static func catalog() -> Array:
	return [
		{"id": "plane", "name": "简化纸飞机", "steps": [
			_fold("把左上角轻轻带到纸心", -0.39, -0.39, 0.0, 0.0),
			_fold("右角也来相会，合出机鼻", 0.39, -0.39, 0.0, 0.0),
			_fold("沿中线收拢双翼，迎风而起", -0.39, 0.0, 0.0, 0.1615433, true),
		]},
		{"id": "frog", "name": "简化弹跳青蛙", "steps": [
			_fold("两侧向内斜收，露出蛙头", -0.39, -0.39, -0.02559, -0.27612, true),
			_fold("托起下沿，折出后腿", 0.0, 0.39, 0.0, 0.14),
			_fold("再叠一褶，让小蛙蓄起弹力", 0.0, 0.265, 0.0, 0.045),
		]},
		{"id": "boat", "name": "简化纸小船", "steps": [
			_fold("双角靠拢，立一面三角帆", -0.39, -0.39, 0.0, 0.0, true, "water"),
			_fold("捧起下沿，拢一道船舷", 0.0, 0.39, 0.0, -0.02),
			_fold("把船底两角折向浪尖", -0.39, 0.185, -0.25, 0.045, true),
		]},
		{"id": "lantern", "name": "简化纸灯笼", "steps": [
			_fold("合上灯罩的两肩", -0.39, -0.39, -0.14, -0.14, true),
			_fold("对折下角，收住灯底", -0.39, 0.39, -0.14, 0.14, true),
			_fold("压出两条灯骨，把月色留在里面", -0.39, 0.0, -0.17, 0.0, true),
		]},
		{"id": "swallow", "name": "极羽火燕", "steps": [
			_fold("斜收双角，叠好燕喙的衬纸", -0.39, -0.39, -0.16, -0.16, true, "fire"),
			_fold("沿前缘再收一折，让燕喙合尖", -0.39, -0.16, -0.23, 0.0, true),
			_fold("浅折尾角，藏起两枚稳定鳍", -0.39, 0.39, -0.34274745, 0.23434453, true),
			_fold("托起下沿，压好尾褶", 0.0, 0.39, 0.0, 0.18),
			_fold("从翼肩向内折，定下后掠角", -0.39, 0.0, -0.32006897, 0.05917241, true),
			_fold("双翼向后扫，沿燕背压出金线", -0.39, 0.285, -0.2290442, 0.35516022, true),
		]},
		{"id": "spring_frog", "name": "双褶响蛙", "steps": [
			_fold("向内合肩，给后腿留出余量", -0.39, -0.39, -0.02559, -0.27612, true, "water"),
			_fold("翻下额边，藏起一弯月牙", 0.0, -0.39, 0.0, -0.18),
			_fold("从底边叠出第一道弹簧褶", 0.0, 0.39, 0.0, 0.14),
			_fold("再收一道窄褶，给两足蓄力", 0.0, 0.265, 0.0, 0.045),
			_slit("沿腹线剪开后足，停在光点", 0.155, -0.025, true),
			_fold("从剪口左边翻出左脚趾", -0.04, 0.155, -0.125, 0.07),
			_fold("右边再翻一趾，听听纸蛙的回响", 0.04, 0.155, 0.125, 0.07),
		]},
		{"id": "tank", "name": "炽焰纸坦克", "steps": _blueprint(false)},
		{"id": "robot", "name": "工匠纸机器人", "steps": _blueprint(true)},
		{"id": "butterfly", "name": "折剪彩蝶", "shape": "square", "material": "water", "steps": [
			_fold("把左边对齐右边，合起两片蝶翼", -0.39, 0.0, 0.39, 0.0),
			{"action": "cut", "text": "按 2 沿斜线剪到折边，剪出蝶翼的缺口",
				"a": Vector2(0.31, -0.39), "b": Vector2(-0.02, -0.118), "mirror": false, "trim": true},
			_action("unfold_last", "按 U 展开一步，欣赏对称蝶翼"),
			{"action": "sculpt", "text": "按 4 切到立体，轻向上拖展起蝶翼 (55°)",
				"a": Vector2(0.20, 0.10), "angle": 55.0},
		]},
		{"id": "a4_glider", "name": "经典纸飞机 (A4)", "shape": "a4", "material": "fire", "steps": [
			_fold("把右边对齐左边，压出机身中线", 0.278, 0.0, -0.278, 0.0),
			_action("unfold_last", "按 U 展开一步，留下居中折痕"),
			_fold("把左上角折到中线，沿金线压平", -0.278, -0.393, 0.0, -0.115),
			_fold("把右上角也折到中线，合出机鼻", 0.278, -0.393, 0.0, -0.115),
			_fold("捏住整叠，把左半边折到右边", -0.278, 0.10, 0.278, 0.10, false, "", Grip.STACK),
			# Each 45° turn pivots around the current silhouette's bounds. After
			# the second turn the outer edge and spine sit at the two Z values below.
			{"action": "rotate", "text": "按两次 E 横放机身，再折上层机翼", "turns": 2,
				"next_fold": _fold("捏起上层长边，折到机身中线", -0.092788, 0.2085, -0.092788, -0.0695)},
			{"action": "sculpt", "text": "按 4 切到立体，向上拖开机翼至 90°",
				"a": Vector2(-0.09, 0.0), "angle": 90.0},
		]},
	]


static func _fold(hint: String, ax: float, az: float, bx: float, bz: float,
		paired: bool = false, stock: String = "", grip := Grip.SURFACE) -> Dictionary:
	var step := {"action": "fold", "text": hint, "a": Vector2(ax, az),
		"b": Vector2(bx, bz), "mirror": paired, "grip": grip}
	if not stock.is_empty():
		step.material = stock
	return step


static func _slit(hint: String, start: float, finish: float, interlude: bool = false) -> Dictionary:
	return {"action": "cut", "text": hint, "a": Vector2(0.0, start),
		"b": Vector2(0.0, finish), "mirror": false, "interlude": interlude}


static func _action(command: String, hint: String, part: int = 0, tilt: int = 0) -> Dictionary:
	return {"action": command, "text": hint, "a": Vector2.ZERO, "b": Vector2.ZERO,
		"mirror": false, "part": part, "tilt": tilt}


static func _blueprint(robot: bool) -> Array:
	var steps := _torso() if robot else _hull()
	steps.append(_action("store", "按 P 把躯干放进木托盘" if robot else "按 P 收好重卡车身"))
	steps.append_array(_head() if robot else _barrel())
	steps.append(_action("store", "按 P 把头部放进托盘" if robot else "按 P 收好火纸炮管", 1))
	steps.append(_action("assemble", "按 3，把两个部件带上工作垫"))
	if robot:
		steps.append(_action("tilt", "按 T 将躯干立到 90°", 0, 90))
		steps.append(_action("tilt", "按 T 将头部也立到 90°", 1, 90))
		steps.append(_action("snap", "用 W 升起头部，拖到颈边扣合", 1))
	else:
		steps.append(_action("tilt", "按 T 将炮管抬到 28°", 1, 28))
		steps.append(_action("snap", "把炮管后端拖到车身中线扣合", 1))
	return steps


static func _hull() -> Array:
	return [
		_fold("重卡纸两侧合向中缝", -0.39, 0.0, 0.0, 0.0, true, "cardstock"),
		_fold("折出车头的前装甲", 0.0, -0.39, 0.0, -0.15, false, "", Grip.STACK),
		_fold("沿下沿封好车尾", 0.0, 0.39, 0.0, 0.15, false, "", Grip.STACK),
		_fold("斜收前角，留出履带的位置", -0.195, -0.27, -0.125, -0.2, true),
		_fold("把后角压成一对护板", -0.195, 0.27, -0.145, 0.22, true),
	]


static func _barrel() -> Array:
	return [
		_fold("换火纸，把两侧折向中线", -0.39, 0.0, 0.0, 0.0, true, "fire"),
		_fold("再收一半，卷出炮管", -0.195, 0.0, 0.0, 0.0, true),
		_fold("折一道窄长的加强筋", -0.0975, 0.0, -0.0225, 0.0, true),
		_fold("两边相接，压紧炮管接缝", -0.06, 0.0, 0.0, 0.0, true),
		_fold("将下端回折，叠出安装座", 0.0, 0.39, 0.0, -0.21),
	]


static func _torso() -> Array:
	return [
		_fold("用重卡纸拢出宽肩", -0.39, 0.0, 0.0, 0.0, true, "cardstock"),
		_fold("上沿翻下，叠起领口", 0.0, -0.39, 0.0, -0.16, false, "", Grip.STACK),
		_fold("下沿向上折出鞋底", 0.0, 0.39, 0.0, 0.17, false, "", Grip.STACK),
		_fold("斜折双肩，露出颈座", -0.195, -0.275, -0.135, -0.215, true),
		_slit("从鞋底正中剪出两条腿", 0.28, 0.04),
		_fold("沿剪口分开外层，翻出左脚", -0.04, 0.28, -0.15, 0.17, false, "", Grip.SEPARATED),
		_fold("分开右侧外层，翻出右脚", 0.04, 0.28, 0.15, 0.17, false, "", Grip.SEPARATED),
	]


static func _head() -> Array:
	return [
		_fold("水纸向中间合起，做一顶头盔", -0.39, 0.0, 0.0, 0.0, true, "water"),
		_fold("再折两边，留一圈窄边", -0.195, 0.0, -0.10, 0.0, true),
		_fold("把盔顶翻到下沿", 0.0, -0.39, 0.0, 0.39, false, "", Grip.STACK),
		_fold("捏住整叠下沿，折出面窗", 0.0, 0.39, 0.0, 0.04, false, "", Grip.STACK),
		_fold("收起上角，给头盔倒角", -0.1475, 0.0, -0.1125, 0.035, true),
	]


## Position is the XZ centre and the height of the lowest point. A kit has no
## baked mesh or special collision path: every item can still be picked up.
static func kit_steps(id: String) -> Array:
	if id == "tank":
		var tracks := [
			_fold("收拢履带", -0.39, 0.0, 0.0, 0.0, true),
			_fold("卷边", -0.195, 0.0, 0.0, 0.0, true),
			_fold("压边", -0.0975, 0.0, -0.015, 0.0, true),
			_fold("折出前挡板", 0.0, -0.39, 0.0, -0.21),
			_fold("折出后挡板", 0.0, 0.39, 0.0, 0.21),
		]
		var turret := [
			_fold("折座", -0.39, 0.0, 0.0, 0.0, true),
			_fold("收边", -0.195, 0.0, -0.055, 0.0, true),
			_fold("收起前缘", 0.0, -0.39, 0.0, 0.39, false, "", Grip.STACK),
			_fold("捏住整叠后缘", 0.0, 0.39, 0.0, 0.09, false, "", Grip.STACK),
			_fold("前角", -0.125, 0.0, -0.075, 0.05, true),
			_fold("后角", -0.125, 0.24, -0.075, 0.19, true),
		]
		return [
			_tank_part("cardstock", _hull(), 0.0, 0.014, 0.0),
			_tank_part("cardstock", tracks, -0.219, 0.0, 0.0),
			_tank_part("cardstock", tracks.duplicate(true), 0.219, 0.0, 0.0),
			_tank_part("fire", turret, 0.0, 0.045, 0.005),
			_tank_part("fire", _barrel(), 0.0, 0.081, -0.226, 28, 0.90),
		]
	if id == "robot":
		var arms := [
			_fold("合肩", -0.39, 0.0, 0.0, 0.0, true),
			_fold("收袖", -0.195, 0.0, 0.0, 0.0, true),
			_fold("压袖", -0.0975, 0.0, -0.02, 0.0, true),
			_fold("叠肩", 0.0, -0.39, 0.0, 0.06),
			_fold("叠手", 0.0, 0.39, 0.0, -0.06),
		]
		return [
			_part("cardstock", _torso(), Vector3(0.0, 0.0, 0.15), 0.0, 90, 0.76),
			_part("water", _head(), Vector3(0.0, 0.418, 0.15), 0.0, 90, 0.82),
			_part("fire", arms, Vector3(-0.184, 0.112, 0.15), 0.0, 90, 0.8),
			_part("fire", arms.duplicate(true), Vector3(0.184, 0.112, 0.15), 0.0, 90, 0.8),
		]
	if id == "dragon":
		var spine := [
			_fold("折出龙脊", -0.39, 0.0, 0.0, 0.0, true),
			_fold("收腰", -0.195, 0.0, 0.0, 0.0, true),
			_fold("尖吻", -0.0975, -0.39, 0.0, -0.2925, true),
			_fold("长尾", -0.0975, 0.39, 0.066, 0.325, true),
		]
		var wings := [
			_fold("对折翼背", 0.0, -0.39, 0.0, 0.39),
			_fold("后掠双翼", -0.39, 0.0, -0.2016, 0.3338, true),
			_slit("剪开翼膜", 0.39, 0.18),
			_fold("左翼叉", -0.012, 0.39, -0.194, 0.13, false, "", Grip.SEPARATED),
			_fold("右翼叉", 0.012, 0.39, 0.194, 0.13, false, "", Grip.SEPARATED),
			_fold("左翼衬", -0.012, 0.39, -0.194, 0.13, false, "", Grip.SEPARATED),
			_fold("右翼衬", 0.012, 0.39, 0.194, 0.13, false, "", Grip.SEPARATED),
		]
		return [
			_part("cardstock", spine, Vector3.ZERO, 0.0, 10, 0.84),
			_part("fire", wings, Vector3(0.0, 0.0, 0.006), 0.0, 12, 1.0),
		]
	return []


static func _tank_part(stock: String, steps: Array, x: float, y: float, z: float,
		tilt: int = 0, size: float = 1.0) -> Dictionary:
	const YAW := -29.0
	var offset := Vector3(x, y, z).rotated(Vector3.UP, deg_to_rad(YAW))
	return _part(stock, steps, Vector3(-0.036, 0.0, 0.07) + offset, YAW, tilt, size)


static func _part(stock: String, steps: Array, at: Vector3, yaw: float, tilt: int,
		size: float) -> Dictionary:
	return {"paper_type": stock, "steps": steps, "position": at, "yaw": yaw,
		"tilt": tilt, "scale": size}
