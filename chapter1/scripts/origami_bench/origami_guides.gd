class_name OrigamiGuides
extends RefCounted
## Pure 3-Property Guides & Assemblies (Fire / Wood / Sound) for Paper Moon Pastoral.
## All instructions are executable gestures in metres on the folded surface.
const Grip := preload("res://scripts/origami_bench/paper_sheet.gd").Grip


static func catalog() -> Array:
	return [
		{"id": "handlamp", "name": "手提六角纸灯笼", "property": "fire", "archetype": "fire_handlamp", "ch1_slot": 1, "ch1_item": 1, "role": "提灯照明", "steps": [
			_fold("用火纸左右对折，叠出六角灯壁", -0.39, 0.0, -0.14, 0.0, true, "fire"),
			_fold("折出上檐灯肩，收拢提灯口", -0.265, -0.39, -0.14, -0.24, true),
			_fold("折起底沿灯座，吹气鼓成手提六角纸灯笼", 0.0, 0.39, 0.0, 0.21),
		]},
		{"id": "moth", "name": "暖光折纸灯蛾", "property": "fire", "archetype": "fire_moth", "ch1_slot": 1, "ch1_item": 2, "role": "暖光引路", "steps": [
			_fold("用火纸轻折上角，展平宽阔蛾翼", -0.39, -0.39, -0.06, -0.14, true, "fire"),
			_fold("斜折下翼缘，拢出柔和微光翼尖", -0.39, 0.39, -0.16, 0.14, true),
			_fold("向内轻折翼背，吹气唤醒引路灯蛾", -0.39, 0.0, -0.14, 0.08, true),
		]},
		{"id": "lantern", "name": "暖月孔明灯", "property": "fire", "archetype": "fire_lantern", "ch1_slot": 1, "ch1_item": 3, "role": "升空唤月", "steps": [
			_fold("用火纸合上灯罩两肩", -0.39, -0.39, -0.14, -0.14, true, "fire"),
			_fold("对折下角，收住灯底", -0.39, 0.39, -0.14, 0.14, true),
			_fold("压出两条灯骨，吹气鼓成八面孔明灯", -0.39, 0.0, -0.17, 0.0, true),
		]},
		{"id": "plane", "name": "破藤火燕", "property": "fire", "archetype": "fire_swallow", "ch1_slot": 1, "ch1_item": 2, "role": "飞行点火", "steps": [
			_fold("把左上角轻轻带到纸心", -0.39, -0.39, 0.0, 0.0, false, "fire"),
			_fold("右角相会，合出火燕尖喙", 0.39, -0.39, 0.0, 0.0),
			_fold("沿中线收拢双翼，迎风点亮灯塔", -0.39, 0.0, 0.0, 0.1615433, true),
		]},
		{"id": "boat", "name": "折纸乌篷小船", "property": "wood", "archetype": "wood_boat", "ch1_slot": 2, "ch1_item": 1, "role": "吸水渡溪", "steps": [
			_fold("铺平青溪阔叶纸，双角靠拢折出船首", -0.39, -0.39, 0.0, 0.0, true, "wood"),
			_fold("捧起下沿，拢起稳固竹青船舷", 0.0, 0.39, 0.0, -0.02),
			_fold("把船底两角折向浪尖，吹气鼓起小船", -0.39, 0.185, -0.25, 0.045, true),
		]},
		{"id": "lotus_pad", "name": "瓦楞荷叶浮垫", "property": "wood", "archetype": "wood_pad", "ch1_slot": 2, "ch1_item": 2, "role": "浮叶铺桥", "steps": [
			_fold("收折上端两角，定出八角青叶轮廓", -0.39, -0.39, -0.22, -0.22, true, "wood"),
			_fold("对称收折下端两角，让浮叶圆润稳水", -0.39, 0.39, -0.22, 0.22, true),
			_fold("沿上沿压出瓦楞浮水肋，吹气舒展浮垫", 0.0, -0.39, 0.0, -0.25),
		]},
		{"id": "scissors", "name": "锋利叶脉剪刀", "property": "wood", "archetype": "wood_scissors", "ch1_slot": 2, "ch1_item": 3, "role": "剪枝解锁", "steps": [
			_fold("青溪阔叶纸向中线对收两侧，叠出叶脉刃坯", -0.39, 0.0, 0.0, 0.0, true, "wood"),
			_fold("两侧再向内窄折一折，收紧双刃", -0.195, 0.0, -0.04, 0.0, true),
			_fold("斜折前端两角，唤醒后解锁纸剪与剪枝", -0.1175, -0.39, 0.0, -0.22, true),
		]},
		{"id": "sound_chime", "name": "共鸣纸风铃", "property": "sound", "archetype": "sound_chime", "role": "隔空共鸣", "steps": [
			_fold("铺开声纸，左右对折拢出风铃音筒", -0.39, 0.0, -0.14, 0.0, true, "sound"),
			_fold("轻折上肩，收拢风铃悬挂顶冠", -0.265, -0.39, -0.14, -0.24, true),
			_fold("折起下沿铃舌，吹气唤醒共鸣纸风铃", 0.0, 0.39, 0.0, 0.21),
		]},
		{"id": "sound_bird", "name": "传声纸雀", "property": "sound", "archetype": "sound_bird", "role": "远距传音", "steps": [
			_fold("声纸双角折向纸心，合出传声雀喙", -0.39, -0.39, 0.0, 0.0, true, "sound"),
			_fold("斜收两侧音翼，聚拢清脆回响", -0.39, 0.0, -0.15, 0.14, true),
			_fold("轻折雀尾定音，吹气唤醒传声纸雀", 0.0, 0.39, 0.0, 0.19),
		]},
		{"id": "frog", "name": "鸣铃声蛙", "property": "sound", "archetype": "sound_frog", "role": "跃起鸣钟", "steps": [
			_fold("换声纸，两侧向内斜收出蛙头", -0.39, -0.39, -0.02559, -0.27612, true, "sound"),
			_fold("托起下沿，折出共鸣后腿", 0.0, 0.39, 0.0, 0.14),
			_fold("再叠一褶，吹气唤醒鸣铃声蛙", 0.0, 0.265, 0.0, 0.045),
		]},
		{"id": "swallow", "name": "极羽火燕", "property": "fire", "archetype": "fire_swallow", "ch1_slot": 1, "ch1_item": 2, "role": "金线精折", "steps": [
			_fold("火纸斜收双角，叠好燕喙衬纸", -0.39, -0.39, -0.16, -0.16, true, "fire"),
			_fold("沿前缘再收一折，让燕喙合尖", -0.39, -0.16, -0.23, 0.0, true),
			_fold("浅折尾角，藏起两枚稳定尾羽", -0.39, 0.39, -0.34274745, 0.23434453, true),
			_fold("托起下沿，压好尾褶", 0.0, 0.39, 0.0, 0.18),
			_fold("从翼肩向内折，定下后掠翼角", -0.39, 0.0, -0.32006897, 0.05917241, true),
			_fold("双翼向后扫，沿燕背压出金线", -0.39, 0.285, -0.2290442, 0.35516022, true),
		]},
		{"id": "spring_frog", "name": "双褶声蛙", "property": "sound", "archetype": "sound_frog", "role": "高跃敲钟", "requires_scissors": true, "steps": [
			_fold("用声纸向内合肩，留出后腿余量", -0.39, -0.39, -0.02559, -0.27612, true, "sound"),
			_fold("翻下额边，藏起一弯月牙", 0.0, -0.39, 0.0, -0.18),
			_fold("从底边叠出第一道弹力褶", 0.0, 0.39, 0.0, 0.14),
			_fold("再收一道窄褶，给双足蓄力", 0.0, 0.265, 0.0, 0.045),
			_slit("沿腹线剪开后足，停在光点", 0.155, -0.025, true),
			_fold("从剪口左边翻出左足", -0.04, 0.155, -0.125, 0.07),
			_fold("右边再翻一足，跃起激出纸铃回响", 0.04, 0.155, 0.125, 0.07),
		]},
		{"id": "fire_lance", "name": "炽焰破藤矢", "property": "fire", "archetype": "fire_lance", "ch1_slot": 1, "ch1_item": 1, "role": "破障攻击", "steps": _blueprint(false)},
		{"id": "wood_walker", "name": "轻木行偶", "property": "wood", "archetype": "wood_walker", "ch1_slot": 2, "ch1_item": 2, "role": "承托推箱", "steps": _blueprint(true)},
		{"id": "butterfly", "name": "折剪声蝶", "property": "sound", "archetype": "sound_moth", "role": "立体传声", "requires_scissors": true, "shape": "square", "material": "sound", "steps": [
			_fold("用声纸将左边对齐右边，合起双翼", -0.39, 0.0, 0.39, 0.0),
			{"action": "cut", "text": "按 2 沿斜线剪到折边，剪出蝶翼缺口",
				"a": Vector2(0.31, -0.39), "b": Vector2(-0.02, -0.118), "mirror": false, "trim": true},
			_action("unfold_last", "按 U 展开一步，看对称声蝶轮廓"),
			{"action": "sculpt", "text": "按 4 切到立体，轻向上拖展起蝶翼 (55°)",
				"a": Vector2(0.20, 0.10), "angle": 55.0},
		]},
		{"id": "a4_glider", "name": "乘风木鸢 (A4)", "property": "wood", "archetype": "wood_glider", "ch1_slot": 2, "ch1_item": 1, "role": "高台滑翔", "shape": "a4", "material": "wood", "steps": [
			_fold("用木纸把右边对齐左边，压出中脊", 0.278, 0.0, -0.278, 0.0),
			_action("unfold_last", "按 U 展开一步，留下居中折痕"),
			_fold("把左上角折到中线，沿金线压平", -0.278, -0.393, 0.0, -0.115),
			_fold("把右上角也折到中线，合出鸢首", 0.278, -0.393, 0.0, -0.115),
			_fold("捏住整叠，把左半边折到右边", -0.278, 0.10, 0.278, 0.10, false, "", Grip.STACK),
			{"action": "rotate", "text": "按两次 E 横放鸢身，再折上层长翼", "turns": 2,
				"next_fold": _fold("捏起上层长边，折到中脊折边", -0.092788, 0.2085, -0.092788, -0.0695)},
			{"action": "sculpt", "text": "按 4 切到立体，向上拖开木鸢双翼至 90°",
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


static func _blueprint(walker: bool) -> Array:
	var steps := _wood_body() if walker else _fire_base()
	steps.append(_action("store", "按 P 把轻木折身存入托盘" if walker else "按 P 收好火纸稳座"))
	steps.append_array(_wood_crown() if walker else _fire_dart())
	steps.append(_action("store", "按 P 把木纸帽檐存入托盘" if walker else "按 P 收好火纸矢芯", 1))
	steps.append(_action("assemble", "按 3，把两个部件带上工作垫"))
	if walker:
		steps.append(_action("tilt", "按 T 将轻木折身立到 90°", 0, 90))
		steps.append(_action("tilt", "按 T 将上端帽檐也立到 90°", 1, 90))
		steps.append(_action("snap", "用 W 升起上件，拖到折肩扣合", 1))
	else:
		steps.append(_action("tilt", "按 T 将火纸矢芯抬到 28°", 1, 28))
		steps.append(_action("snap", "把矢芯后端拖到火座中线扣合", 1))
	return steps


static func _fire_base() -> Array:
	return [
		_fold("用火纸将两侧合向中缝", -0.39, 0.0, 0.0, 0.0, true, "fire"),
		_fold("折出前端聚焰折檐", 0.0, -0.39, 0.0, -0.15, false, "", Grip.STACK),
		_fold("沿下沿封好后托", 0.0, 0.39, 0.0, 0.15, false, "", Grip.STACK),
		_fold("斜收前角，定稳重心", -0.195, -0.27, -0.125, -0.2, true),
		_fold("压出两侧护翼", -0.195, 0.27, -0.145, 0.22, true),
	]


static func _fire_dart() -> Array:
	return [
		_fold("换火纸，将两侧折向中线", -0.39, 0.0, 0.0, 0.0, true, "fire"),
		_fold("再收一半，卷出细长火矢", -0.195, 0.0, 0.0, 0.0, true),
		_fold("压一道加强中脊", -0.0975, 0.0, -0.0225, 0.0, true),
		_fold("两边相接，收紧矢尖接缝", -0.06, 0.0, 0.0, 0.0, true),
		_fold("将下端回折，叠出承托折脚", 0.0, 0.39, 0.0, -0.21),
	]


static func _wood_body() -> Array:
	return [
		_fold("用木纸拢出宽肩折身", -0.39, 0.0, 0.0, 0.0, true, "wood"),
		_fold("上沿翻下，叠出领折", 0.0, -0.39, 0.0, -0.16, false, "", Grip.STACK),
		_fold("下沿向上折出稳固折底", 0.0, 0.39, 0.0, 0.17, false, "", Grip.STACK),
		_fold("斜折双肩，留出承接槽", -0.195, -0.275, -0.135, -0.215, true),
		_slit("从折底正中剪出双足", 0.28, 0.04),
		_fold("沿剪口分开外层，翻出左足", -0.04, 0.28, -0.15, 0.17, false, "", Grip.SEPARATED),
		_fold("分开右侧外层，翻出右足", 0.04, 0.28, 0.15, 0.17, false, "", Grip.SEPARATED),
	]


static func _wood_crown() -> Array:
	return [
		_fold("木纸向中间合起，折出笠顶", -0.39, 0.0, 0.0, 0.0, true, "wood"),
		_fold("再折两边，留一圈窄檐", -0.195, 0.0, -0.10, 0.0, true),
		_fold("把顶端翻向下沿", 0.0, -0.39, 0.0, 0.39, false, "", Grip.STACK),
		_fold("捏住整叠下沿，折出正檐", 0.0, 0.39, 0.0, 0.04, false, "", Grip.STACK),
		_fold("轻收上角，收齐纸帽轮廓", -0.1475, 0.0, -0.1125, 0.035, true),
	]


static func kit_steps(id: String) -> Array:
	if id == "ember" or id == "tank":
		var side_fins := [
			_fold("收拢稳翼", -0.39, 0.0, 0.0, 0.0, true),
			_fold("卷边", -0.195, 0.0, 0.0, 0.0, true),
			_fold("压边", -0.0975, 0.0, -0.015, 0.0, true),
			_fold("折出前翼尖", 0.0, -0.39, 0.0, -0.21),
			_fold("折出后尾翼", 0.0, 0.39, 0.0, 0.21),
		]
		return [
			_lance_part("fire", _fire_base(), 0.0, 0.014, 0.0),
			_lance_part("fire", side_fins, -0.219, 0.0, 0.0),
			_lance_part("fire", side_fins.duplicate(true), 0.219, 0.0, 0.0),
			_lance_part("fire", _fire_dart(), 0.0, 0.056, -0.18, 28, 0.90),
		]
	if id == "woodman" or id == "robot":
		var sleeves := [
			_fold("合肩", -0.39, 0.0, 0.0, 0.0, true),
			_fold("收袖", -0.195, 0.0, 0.0, 0.0, true),
			_fold("压袖", -0.0975, 0.0, -0.02, 0.0, true),
			_fold("叠肩", 0.0, -0.39, 0.0, 0.06),
			_fold("叠袖口", 0.0, 0.39, 0.0, -0.06),
		]
		return [
			_part("wood", _wood_body(), Vector3(0.0, 0.0, 0.15), 0.0, 90, 0.76),
			_part("wood", _wood_crown(), Vector3(0.0, 0.418, 0.15), 0.0, 90, 0.82),
			_part("wood", sleeves, Vector3(-0.184, 0.112, 0.15), 0.0, 90, 0.8),
			_part("wood", sleeves.duplicate(true), Vector3(0.184, 0.112, 0.15), 0.0, 90, 0.8),
		]
	if id == "dragon":
		var spine := [
			_fold("折出木质龙脊", -0.39, 0.0, 0.0, 0.0, true),
			_fold("收腰", -0.195, 0.0, 0.0, 0.0, true),
			_fold("尖首", -0.0975, -0.39, 0.0, -0.2925, true),
			_fold("长尾", -0.0975, 0.39, 0.066, 0.325, true),
		]
		var wings := [
			_fold("对折火纸翼背", 0.0, -0.39, 0.0, 0.39),
			_fold("后掠双翼", -0.39, 0.0, -0.2016, 0.3338, true),
			_slit("剪开翼膜", 0.39, 0.18),
			_fold("左翼叉", -0.012, 0.39, -0.194, 0.13, false, "", Grip.SEPARATED),
			_fold("右翼叉", 0.012, 0.39, 0.194, 0.13, false, "", Grip.SEPARATED),
			_fold("左翼衬", -0.012, 0.39, -0.194, 0.13, false, "", Grip.SEPARATED),
			_fold("右翼衬", 0.012, 0.39, 0.194, 0.13, false, "", Grip.SEPARATED),
		]
		return [
			_part("wood", spine, Vector3.ZERO, 0.0, 10, 0.84),
			_part("fire", wings, Vector3(0.0, 0.0, 0.006), 0.0, 12, 1.0),
		]
	return []


static func _lance_part(stock: String, steps: Array, x: float, y: float, z: float,
		tilt: int = 0, size: float = 1.0) -> Dictionary:
	const YAW := -29.0
	var offset := Vector3(x, y, z).rotated(Vector3.UP, deg_to_rad(YAW))
	return _part(stock, steps, Vector3(-0.036, 0.0, 0.07) + offset, YAW, tilt, size)


static func _part(stock: String, steps: Array, at: Vector3, yaw: float, tilt: int,
		size: float) -> Dictionary:
	return {"paper_type": stock, "steps": steps, "position": at, "yaw": yaw,
		"tilt": tilt, "scale": size}
