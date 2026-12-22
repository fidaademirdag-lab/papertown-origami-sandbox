class_name WorkshopUI
extends CanvasLayer
## Cotton paper controls, painted in the project's 1920 x 1080 design coordinates.
## Only the actual buttons participate in picking. The mat is interactive right up
## to the edges of a label, seal or decorative panel.

signal action(id: String)

const INK := Color("#2c4040")
const NIGHT := Color("#172e30")
const GOLD := Color("#e2be7d")
const MILK := Color("#fff0cf")
const WALNUT := Color("#77543a")
const TEAL := Color("#26665f")
const RED := Color("#a8442e")
const GUIDE_RECT := Rect2(38, 95, 307, 55)
const MENU_RECT := Rect2(38, 157, 307, 636)
const GUIDE_SECTIONS := ["简化跟折   ·   3 步上手", "深度匠心   ·   6 步与拼装", "立体展角   ·   折剪与飞行"]
const SHAPE_RECT := Rect2(38, 158, 158, 38)
const GRIP_RECT := Rect2(38, 204, 158, 38)
const SEAL_RECT := Rect2(1648, 34, 234, 255)
const DOCK := Rect2(89, 956, 1332, 111)
const BREATH := Rect2(DOCK.position.x + 1067, DOCK.position.y + 10, 248, 91)
const DECK := [
	["fire", "火纸", "F1", "firepaper", "fire", "暖焰火纸 · 透出柔和的琥珀光"],
	["water", "水纸", "F2", "leaf", "water", "青溪水纸 · 轻薄的薄荷色纸背"],
	["cardstock", "重卡", "F3", "book", "journal", "重卡工匠纸 · 厚实的亚麻纸面"],
	["fold", "折叠", "1", "mini_boat", "tool", "拖动纸角，沿金线对齐纸边或折痕 · Shift 暂停吸附 · Q / E 旋转纸张"],
	["cut", "剪口", "2", "scissors", "tool", "从纸边剪到另一边，裁去小纸片 · Q / E 旋转纸张"],
	["assemble", "拼装", "3", "lamp", "tool", "在垫上拼接托盘里的部件"],
	["sculpt", "立体", "4", "moth", "tool", "捏住折翼或展开的折痕，上拖立起，下拖合拢 · Shift 自由调角 · R 收平"],
]
const TOOLS := [
	["mirror", "镜像", "M", "沿纸张中轴同时折出两边"],
	["flip", "翻面", "F", "翻到纸背继续折 · Q / E 旋转纸张"],
	["unfold_last", "展一步", "U", "打开上一折，留下折痕和剪口"],
	["undo", "撤销", "Z", "回到上一步 · Ctrl + Z"],
	["unfold", "全展开", "R", "摊平整张纸，保留折痕与剪口"],
	["fresh", "新纸", "N", "换一张没有折痕的新纸"],
	["store", "存入", "P", "将作品收入左侧木托盘，最多 5 件"],
]
const KITS := [
	["kit_tank", "纸坦克", "炽焰纸坦克"],
	["kit_robot", "机器人", "工匠机器人"],
	["kit_dragon", "纸飞龙", "炽翼纸龙"],
]
const TRAITS := [
	["aero", "气动", Color("#447974")], ["spring", "弹力", Color("#a56a40")],
	["cavity", "空腔", Color("#518790")], ["rigidity", "刚度", Color("#8f6544")],
	["symmetry", "对称", Color("#74814e")],
]

var _canvas := Control.new()
var _serif := SystemFont.new()
var _body := SystemFont.new()
var _keys := SystemFont.new()
var _textures: Dictionary = {}
var _buttons: Dictionary = {}
var _tips: Dictionary = {}
var _catalog: Array = []
var _data: Dictionary = {}
var _menu_open := false
var _hover := ""
var _hover_time := 0.0
var _toast := ""
var _toast_time := 0.0
var _stamp_tier := ""
var _stamp_form := ""
var _stamp_time := 0.0
var _styles: Dictionary = {}
var _crafted := false
var _pulse_time := 0.
var _sculpt_angle := -1.0


func setup(catalog: Array) -> void:
	layer = 10
	_catalog = catalog
	_serif.font_names = PackedStringArray(["Noto Serif SC", "STKaiti", "KaiTi", "SimSun"])
	_serif.font_weight = 700
	_body.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans SC"])
	_body.font_weight = 500
	_keys.font_names = PackedStringArray(["Georgia", "Noto Serif", "Times New Roman"])
	_keys.font_weight = 700
	_canvas.name = "PaperTownHUD"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_paint)
	for base in ["card_journal", "card_fire", "card_water", "card_tool", "icon_moth", "icon_skylamp"]:
		_texture(base)
	for i in DECK.size():
		var item: Array = DECK[i]
		_texture("icon_" + item[3])
		_button(item[0], Rect2(DOCK.position.x + 17 + i * 85 + (23 if i > 2 else 0),
			DOCK.position.y + 10, 76, 91), item[5])
	for item: Array in TOOLS:
		_button(item[0], Rect2(), item[3])
	_button("awaken", BREATH, "让作品在掌心的风里醒来")
	_button("picker", GUIDE_RECT)
	_button("shape:square", SHAPE_RECT.grow_side(SIDE_RIGHT, -79), "换一张方纸 · Z 可取回上一张")
	_button("shape:a4", SHAPE_RECT.grow_side(SIDE_LEFT, -79), "换一张 A4 长纸 · Z 可取回上一张")
	_button("grip:surface", GRIP_RECT.grow_side(SIDE_RIGHT, -79), "捏起表层纸角 · 按住 Alt 临时折整叠")
	_button("grip:stack", GRIP_RECT.grow_side(SIDE_LEFT, -79), "连同下面的纸层一起折 · G 切换握法")
	_button("badge", Rect2(SEAL_RECT.position, Vector2(234, 78)))
	for i in KITS.size():
		_button(KITS[i][0], Rect2(54 + i * 95, 208, 85, 40), KITS[i][2])
	for i in 5:
		_button("part:%d" % i, Rect2(56 + i * 55, 259, 48, 36))
	for i in range(-1, _catalog.size()):
		var top := 172 if i == -1 else 253 + i * 45 + 38 * floori(i / 4.0)
		_button("guide:%d" % i, Rect2(51, top, 280, 43))
	_sync_hotspots()


func refresh(state: Dictionary) -> void:
	_data = state.duplicate()
	_crafted = state.stats.fold_count>0 or state.stats.cut_count>0 or state.part_count>0
	_sync_hotspots()
	_canvas.queue_redraw()


func sculpt_badge(angle: float) -> void:
	if _sculpt_angle != angle:
		_sculpt_angle = angle
		_canvas.queue_redraw()


func set_stack_grip(active: bool) -> void:
	if active != _data.get("stack_mode", false):
		_data.stack_mode = active
		_canvas.queue_redraw()


func toast(message: String) -> void:
	_toast = message
	_toast_time = 2.25
	_canvas.queue_redraw()


func clear_toast() -> void:
	_toast_time = 0.0
	_canvas.queue_redraw()


func stamp(tier_name: String, form: String) -> void:
	_stamp_tier = tier_name
	_stamp_form = form
	_stamp_time = 2.65
	_toast_time = 0.0
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	var redraw := false
	if _crafted and visible:
		_pulse_time += delta
		redraw = true
	if _hover != "" and _hover_time < 0.42:
		_hover_time += delta
		redraw = redraw or _hover_time >= 0.42
	if _toast_time > 0:
		_toast_time = maxf(_toast_time - delta, 0.0)
		redraw = redraw or _toast_time < 0.28 or _toast_time > 2.0
	if _stamp_time > 0:
		_stamp_time = maxf(_stamp_time - delta, 0.0)
		redraw = redraw or _stamp_time < 0.4 or _stamp_time > 2.22
	if redraw:
		_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _menu_open:
		return
	if event.is_action_pressed("ui_cancel"):
		_set_menu(false)
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		# Use the position of this press, even if the system pointer has moved on.
		var p := _canvas.make_canvas_position_local(event.position)
		if not GUIDE_RECT.has_point(p) and not MENU_RECT.has_point(p):
			_set_menu(false)


func _button(id: String, rect: Rect2, tip := "") -> void:
	var button := Button.new()
	button.name = id.replace(":", "_")
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_force_pass_scroll_events = false
	button.flat = true
	var empty := StyleBoxEmpty.new()
	for mode in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(mode, empty)
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(_press.bind(id))
	button.mouse_entered.connect(_enter.bind(id))
	button.mouse_exited.connect(_leave.bind(id))
	_buttons[id] = button
	_tips[id] = tip
	_canvas.add_child(button)


func _enter(id: String) -> void:
	_hover = id
	_hover_time = 0.0
	_canvas.queue_redraw()


func _leave(id: String) -> void:
	if _hover == id:
		_hover = ""
		_canvas.queue_redraw()


func _press(id: String) -> void:
	_set_menu(id == "picker" and not _menu_open)
	if id != "picker":
		action.emit(id)


func _set_menu(open: bool) -> void:
	_menu_open = open
	_sync_hotspots()
	_canvas.queue_redraw()


func _sync_hotspots() -> void:
	var assembly_mode: bool = _data.get("tool", "fold") == "assemble"
	var assembling := assembly_mode and not _menu_open
	for id: String in _buttons:
		var button: Button = _buttons[id]
		if id.begins_with("guide:"):
			button.visible = _menu_open
		elif id.begins_with("part:"):
			button.visible = assembling and int(id.get_slice(":", 1)) < int(_data.get("part_count", 0))
		elif id.begins_with("kit_"):
			button.visible = assembling
		elif id.begins_with("shape:") or id.begins_with("grip:"):
			button.visible = not _menu_open and not assembly_mode
		elif id == "flip" or id == "unfold_last":
			button.visible = not assembly_mode
		if not button.visible and _hover == id:
			_hover = ""
	# Leave the five assembly actions at their original spacing.
	var stride := 79 if assembly_mode else 57
	var x := DOCK.position.x + (651 if assembly_mode else 647)
	for item: Array in TOOLS:
		var button: Button = _buttons[item[0]]
		if button.visible:
			button.position = Vector2(x, DOCK.position.y + 11)
			button.size = Vector2(stride - 2, 89)
			x += stride


func _rect(id: String) -> Rect2:
	return (_buttons[id] as Button).get_rect()


func _texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = load("res://assets/ui/%s.png" % id)
	return _textures[id]


func _box(rect: Rect2, fill: Color, radius := 6, line := Color.TRANSPARENT, shadow := 0) -> void:
	var key := "%s/%s/%d/%d" % [fill.to_html(), line.to_html(), radius, shadow]
	if not _styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.corner_detail = 9
		if line.a > 0.0:
			style.set_border_width_all(1)
			style.border_color = line
		if shadow > 0:
			style.shadow_color = Color("#0b110fad")
			style.shadow_offset = Vector2(0, shadow * 0.4)
			style.shadow_size = shadow
		_styles[key] = style
	_canvas.draw_style_box(_styles[key], rect)


func _ink(rect: Rect2, text: String, pixels: int, color: Color, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if text.is_empty():
		return
	if font == null:
		font = _body
	var size := pixels
	while size > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > rect.size.x:
		size -= 1
	var y := rect.get_center().y + (font.get_ascent(size) - font.get_descent(size)) * 0.5
	_canvas.draw_string(font, Vector2(rect.position.x, y).round(), text, align, rect.size.x, size, color)


func _icon(id: String, rect: Rect2, color := Color.WHITE) -> void:
	_canvas.draw_texture_rect(_texture("icon_" + id), rect, false, color)


func _line(a: Vector2, b: Vector2, color: Color, width := 1.5) -> void:
	_canvas.draw_line(a, b, color, width, true)


func _path(origin: Vector2, points: Array, color: Color, width := 1.8) -> void:
	var path := PackedVector2Array()
	for point: Vector2 in points:
		path.append(origin + point)
	_canvas.draw_polyline(path, color, width, true)


func _star(point: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var v := Vector2.UP.rotated(PI * i / 4.0)
		points.append(point + v * radius * (1.0 if i % 2 == 0 else 0.28))
	_canvas.draw_colored_polygon(points, color)


func _paper(rect: Rect2, radius := 10) -> void:
	_box(rect, Color("#e7d6b2"), radius, Color("#c4a379"), 9)
	var inside := rect.grow(-3)
	_canvas.draw_texture_rect_region(_texture("card_journal"), inside,
		Rect2(59, 58, 111, 145), Color("#fff8ea"))
	_box(rect.grow(-6), Color.TRANSPARENT, maxi(2, radius - 4), Color("#a481515e"))


func _paint() -> void:
	_title()
	_instruction()
	_seal()
	_dock()
	if _menu_open:
		_menu()
	elif _data.get("tool", "fold") == "assemble":
		_assembly()
	else:
		_paper_switches()
	if _stamp_time > 0:
		_stamp()
	elif _toast_time > 0:
		_message(_toast, clampf(minf(_toast_time / 0.22, (2.25 - _toast_time) / 0.15), 0.0, 1.0))
	elif _hover_time >= 0.42 and not _tips.get(_hover, "").is_empty():
		var tip: String = _tips[_hover]
		if _hover == "unfold" and _data.get("tool") == "sculpt":
			tip = "收平所有展角，保留折叠与剪口 · Z 可恢复"
		_message(tip, 1.0, _rect(_hover).get_center().x)


func _title() -> void:
	# A cut-paper moon sits in the same lacquer frame as the book selector.
	_box(Rect2(38, 31, 307, 88), NIGHT, 15, Color("#ad8c58"), 8)
	var moon := Vector2(73, 62)
	_canvas.draw_circle(moon, 17.5, GOLD, true, -1.0, true)
	_canvas.draw_circle(moon + Vector2(6.5, -5), 16, NIGHT, true, -1.0, true)
	_star(moon + Vector2(8, -1), 6.5, MILK)
	_star(moon + Vector2(16, -10), 2.5, MILK)
	_ink(Rect2(100, 37, 138, 50), "牧月纸镇", 32, MILK, _serif)
	_line(Vector2(249, 53), Vector2(249, 73), Color(GOLD, 0.55), 1)
	_ink(Rect2(256, 43, 81, 40), "折纸工坊", 17, GOLD, _serif)
	_paper(GUIDE_RECT, 9)
	_icon("book", Rect2(51, 100, 44, 44))
	_ink(Rect2(99, 98, 45, 49), "图谱", 18, WALNUT, _serif)
	_line(Vector2(154, 111), Vector2(154, 134), Color("#75532377"), 1)
	var g := int(_data.get("guide", -1))
	var title: String = _catalog[g].name if g >= 0 and g < _catalog.size() else "自由空白纸"
	_ink(Rect2(162, 98, 136, 49), title, 19, TEAL if _hover == "picker" else INK, _serif)
	var direction := -1 if _menu_open else 1
	_path(Vector2(315, 122), [Vector2(-6, -3 * direction), Vector2(0, 3 * direction),
		Vector2(6, -3 * direction)], TEAL, 2.2)


func _paper_switches() -> void:
	_paper(SHAPE_RECT, 9)
	_paper(GRIP_RECT, 9)
	var stock := "shape:" + str(_data.get("paper_shape", "square"))
	var grip := "grip:stack" if _data.get("stack_mode", false) else "grip:surface"
	for id: String in ["shape:square", "shape:a4", "grip:surface", "grip:stack"]:
		var r := _rect(id)
		var p := r.get_center()
		var active := id == stock or id == grip
		var accent := Color("#9e4b29") if id == "grip:stack" else TEAL
		if active:
			_box(r.grow(-4), accent, 6, Color("#ffdc98"))
		elif _hover == id:
			_box(r.grow(-4), Color("#deca9f"), 6, Color("#ad906b"))
		var ink := MILK if active else INK
		var detail := GOLD if active else WALNUT
		match id:
			"shape:square", "shape:a4":
				var square := id == "shape:square"
				var size := Vector2(14 if square else 10, 14)
				var center := p + Vector2(-19 if square else -15, 0)
				_canvas.draw_rect(Rect2((center - size / 2).round(), size), detail, false, 1.5, true)
				_ink(Rect2(p + Vector2(-10, -16), Vector2(40, 32)), "方纸" if square else "A4",
					17, ink, _serif if square else _keys)
			"grip:surface":
				for i in 3:
					_line(p + Vector2(-26, -4 + 4 * i), p + Vector2(-12, -4 + 4 * i),
						ink if i == 0 else Color(detail, 0.6), 2.0 if i == 0 else 1.2)
				_ink(Rect2(p + Vector2(-10, -16), Vector2(40, 32)), "表层", 17, ink, _serif)
			"grip:stack":
				_ink(Rect2(p + Vector2(-31, -16), Vector2(40, 32)), "整叠", 17, ink, _serif)
				var key := Rect2(p + Vector2(11, -9), Vector2(18, 18))
				_box(key, Color(ink, 0.06), 4, Color(detail, 0.7))
				_ink(key, "G", 13, ink, _keys)


func _menu() -> void:
	_paper(MENU_RECT)
	for section in GUIDE_SECTIONS.size():
		var y := 234 + section * 218
		var label: String = GUIDE_SECTIONS[section]
		_ink(Rect2(67, y - 17, 250, 34), label, 16, WALNUT, _serif)
		_line(Vector2(61, y), Vector2(90, y), Color("#ab916a"), 1.0)
		_line(Vector2(293, y), Vector2(322, y), Color("#ab916a"), 1.0)
	for i in range(-1, _catalog.size()):
		var id := "guide:%d" % i
		var r := _rect(id)
		var selected: bool = _data.get("guide", -1) == i
		if selected or _hover == id:
			_box(r.grow(-1), TEAL if selected else Color("#dac8a3"), 6)
		var color := MILK if selected else INK
		var label: String = "自由空白纸" if i == -1 else _catalog[i].name
		var number := "◇" if i == -1 else "0%d" % (i % 4 + 1)
		_ink(Rect2(62, r.position.y, 37, 43), number, 16, GOLD if selected else WALNUT,
			_serif if i == -1 else _keys)
		_ink(Rect2(109, r.position.y, 179, 43), label, 19, color, _serif, HORIZONTAL_ALIGNMENT_LEFT)
		if selected:
			_star(Vector2(305, r.get_center().y), 7, GOLD)
		elif i >= 0:
			var note := "拼装" if i in [6, 7] else ("6 折" if i == 5 else "%d 步" % _catalog[i].steps.size())
			_ink(Rect2(269, r.position.y, 49, 43), note, 14, WALNUT)


func _instruction() -> void:
	var text: String = _data.get("instruction", "")
	var g := int(_data.get("guide", -1))
	var idx := int(_data.get("step", 0))
	var guided: bool = g >= 0 and g < _catalog.size() and idx < _catalog[g].steps.size()
	if _sculpt_angle >= 0.0 and _data.get("tool") == "sculpt":
		text = "立体展角 · %d°" % roundi(_sculpt_angle)
		guided = false
	if not guided and text.is_empty():
		return
	var prefix := ""
	if guided:
		prefix = "第 %d/%d 步" % [idx + 1, _catalog[g].steps.size()]
		if g == 5:
			prefix = "剪口" if _catalog[g].steps[idx].get("interlude", false) else "第 %d/6 折" % [idx + 1 - int(idx > 4)]
		if text.begins_with("第") and text.contains("步"):
			text = text.substr(text.find("步") + 1).strip_edges().trim_prefix("·").strip_edges()
		if text.is_empty():
			text = _catalog[g].steps[idx].text
	var width := clampf(_body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		+ (186 if guided else 86), 272, 972)
	var r := Rect2(roundf(960 - width / 2), 40, width, 64)
	_box(r, Color("#172f30f2"), 30, Color("#ceae72"), 7)
	_box(r.grow(-5), Color.TRANSPARENT, 25, Color("#c3a36659"))
	var x := r.position.x + 26
	_star(Vector2(x, 72), 6.5, GOLD)
	if guided:
		_ink(Rect2(x + 12, 40, 93, 64), prefix, 19, GOLD, _serif)
		_line(Vector2(x + 113, 60), Vector2(x + 113, 84), Color("#c1a6778f"), 1)
		x += 115
	_ink(Rect2(x + 13, 40, r.end.x - x - 53, 64), text, 21, MILK)
	_star(Vector2(r.end.x - 26, 72), 6.5, GOLD)


func _seal() -> void:
	var stats: Dictionary = _data.get("stats", {})
	var tier: String = stats.get("tier_name", "稚拙活物")
	var form: String = stats.get("predicted_form", "未折之纸")
	var expanded: bool = _data.get("badge", true)
	var accent: Color = {"金线名物": Color("#9a5d10"), "实用良品": TEAL, "待折原纸": TEAL}.get(tier, RED)
	var panel := SEAL_RECT
	if not expanded:
		panel.size.y = 78
	_paper(panel)
	var center := Vector2(1692, 76 if expanded else 73)
	_canvas.draw_circle(center, 27, Color(accent, 0.95), true, -1, true)
	_canvas.draw_circle(center, 23.5, Color(MILK, 0.62), false, 1.0, true)
	_icon("moth", Rect2(center - Vector2(24, 24), Vector2(48, 48)))
	_ink(Rect2(1725, 43 if expanded else 40, 119, 37), tier, 24, accent, _serif)
	_ink(Rect2(1719, 77 if expanded else 74, 131, 28), form, 15, INK)
	var direction := -1 if expanded else 1
	_path(Vector2(1856, 63), [Vector2(-5, -3 * direction), Vector2(0, 2 * direction),
		Vector2(5, -3 * direction)], TEAL if _hover == "badge" else WALNUT)
	if not expanded:
		return
	_line(Vector2(1668, 117), Vector2(1753, 117), Color("#9575428c"), 1)
	_line(Vector2(1777, 117), Vector2(1862, 117), Color("#9575428c"), 1)
	_star(Vector2(1765, 117), 5.5, Color("#aa7c45"))
	for i in TRAITS.size():
		var measure: Array = TRAITS[i]
		var amount := clampf(float(stats.get(measure[0], 0.0)), 0.0, 1.0)
		var y := 141 + 29 * i
		_trait_icon(i, Vector2(1679, y), measure[2])
		_ink(Rect2(1696, y - 13, 45, 26), measure[1], 17, INK, _serif)
		_box(Rect2(1755, y - 3, 104, 7), Color("#cfc1a3"), 4)
		if amount > 0:
			var w := maxf(6, roundf(amount * 104))
			_box(Rect2(1755, y - 3, w, 7), measure[2], 4)
			_canvas.draw_circle(Vector2(1755 + w - 3.5, y + 0.5), 1.45, Color("#f5dfac"))


func _trait_icon(i: int, p: Vector2, c: Color) -> void:
	match i:
		0:
			_path(p, [Vector2(-9, 0), Vector2(9, -7), Vector2(4, 7), Vector2(-1, 2), Vector2(-9, 0)], c)
			_line(p + Vector2(-1, 2), p + Vector2(8, -6), c, 1.4)
		1:
			_path(p, [Vector2(-6, -7), Vector2(6, -7), Vector2(-6, -2), Vector2(6, 2),
				Vector2(-6, 7), Vector2(6, 7)], c)
		2:
			_canvas.draw_circle(p, 7, c, false, 1.7, true)
			_canvas.draw_arc(p, 4, -2.9, -1.7, 8, c, 1.4, true)
		3:
			_path(p, [Vector2(-7, -6), Vector2(0, -8), Vector2(7, -6), Vector2(6, 2),
				Vector2(0, 8), Vector2(-6, 2), Vector2(-7, -6)], c)
			_line(p + Vector2(0, -5), p + Vector2(0, 4), c)
		4:
			_line(p + Vector2(0, -9), p + Vector2(0, 9), c, 1.2)
			for side in [-1, 1]:
				_path(p, [Vector2(side * 3, -6), Vector2(side * 9, 3),
					Vector2(side * 3, 6), Vector2(side * 3, -6)], c, 1.4)


func _dock() -> void:
	_box(DOCK, Color("#142b2df5"), 22, Color("#b7985d"), 14)
	_box(DOCK.grow(-6), Color.TRANSPARENT, 17, Color("#c3a67152"))
	for offset in [279, 637, 1054]:
		var center := Vector2(DOCK.position.x + offset, DOCK.get_center().y)
		_line(center + Vector2(0, -36), center + Vector2(0, -9), Color("#957c50"), 1.0)
		_line(center + Vector2(0, 10), center + Vector2(0, 37), Color("#957c50"), 1.0)
		_star(center, 4.8, GOLD)
	for item: Array in DECK:
		_card(item)
	for item: Array in TOOLS:
		var id: String = item[0]
		if not _buttons[id].visible:
			continue
		var r := _rect(id)
		var selected: bool = id == "mirror" and _data.get("mirror", false)
		if selected or _hover == id:
			_box(r.grow(-1), Color("#325654") if selected else Color("#ffffff12"), 12,
				Color("#c4ae7f") if selected else Color("#d5c9975a"))
		var color := MILK if _hover == id else GOLD
		var center := r.get_center()
		_tool_icon(id, center - Vector2(0, 21), color)
		var label: String = "收平" if id == "unfold" and _data.get("tool") == "sculpt" else item[1]
		_ink(Rect2(r.position.x, r.position.y + 41, r.size.x, 24), label, 17, MILK, _serif)
		_ink(Rect2(r.position.x, r.position.y + 65, r.size.x, 21), item[2], 14, color, _keys)
	_breath_button()


func _card(item: Array) -> void:
	var id: String = item[0]
	var selected: bool = id == _data.get("tool", "fold") or id == _data.get("material", "fire")
	var r := _rect(id)
	if selected or _hover == id:
		r.position.y -= 6 if selected else 3
		_box(r.grow(2), Color("#b4813c"), 10, Color("#ffe5a1"), 5)
		_box(r.grow(5), Color.TRANSPARENT, 13, Color("#f6c26c93"))
	var tint := Color.WHITE if selected or _hover == id else Color("#d7d3c7")
	_canvas.draw_texture_rect_region(_texture("card_" + item[4]), r.grow(4),
		Rect2(19, 19, 218, 218), tint)
	var p := r.position
	_icon(item[3], Rect2(p + Vector2(13, 6), Vector2(54, 54)))
	_box(Rect2(p + Vector2(5, 5), Vector2(24, 20)), Color("#8e4127") if selected else INK, 5)
	_ink(Rect2(p + Vector2(5, 4), Vector2(24, 20)), item[2], 13, MILK, _keys)
	_ink(Rect2(p + Vector2(4, 57), Vector2(r.size.x - 8, 29)), item[1], 19, INK, _serif)
	if selected:
		_star(Vector2(r.get_center().x, r.end.y + 8), 5, Color("#ffe6a8"))


func _tool_icon(id: String, p: Vector2, c: Color) -> void:
	match id:
		"mirror":
			_line(p + Vector2(0, -15), p + Vector2(0, 15), c, 1.4)
			for s in [-1, 1]:
				_path(p, [Vector2(s * 5, -11), Vector2(s * 16, -4), Vector2(s * 16, 10),
					Vector2(s * 5, 5), Vector2(s * 5, -11)], c, 2.0)
		"flip":
			_path(p, [Vector2(-12, -4), Vector2(8, -8), Vector2(12, 10),
				Vector2(-8, 14), Vector2(-12, -4)], c, 1.9)
			_canvas.draw_arc(p + Vector2(0, 2), 16, -2.6, -0.54, 22, c, 2.0, true)
			_path(p, [Vector2(7, -7), Vector2(14, -6), Vector2(15, -13)], c, 2.0)
		"unfold_last":
			_path(p, [Vector2(-15, 8), Vector2(1, 12), Vector2(15, 5),
				Vector2(15, -10), Vector2(1, -3), Vector2(1, 12)], c, 1.9)
			_path(p, [Vector2(1, -3), Vector2(-8, -13), Vector2(-8, 2), Vector2(1, 12)], c, 1.9)
			_line(p + Vector2(-15, 8), p + Vector2(-15, -4), c, 1.4)
		"undo":
			_canvas.draw_arc(p + Vector2(1, 1), 12, -2.8, 2.23, 29, c, 2.4, true)
			_path(p, [Vector2(-12, -12), Vector2(-11, -2), Vector2(-1, -4)], c, 2.4)
		"unfold":
			_path(p, [Vector2(-15, -7), Vector2(-5, -12), Vector2(5, -7), Vector2(15, -12),
				Vector2(15, 7), Vector2(5, 12), Vector2(-5, 7), Vector2(-15, 12), Vector2(-15, -7)], c, 2.0)
			for s in [-1, 1]:
				_line(p + Vector2(s * 5, -10 + s * 2), p + Vector2(s * 5, 9 + s * 2), c)
		"fresh":
			_path(p, [Vector2(-10, -13), Vector2(3, -13), Vector2(11, -5), Vector2(11, 13),
				Vector2(-10, 13), Vector2(-10, -13)], c, 2.0)
			_path(p, [Vector2(3, -13), Vector2(3, -5), Vector2(11, -5)], c)
			_line(p + Vector2(-5, 3), p + Vector2(5, 3), c, 2.0)
			_line(p + Vector2(0, -2), p + Vector2(0, 8), c, 2.0)
		"store":
			_path(p, [Vector2(-12, -6), Vector2(-16, 4), Vector2(-16, 11), Vector2(16, 11),
				Vector2(16, 4), Vector2(12, -6)], c, 2.0)
			_path(p, [Vector2(-16, 4), Vector2(-6, 4), Vector2(-3, 7), Vector2(3, 7),
				Vector2(6, 4), Vector2(16, 4)], c, 2.0)
			_line(p + Vector2(0, -15), p + Vector2(0, 0), c, 2.0)
			_path(p, [Vector2(-6, -6), Vector2(0, 0), Vector2(6, -6)], c, 2.0)
			var count := int(_data.get("part_count", 0))
			if count > 0:
				_canvas.draw_circle(p + Vector2(20, -10), 10, TEAL)
				_ink(Rect2(p + Vector2(10, -20), Vector2(20, 20)), str(count), 13, MILK, _keys)


func _breath_button() -> void:
	var r := BREATH
	var pulse := .5+.5*sin(_pulse_time*2.8) if _crafted else 0.
	if _hover == "awaken":
		r.position.y -= 3
	for i in range(4, 0, -1):
		_box(r.grow(i * (3.+pulse)), Color(Color("#ffb740"),.055+.065*pulse), 15 + 3 * i)
	_box(r, Color("#e8ad5f") if _hover == "awaken" else Color("#d8974e"), 15,
		Color("#ffda8b"), 5)
	_box(r.grow(-4), Color("#f3c881").lerp(Color("#ffe6a2"),pulse*.68), 12, Color("#926131"))
	_canvas.draw_texture_rect_region(_texture("card_fire"), r.grow(-8), Rect2(57, 53, 113, 139),
		Color(1.0, 0.83, 0.54, 0.65))
	var p := r.position
	_icon("skylamp", Rect2(p + Vector2(7, 10), Vector2(69, 69)))
	_ink(Rect2(p + Vector2(66, 11), Vector2(169, 43)), "吹一口气 · 赋灵", 22, Color("#583418"), _serif)
	_ink(Rect2(p + Vector2(103, 52), Vector2(94, 23)), "S P A C E", 14, Color("#784826"), _keys)
	_star(p + Vector2(95, 64), 4.5, Color("#9f5b22"))
	_star(p + Vector2(205, 64), 4.5, Color("#9f5b22"))


func _assembly() -> void:
	var n := int(_data.get("part_count", 0))
	_paper(Rect2(38, 163, 307, 145))
	_ink(Rect2(54, 169, 275, 32), "拼装图例   ·   托盘 %d / 5" % n, 18, INK, _serif)
	for kit: Array in KITS:
		var r := _rect(kit[0])
		var hovered: bool = _hover == kit[0]
		_box(r, TEAL if hovered else MILK, 7, TEAL if hovered else Color("#ab895d"))
		_ink(r, kit[1], 18, MILK if hovered else INK, _serif)
	for i in 5:
		var id := "part:%d" % i
		var r := _rect(id)
		var selected: bool = i == _data.get("selected", -1) and i < n
		var color := TEAL if selected else Color("#c7b28d") if _hover == id else Color("#dfcfad")
		_box(r, color, 6, Color("#98744790"))
		if i < n:
			_ink(r, "%02d" % (i + 1), 18, MILK if selected else INK, _keys)
		else:
			_line(r.get_center() - Vector2(6, 0), r.get_center() + Vector2(6, 0), Color("#bea782"))
	if _stamp_time <= 0 and _toast_time <= 0 and _hover_time < 0.42:
		_message("拖近吸附   ·   Q / E 或滚轮旋转   ·   T 立起   ·   W / S 升降   ·   [  ] 缩放   ·   Del 移除", 1.0)


func _message(message: String, alpha: float, x := 960.0) -> void:
	var width := clampf(_body.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 68, 165, 1050)
	x = clampf(x, width / 2 + 24, 1896 - width / 2)
	var r := Rect2(roundf(x - width / 2), 867 + (1.0 - alpha) * 7, width, 48)
	_box(r, Color(NIGHT, alpha * 0.95), 23, Color(GOLD, alpha * 0.85))
	_star(Vector2(r.position.x + 20, r.get_center().y), 4.5, Color(GOLD, alpha))
	_star(Vector2(r.end.x - 20, r.get_center().y), 4.5, Color(GOLD, alpha))
	_ink(r.grow(-11), message, 18, Color(MILK, alpha))


func _stamp() -> void:
	var age := 2.65 - _stamp_time
	var alpha := clampf(minf(age / 0.15, _stamp_time / 0.38), 0.0, 1.0)
	var scale_factor := 1.0 + 0.38 * pow(maxf(0.0, 1.0 - age / 0.24), 2.0)
	_canvas.draw_set_transform(Vector2(960, 805), -0.035, Vector2.ONE * scale_factor)
	_box(Rect2(-197, -53, 394, 106), Color(NIGHT, alpha * 0.95), 15, Color(GOLD, alpha))
	_box(Rect2(-191, -47, 382, 94), Color.TRANSPARENT, 12, Color(GOLD, alpha * 0.6))
	_canvas.draw_circle(Vector2(-134, 0), 35, Color(RED, alpha))
	_canvas.draw_circle(Vector2(-134, 0), 31, Color(MILK, alpha), false, 1.5, true)
	_icon("moth", Rect2(-166, -32, 64, 64), Color(Color.WHITE, alpha))
	_ink(Rect2(-94, -44, 252, 52), _stamp_tier, 34, Color(GOLD, alpha), _serif)
	_ink(Rect2(-94, 8, 252, 30), _stamp_form, 20, Color(MILK, alpha), _serif)
	_star(Vector2(-70, -16), 6, Color(GOLD, alpha))
	_star(Vector2(134, -16), 6, Color(GOLD, alpha))
	_canvas.draw_set_transform(Vector2.ZERO)

