class_name WorkshopUI
extends CanvasLayer
## Streamlined Chapter 1 In-World Tabletop Origami HUD (1920 x 1080).
## Dual-attribute Fire (warm golden glow) & Water (non-glowing crisp bamboo-celadon) only.
## Zero sound paper, zero A4/surface-stack switches, zero 5-slot tray or assembly clutter.

signal action(id: String)

const CARD := Color("#f7f4eef2")
const CARD_SOLID := Color("#f7f4ee")
const CARD_SOFT := Color("#ede8df")
const CARD_HOVER := Color("#e6dfd3")
const LINE := Color("#d7d0c4")
const LINE_SOFT := Color("#e4ddd2")
const INK := Color("#2e2a33")
const MUTED := Color("#6f6a76")
const ACCENT := Color("#b86636")
const ACCENT_BG := Color("#f5e3cc")
const WAKE_FILL := Color("#e8ba74")
const WAKE_HOVER := Color("#f0c682")
const WAKE_INK := Color("#4e2f13")
const SHADOW := Color("#241f2c24")

const ICON_FIRE := preload("res://assets/ui/icon_firepaper.png")
const ICON_WATER := preload("res://assets/ui/icon_leaf.png")

const PROP_META := {
	"fire": {
		"name": "火纸",
		"full_name": "暖焰原纸",
		"domain": "柔金发光 · 照明升空",
		"blank_hint": "拖起纸角，沿虚线折叠",
		"swatch": Color("#eaa554"),
		"swatch_dark": Color("#c97c38"),
		"ink": Color("#833f21"),
		"soft": Color("#fff3dd"),
	},
	"wood": {
		"name": "绿叶",
		"full_name": "绿叶纸",
		"domain": "叶脉回弹 · 遇水舒展",
		"blank_hint": "拖起纸角，沿虚线折叠",
		"swatch": Color("#63b6a7"),
		"swatch_dark": Color("#387d76"),
		"ink": Color("#204e4f"),
		"soft": Color("#dff2eb"),
	},
	"sound": {
		"name": "黑叶",
		"full_name": "黑藤原叶",
		"domain": "折痕坚韧",
		"blank_hint": "拖起纸角，沿虚线折叠",
		"swatch": Color("#9a8fc4"),
		"swatch_dark": Color("#5d5488"),
		"ink": Color("#3c3562"),
		"soft": Color("#ece9f7"),
	},
}

const GUIDE_RECT := Rect2(36, 78, 306, 54)
const SEAL_RECT := Rect2(1594, 30, 290, 356)
const WAKE_CTA := Rect2(690, 884, 540, 48)
const DOCK := Rect2(262, 956, 872, 96)
const BREATH := Rect2(DOCK.position.x + 618, DOCK.position.y + 12, 238, 72)
const AUTO_BTN := Rect2(1150, 968, 150, 72)
const JOURNAL_BTN := Rect2(1316, 972, 158, 64)
const EXIT_BTN := Rect2(1490, 972, 168, 64)

const PAPER_DECK := [
	["fire", "火纸", "F1", "暖焰原纸（火属性 · 柔和暖光）"],
	["wood", "绿叶", "F2", "绿原叶（木属性 · 浮叶与纸蛙）"],
]
const SOUND_DECK_ITEM := ["sound", "黑叶", "F3", "黑藤原叶"]
const HAND_TOOLS := [
	["mirror", "镜像", "M", "沿中轴左右同时对称折叠"],
	["undo", "撤销", "Z", "回到上一步 · Ctrl + Z"],
	["flip", "翻面", "F", "翻到纸背继续折 · Q / E 旋转"],
	["unfold", "全展开", "R", "摊平整张纸重新折（保留原纸不消耗）"],
]
const TRAITS := [
	["aero", "气动", Color("#56837f")],
	["spring", "弹力", Color("#b87544")],
	["cavity", "空腔", Color("#5b7892")],
	["resonance", "共鸣", Color("#7b729c")],
	["symmetry", "对称", Color("#6a8559")],
]
const CH1_GUIDE_IDS := ["handlamp", "moth", "lantern", "boat", "lotus_pad", "scissors"]
const SOUND_GUIDE_IDS := ["sound_chime", "sound_bird", "frog"]

var allowed:Array=[]
var embedded_mode := true
var _canvas := Control.new()
var _serif := SystemFont.new()
var _body := SystemFont.new()
var _keys := SystemFont.new()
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
var _pulse_time := 0.0


func setup(catalog: Array) -> void:
	layer = 10
	_catalog = catalog
	_serif.font_names = PackedStringArray(["Noto Serif SC", "Microsoft YaHei UI", "SimSun"])
	_serif.font_weight = 700
	_body.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans SC"])
	_body.font_weight = 500
	_keys.font_names = PackedStringArray(["Segoe UI", "Microsoft YaHei UI", "Noto Sans"])
	_keys.font_weight = 600

	_canvas.name = "PaperTownTabletopHUD"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_paint)

	for i in PAPER_DECK.size():
		var item: Array = PAPER_DECK[i]
		_button(item[0], Rect2(DOCK.position.x + 16 + i * 82, DOCK.position.y + 10, 74, 76), item[3])
	_button("sound", Rect2(), SOUND_DECK_ITEM[3])
	_button("cut", Rect2(), "已折出叶脉剪刀 · 按 2 切换剪裁纸张")
	for item: Array in HAND_TOOLS:
		_button(item[0], Rect2(), item[3])
	_button("awaken", BREATH, "按 Space 吹气鼓起 3D 成形并带回手中")
	_button("awaken_cta", WAKE_CTA, "点击或按 Space 吹气鼓起带回手中")
	_button("auto_fold", AUTO_BTN, "沿当前折谱自动折成良品")
	_button("journal", JOURNAL_BTN, "查阅折纸手账 · Tab")
	_button("exit_bench", EXIT_BTN, "收起折纸台，返回当前场景 · Esc")
	_button("picker", GUIDE_RECT, "按当前纸材切换引导折谱或自由折纸")
	_button("badge", Rect2(SEAL_RECT.position, Vector2(SEAL_RECT.size.x, 60)), "折叠 / 展开属性评定卡")
	for i in range(-1, _catalog.size()):
		_button("guide:%d" % i, Rect2(46, 180, 286, 44))
	_sync_hotspots()


func visible_guide_ids() -> Array[int]:
	var mat: String = str(_data.get("material", "fire"))
	var locked_props: Array = _data.get("locked_properties", [])
	var result: Array[int] = [-1]
	if mat in locked_props:
		return result
	var allow_swallow: bool = bool(_data.get("fire_swallow_unlocked", false))
	for i in _catalog.size():
		var entry: Dictionary = _catalog[i]
		if str(entry.get("property", "fire")) != mat:
			continue
		var gid: String = str(entry.get("id", ""))
		var ok_id := gid in allowed
		if not ok_id:
			continue
		result.append(i)
	return result


func _menu_rect() -> Rect2:
	var mat: String = str(_data.get("material", "fire"))
	var locked_props: Array = _data.get("locked_properties", [])
	var extra := 42 if mat in locked_props else 0
	var rows := visible_guide_ids().size()
	return Rect2(36, 138, 306, 44 + rows * 48 + extra + 12)


func refresh(state: Dictionary) -> void:
	_data = state.duplicate(true)
	var st: Dictionary = _data.get("stats", {})
	var has_sheet: bool = bool(_data.get("has_active_sheet", true))
	_crafted = has_sheet and (int(st.get("fold_count", 0)) > 0 or int(st.get("cut_count", 0)) > 0)
	_sync_hotspots()
	_canvas.queue_redraw()


func set_stack_grip(_active: bool) -> void:
	pass


func toast(message: String) -> void:
	_toast = message
	_toast_time = 2.4
	_canvas.queue_redraw()


func clear_toast() -> void:
	_toast_time = 0.0
	_canvas.queue_redraw()


func stamp(tier_name: String, form: String) -> void:
	_stamp_tier = tier_name
	_stamp_form = form
	_stamp_time = 2.1
	_toast_time = 0.0
	_canvas.queue_redraw()


func clear_stamp() -> void:
	_stamp_time = 0.0
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var redraw := false
	if _crafted:
		_pulse_time += delta
		redraw = true
	if _hover != "" and _hover_time < 0.42:
		_hover_time += delta
		redraw = redraw or _hover_time >= 0.42
	if _toast_time > 0.0:
		_toast_time = maxf(_toast_time - delta, 0.0)
		redraw = redraw or _toast_time < 0.28 or _toast_time > 2.1
	if _stamp_time > 0.0:
		_stamp_time = maxf(_stamp_time - delta, 0.0)
		redraw = redraw or _stamp_time < 0.4 or _stamp_time > 1.7
	if redraw:
		_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or not _menu_open:
		return
	if event.is_action_pressed("ui_cancel"):
		_set_menu(false)
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		var p := _canvas.make_canvas_position_local(event.position)
		if not GUIDE_RECT.has_point(p) and not _menu_rect().has_point(p):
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
	if id == "picker":
		_set_menu(not _menu_open)
		return
	_set_menu(false)
	action.emit("awaken" if id == "awaken_cta" else id)


func _set_menu(open: bool) -> void:
	_menu_open = open
	_sync_hotspots()
	_canvas.queue_redraw()


func _sync_hotspots() -> void:
	var has_scissors: bool = bool(_data.get("scissors_unlocked", false))
	var allowed := visible_guide_ids()
	var menu_y := _menu_rect().position.y + 44.0

	for id: String in _buttons:
		var button: Button = _buttons[id]
		if id.begins_with("guide:"):
			var idx := int(id.get_slice(":", 1))
			var pos := allowed.find(idx)
			button.visible = _menu_open and pos >= 0
			if button.visible:
				button.position = Vector2(46, menu_y + pos * 48.0)
				button.size = Vector2(286, 44)
		elif id == "awaken_cta":
			button.visible = _crafted and _stamp_time <= 0.0 and not _data.get("auto_fold",false)
		elif id == "cut":
			button.visible = has_scissors
		button.disabled=id!="exit_bench" and _data.get("auto_fold",false)
		if not button.visible and _hover == id:
			_hover = ""

	var stock_sync: Dictionary = _data.get("paper_stock", {"fire": 0, "wood": 0, "sound": 0})
	var show_sound_pouch: bool = str(_data.get("material", "")) == "sound" or int(stock_sync.get("sound", 0)) > 0
	if show_sound_pouch:
		for pi in 3:
			var pid: String = ["fire", "wood", "sound"][pi]
			var pb: Button = _buttons[pid]
			pb.visible = true
			pb.position = Vector2(DOCK.position.x + 12 + pi * 55, DOCK.position.y + 10)
			pb.size = Vector2(51, 76)
	else:
		_buttons["sound"].visible = false
		for pi in 2:
			var pid2: String = ["fire", "wood"][pi]
			var pb2: Button = _buttons[pid2]
			pb2.visible = true
			pb2.position = Vector2(DOCK.position.x + 16 + pi * 82, DOCK.position.y + 10)
			pb2.size = Vector2(74, 76)

	# Dynamically space the 4 pure hand tools (plus optional `纸剪 2` once crafted!) inside the compact dock
	var hx := DOCK.position.x + 196.0
	var count := 5 if has_scissors else 4
	var span := 404.0
	var stride := span / float(count)
	if has_scissors:
		var cb: Button = _buttons["cut"]
		cb.position = Vector2(hx, DOCK.position.y + 10)
		cb.size = Vector2(stride - 8.0, 76)
		hx += stride
	for item: Array in HAND_TOOLS:
		var b: Button = _buttons[item[0]]
		b.position = Vector2(hx, DOCK.position.y + 10)
		b.size = Vector2(stride - 8.0, 76)
		hx += stride


func _rect(id: String) -> Rect2:
	return (_buttons[id] as Button).get_rect()


func _box(rect: Rect2, fill: Color, radius := 10, line := Color.TRANSPARENT, shadow := 0, line_w := 1) -> void:
	var key := "%s/%s/%d/%d/%d" % [fill.to_html(), line.to_html(), radius, shadow, line_w]
	if not _styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.corner_detail = 8
		if line.a > 0.0:
			style.set_border_width_all(line_w)
			style.border_color = line
		if shadow > 0:
			style.shadow_color = SHADOW
			style.shadow_offset = Vector2(0, shadow * 0.35)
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


func _line(a: Vector2, b: Vector2, color: Color, width := 1.4) -> void:
	_canvas.draw_line(a, b, color, width, true)


func _path(origin: Vector2, points: Array, color: Color, width := 1.7) -> void:
	var path := PackedVector2Array()
	for point: Vector2 in points:
		path.append(origin + point)
	_canvas.draw_polyline(path, color, width, true)


func _prop_info() -> Dictionary:
	return PROP_META.get(str(_data.get("material", "fire")), PROP_META.fire)


func _world_function_summary(soul: Dictionary, stats: Dictionary) -> String:
	var folds := int(stats.get("fold_count", 0))
	var cuts := int(stats.get("cut_count", 0))
	if folds == 0 and cuts == 0:
		return str(_prop_info().blank_hint)
	var idx:=int(_data.get("guide",-1))
	if idx>=0:return str(_catalog[idx].name)+"  ·  "+str(_catalog[idx].role)
	return "自由试折"


func _paint() -> void:
	_title_and_picker()
	_instruction()
	_property_card()
	_dock()
	_side_pills()
	if _menu_open:
		_menu()
	if _stamp_time > 0.0:
		_stamp()
	else:
		if _crafted and not _data.get("auto_fold",false):
			_wake_cta_pill()
		if _toast_time > 0.0:
			var a := clampf(minf(_toast_time / 0.22, (2.4 - _toast_time) / 0.15), 0.0, 1.0)
			_message(_toast, a, 960.0, 828.0 if _crafted else 884.0)
		elif _hover_time >= 0.42 and not _tips.get(_hover, "").is_empty():
			_message(str(_tips[_hover]), 1.0, _rect(_hover).get_center().x, 828.0 if _crafted else 884.0)


func _title_and_picker() -> void:
	var card := Rect2(36, 30, 306, 102)
	_box(card, CARD, 14, LINE, 8)
	var m := Vector2(61, 54)
	_canvas.draw_arc(m, 9.5, 0.55, 5.15, 20, INK, 1.8, true)
	_canvas.draw_arc(m + Vector2(3.5, -2.0), 8.2, 0.85, 4.75, 18, MUTED, 1.4, true)
	_ink(Rect2(78, 36, 114, 36), "牧月纸镇", 21, INK, _serif, HORIZONTAL_ALIGNMENT_LEFT)
	_line(Vector2(178, 46), Vector2(178, 62), LINE, 1.0)
	var bench_lbl: String = str(_data.get("bench_label", "折纸台"))
	_ink(Rect2(188, 36, 140, 36), bench_lbl, 15, MUTED, _body, HORIZONTAL_ALIGNMENT_LEFT)
	_line(Vector2(48, 78), Vector2(330, 78), LINE_SOFT, 1.0)

	var meta := _prop_info()
	if _hover == "picker" or _menu_open:
		_box(GUIDE_RECT.grow(-4), CARD_SOFT, 10)
	_box(Rect2(50, 96, 18, 18), meta.swatch, 4, meta.swatch_dark)
	_ink(Rect2(75, 80, 72, 50), str(meta.name) + "折谱", 15, meta.ink, _body, HORIZONTAL_ALIGNMENT_LEFT)
	_line(Vector2(150, 96), Vector2(150, 114), LINE, 1.0)
	var g := int(_data.get("guide", -1))
	var title: String = str(_catalog[g].name) if g >= 0 and g < _catalog.size() else "自由折纸"
	_ink(Rect2(160, 80, 144, 50), title, 18, INK, _serif, HORIZONTAL_ALIGNMENT_LEFT)
	var d := -1.0 if _menu_open else 1.0
	_path(Vector2(318, 105), [Vector2(-5, -2.5 * d), Vector2(0, 2.5 * d), Vector2(5, -2.5 * d)], MUTED, 1.8)


func _menu() -> void:
	var rect := _menu_rect()
	var meta := _prop_info()
	_box(rect, CARD, 14, LINE, 10)
	_box(Rect2(rect.position.x + 12, rect.position.y + 10, 10, 22), meta.swatch, 3, meta.swatch_dark)
	_ink(Rect2(rect.position.x + 28, rect.position.y + 8, 260, 28),
		"%s可用折谱 · %s" % [meta.name, meta.domain], 14, meta.ink, _body, HORIZONTAL_ALIGNMENT_LEFT)
	_line(Vector2(rect.position.x + 12, rect.position.y + 40),
		Vector2(rect.end.x - 12, rect.position.y + 40), LINE_SOFT, 1.0)

	var allowed := visible_guide_ids()
	for idx: int in allowed:
		var id := "guide:%d" % idx
		var r := _rect(id)
		var selected: bool = int(_data.get("guide", -1)) == idx
		if selected:
			_box(r, meta.soft, 9, meta.swatch_dark)
			_box(Rect2(r.position.x + 4, r.position.y + 9, 3.5, r.size.y - 18), meta.ink, 2)
		elif _hover == id:
			_box(r, CARD_SOFT, 9)
		var label: String = ("自由折纸 · " + str(meta.name)) if idx == -1 else str(_catalog[idx].name)
		_ink(Rect2(r.position.x + 16, r.position.y, 152, r.size.y), label, 17,
			meta.ink if selected else INK, _serif if selected else _body, HORIZONTAL_ALIGNMENT_LEFT)
		if idx >= 0:
			var entry: Dictionary = _catalog[idx]
			var role: String = str(entry.get("role", ""))
			var steps_note := "%d步" % entry.steps.size()
			var pill := Rect2(r.end.x - 114, r.position.y + 10, 68, 24)
			_box(pill, CARD_SOLID if selected else CARD_SOFT, 6, LINE_SOFT)
			_ink(pill, role, 12, meta.ink if selected else MUTED, _body)
			_ink(Rect2(r.end.x - 44, r.position.y, 36, r.size.y), steps_note, 13, MUTED)

	var mat: String = str(_data.get("material", "fire"))
	var locked_props: Array = _data.get("locked_properties", [])
	if mat in locked_props:
		var tip_y := rect.end.y - 44.0
		_box(Rect2(rect.position.x + 12, tip_y, rect.size.x - 24, 34), CARD_SOFT, 8, LINE_SOFT)
		var note := "在矮屋木桌找纸蛙说明书" if mat == "sound" else ("寻获《溪叶说明书》解锁绿叶折谱" if mat == "wood" else "寻获《暖焰说明书》解锁火纸折谱")
		_ink(Rect2(rect.position.x + 18, tip_y, rect.size.x - 36, 34), note, 13, MUTED, _body)


func _instruction() -> void:
	var text: String = str(_data.get("instruction", ""))
	var g := int(_data.get("guide", -1))
	var idx := int(_data.get("step", 0))
	var guided: bool = g >= 0 and g < _catalog.size() and idx < _catalog[g].steps.size()
	if not guided and text.is_empty():
		return
	var prefix := ""
	if guided:
		prefix = "%d / %d" % [idx + 1, _catalog[g].steps.size()]
		if text.begins_with("第") and text.contains("步"):
			text = text.substr(text.find("步") + 1).strip_edges().trim_prefix("·").strip_edges()
		if text.is_empty():
			text = str(_catalog[g].steps[idx].text)
	var text_w := _body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var width := clampf(text_w + (116.0 if guided else 56.0), 220.0, 920.0)
	var r := Rect2(roundf(960.0 - width * 0.5), 34, width, 48)
	_box(r, CARD, 24, LINE, 7)
	var x := r.position.x + 20.0
	if guided:
		var meta := _prop_info()
		var badge := Rect2(x, r.position.y + 9, 62, 30)
		_box(badge, meta.soft, 15, meta.swatch_dark)
		_ink(badge, prefix, 14, meta.ink, _keys)
		x += 74.0
	_ink(Rect2(x, r.position.y, r.end.x - x - 20.0, r.size.y), text, 18, INK, _body)


func _property_card() -> void:
	var meta := _prop_info()
	var stats: Dictionary = _data.get("stats", {})
	var live: Dictionary = _data.get("live_soul", {})
	var expanded: bool = bool(_data.get("badge", true))
	var panel := SEAL_RECT if expanded else Rect2(SEAL_RECT.position, Vector2(SEAL_RECT.size.x, 60))
	_box(panel, CARD, 14, LINE, 8)

	var sw := Rect2(panel.position.x + 14, panel.position.y + 14, 32, 32)
	_box(sw, meta.swatch, 8, meta.swatch_dark)
	_ink(sw, str(meta.name).left(1), 16, Color("#fffdf8"), _serif)
	_ink(Rect2(panel.position.x + 56, panel.position.y + 10, 196, 24),
		"%s · %s" % [meta.full_name, meta.name], 16, meta.ink, _serif, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(panel.position.x + 56, panel.position.y + 33, 196, 20),
		str(meta.domain), 12, MUTED, _body, HORIZONTAL_ALIGNMENT_LEFT)
	var d := -1.0 if expanded else 1.0
	_path(Vector2(panel.end.x - 20, panel.position.y + 30),
		[Vector2(-4.5, -2.5 * d), Vector2(0, 2.5 * d), Vector2(4.5, -2.5 * d)], MUTED, 1.7)
	if not expanded:
		return

	_line(Vector2(panel.position.x + 14, panel.position.y + 60),
		Vector2(panel.end.x - 14, panel.position.y + 60), LINE_SOFT, 1.0)

	var form_name: String = str(live.get("name", stats.get("predicted_form", "未折素纸")))
	var tier: String = str(stats.get("craft_tier", "clean"))
	var tier_label := "金线 ×1.45" if tier == "artisan" else ("随性 ×0.72" if tier == "quirky" else "良品 ×1.0")
	_ink(Rect2(panel.position.x + 16, panel.position.y + 68, 152, 28),
		form_name, 19, INK, _serif, HORIZONTAL_ALIGNMENT_LEFT)
	if _crafted:
		var tpill := Rect2(panel.end.x - 102, panel.position.y + 70, 88, 24)
		_box(tpill, ACCENT_BG if tier == "artisan" else CARD_SOFT, 6,
			ACCENT if tier == "artisan" else LINE)
		_ink(tpill, tier_label, 12, ACCENT if tier == "artisan" else MUTED, _keys)

	var func_rect := Rect2(panel.position.x + 14, panel.position.y + 102, panel.size.x - 28, 38)
	_box(func_rect, meta.soft, 9, meta.swatch_dark)
	_ink(func_rect.grow(-6), _world_function_summary(live, stats), 14, meta.ink, _serif)

	_line(Vector2(panel.position.x + 14, panel.position.y + 150),
		Vector2(panel.end.x - 14, panel.position.y + 150), LINE_SOFT, 1.0)

	for i in TRAITS.size():
		var tr: Array = TRAITS[i]
		var val := clampf(float(stats.get(tr[0], 0.0)), 0.0, 1.0)
		var y := panel.position.y + 168.0 + float(i) * 28.0
		_ink(Rect2(panel.position.x + 16, y - 10, 44, 22), str(tr[1]), 14, INK, _body, HORIZONTAL_ALIGNMENT_LEFT)
		var track := Rect2(panel.position.x + 64, y - 2, 166, 6)
		_box(track, CARD_SOFT, 3)
		if val > 0.005:
			var fw := maxf(5.0, roundf(track.size.x * val))
			_box(Rect2(track.position, Vector2(fw, track.size.y)), tr[2], 3)
		_ink(Rect2(panel.end.x - 54, y - 10, 40, 22), "%d%%" % roundi(val * 100.0), 12, MUTED, _keys, HORIZONTAL_ALIGNMENT_RIGHT)

	_line(Vector2(panel.position.x + 14, panel.position.y + 308),
		Vector2(panel.end.x - 14, panel.position.y + 308), LINE_SOFT, 1.0)
	var bonus_tip := "精工金线达成 · 照明/航速强化 ×1.45" if (tier == "artisan" and _crafted) else "亲手精折精准对称 → 升「金线 ×1.45」"
	_ink(Rect2(panel.position.x + 14, panel.position.y + 314, panel.size.x - 28, 34),
		bonus_tip, 12, ACCENT if (tier == "artisan" and _crafted) else MUTED, _body)


func _wake_cta_pill() -> void:
	var r := WAKE_CTA
	var complete := bool(_data.get("guide_complete", false))
	var stats: Dictionary = _data.get("stats", {})
	var live: Dictionary = _data.get("live_soul", {})
	var folds := int(stats.get("fold_count", 0))
	var cuts := int(stats.get("cut_count", 0))
	var form_name: String = str(live.get("name", "当前折纸"))
	var g := int(_data.get("guide", -1))
	if complete and g >= 0 and g < _catalog.size():
		form_name = str(_catalog[g].name)

	var label := ""
	if complete:
		label = "「%s」已折成  ·  按 Space 吹气带回手中" % form_name
	else:
		var steps_done := maxi(1, folds + cuts)
		label = "已折 %d 步（%s）  ·  先按左上折谱完成三折，再吹气" % [steps_done, form_name]

	var pulse := 0.5 + 0.5 * sin(_pulse_time * 3.0)
	var hovered := _hover == "awaken_cta"
	if complete:
		var fill := WAKE_HOVER if hovered else WAKE_FILL.lerp(Color("#f4cf8e"), pulse * 0.45)
		_box(r, fill, 24, Color("#c2853d"), 9, 2)
		_ink(r.grow(-12), label, 17, WAKE_INK, _serif)
	else:
		var fill := CARD_SOFT if hovered else CARD
		_box(r, fill, 24, ACCENT if hovered else Color("#d2b895"), 7, 1)
		_canvas.draw_circle(Vector2(r.position.x + 22, r.get_center().y), 4.5 + 1.0 * pulse, ACCENT, true, -1.0, true)
		_ink(Rect2(r.position.x + 34, r.position.y, r.size.x - 46, r.size.y), label, 15, INK, _body)


func _dock() -> void:
	_box(DOCK, CARD, 18, LINE, 10)
	_line(Vector2(DOCK.position.x + 184.0, DOCK.position.y + 18), Vector2(DOCK.position.x + 184.0, DOCK.end.y - 18), LINE_SOFT, 1.2)
	_line(Vector2(DOCK.position.x + 606.0, DOCK.position.y + 18), Vector2(DOCK.position.x + 606.0, DOCK.end.y - 18), LINE_SOFT, 1.2)

	var stock: Dictionary = _data.get("paper_stock", {"fire": 0, "wood": 0, "sound": 0})
	var show_sound_pouch: bool = str(_data.get("material", "")) == "sound" or int(stock.get("sound", 0)) > 0
	if show_sound_pouch:
		_paper_pouch_tile(PAPER_DECK[0], int(stock.get("fire", 0)), "fire")
		_paper_pouch_tile(PAPER_DECK[1], int(stock.get("wood", 0)), "wood")
		_paper_pouch_tile(SOUND_DECK_ITEM, int(stock.get("sound", 0)), "sound")
	else:
		for i in PAPER_DECK.size():
			var item: Array = PAPER_DECK[i]
			_paper_pouch_tile(item, int(stock.get(item[0], 0)), item[0])

	if bool(_data.get("scissors_unlocked", false)):
		var rc := _rect("cut")
		var active_cut: bool = str(_data.get("tool", "fold")) == "cut"
		if active_cut:
			_box(rc, Color("#dff2eb"), 10, Color("#387d76"), 3, 2)
		elif _hover == "cut":
			_box(rc, CARD_SOFT, 10)
		var cc := Color("#204e4f") if active_cut else Color("#4a4552")
		_scissors_icon(rc.get_center() - Vector2(0, 17), cc)
		_ink(Rect2(rc.position.x, rc.position.y + 35, rc.size.x, 22), "纸剪", 14, cc, _serif if active_cut else _body)
		_ink(Rect2(rc.position.x, rc.position.y + 55, rc.size.x, 18), "2", 12, cc if active_cut else MUTED, _keys)

	for item: Array in HAND_TOOLS:
		var id: String = item[0]
		var r := _rect(id)
		var selected: bool = id == "mirror" and bool(_data.get("mirror", false))
		if selected:
			_box(r, ACCENT_BG, 10, ACCENT)
		elif _hover == id:
			_box(r, CARD_SOFT, 10)
		var col := ACCENT if selected else (INK if _hover == id else Color("#4a4552"))
		_tool_icon(id, r.get_center() - Vector2(0, 17), col)
		_ink(Rect2(r.position.x, r.position.y + 35, r.size.x, 22), item[1], 14, col, _serif if selected else _body)
		_ink(Rect2(r.position.x, r.position.y + 55, r.size.x, 18), item[2], 12, ACCENT if selected else MUTED, _keys)

	_wake_dock_button()


func _paper_pouch_tile(item: Array, count: int, rect_id := "") -> void:
	var id: String = item[0]
	var pm: Dictionary = PROP_META[id]
	var selected: bool = id == str(_data.get("material", "fire")) and bool(_data.get("has_active_sheet", true))
	var hovered: bool = _hover == (id if rect_id.is_empty() else rect_id)
	var r := _rect(id if rect_id.is_empty() else rect_id)
	if selected:
		count += 1 # The sheet on the desk is already reserved in paper_stock.
		r.position.y -= 3.0
		_box(r, pm.soft, 12, pm.swatch_dark, 4, 2)
	elif hovered:
		_box(r, CARD_SOFT, 12, LINE)
	else:
		_box(r, Color("#fbf9f5"), 12, LINE_SOFT)

	var c := r.get_center()
	if id == "sound":
		# Crisp origami chime-bell emblem for Sound Paper
		_canvas.draw_circle(Vector2(c.x, r.position.y + 26), 13.0, pm.swatch, true, -1.0, true)
		_canvas.draw_arc(Vector2(c.x, r.position.y + 26), 16.5, 0.0, TAU, 24, pm.swatch_dark, 1.5, true)
		_ink(Rect2(c.x - 14, r.position.y + 14, 28, 24), "墨", 15, Color("#fffdf8"), _serif)
	else:
		var tex: Texture2D = ICON_WATER if id == "wood" else ICON_FIRE
		var tint := Color.WHITE if (count > 0 or selected) else Color(0.55, 0.55, 0.58, 0.45)
		_canvas.draw_texture_rect(tex, Rect2(c.x - 18, r.position.y + 9, 36, 36), false, tint)
	_ink(Rect2(r.position.x, r.position.y + 47, r.size.x, 22), item[1], 15,
		pm.ink if selected else (INK if count > 0 else MUTED), _serif if selected else _body)

	var pill := Rect2(r.end.x - 27, r.position.y + 4, 23, 18)
	_box(pill, pm.soft if count > 0 else CARD_SOFT, 9, pm.swatch_dark if count > 0 else LINE)
	_ink(pill, str(count), 12, pm.ink if count > 0 else MUTED, _keys)


func _scissors_icon(p: Vector2, c: Color) -> void:
	_canvas.draw_circle(p + Vector2(-7, 7), 4.0, c, false, 1.7, true)
	_canvas.draw_circle(p + Vector2(7, 7), 4.0, c, false, 1.7, true)
	_line(p + Vector2(-4, 4), p + Vector2(8, -10), c, 1.8)
	_line(p + Vector2(4, 4), p + Vector2(-8, -10), c, 1.8)


func _tool_icon(id: String, p: Vector2, c: Color) -> void:
	match id:
		"mirror":
			_line(p + Vector2(0, -11), p + Vector2(0, 11), Color(c, 0.55), 1.3)
			for s in [-1, 1]:
				_path(p, [Vector2(s * 4, -8), Vector2(s * 12, -2), Vector2(s * 12, 8), Vector2(s * 4, 4), Vector2(s * 4, -8)], c, 1.7)
		"flip":
			_path(p, [Vector2(-9, -3), Vector2(6, -6), Vector2(9, 8), Vector2(-6, 10), Vector2(-9, -3)], c, 1.6)
			_canvas.draw_arc(p + Vector2(0, 1), 12, -2.55, -0.55, 18, c, 1.7, true)
			_path(p, [Vector2(6, -6), Vector2(11, -5), Vector2(11, -10)], c, 1.7)
		"undo":
			_canvas.draw_arc(p + Vector2(1, 1), 9.5, -2.75, 2.2, 22, c, 2.0, true)
			_path(p, [Vector2(-9, -9), Vector2(-8.5, -1.5), Vector2(-1, -3)], c, 2.0)
		"unfold":
			_path(p, [Vector2(-12, -5), Vector2(-4, -9), Vector2(4, -5), Vector2(12, -9),
				Vector2(12, 5), Vector2(4, 9), Vector2(-4, 5), Vector2(-12, 9), Vector2(-12, -5)], c, 1.6)


func _wake_dock_button() -> void:
	var r := BREATH
	var pulse := (0.5 + 0.5 * sin(_pulse_time * 3.0)) if _crafted else 0.0
	if _hover == "awaken":
		r.position.y -= 2.0
	var fill := WAKE_HOVER if _hover == "awaken" else WAKE_FILL.lerp(Color("#f3ce8e"), pulse * 0.48)
	var border := Color("#c6873f") if _crafted else Color("#cca062")
	_box(r, fill, 14, border, 6 if _crafted else 3, 2 if _crafted else 1)
	_ink(Rect2(r.position.x, r.position.y + 10, r.size.x, 30), "吹气鼓起 · 带回手中", 18, WAKE_INK, _serif)
	_ink(Rect2(r.position.x, r.position.y + 40, r.size.x, 22),
		"SPACE · 3D 成形" if _crafted else "SPACE · 折后鼓起", 13, Color("#6b441f"), _body)


func _side_pills() -> void:
	var running:bool=_data.get("auto_fold",false)
	var hot:=_hover=="auto_fold" or running
	_box(AUTO_BTN, ACCENT_BG if hot else Color("fff4dc"),14,ACCENT,5,2 if hot else 1)
	_ink(Rect2(AUTO_BTN.position+Vector2(0,8),Vector2(150,31)),"自动折叠中" if running else "自动折",18,WAKE_INK,_serif)
	_ink(Rect2(AUTO_BTN.position+Vector2(0,39),Vector2(150,22)),"请稍候" if running else "A · 一键成形",13,ACCENT,_keys)
	var r_j := JOURNAL_BTN
	_box(r_j, CARD_SOFT if _hover == "journal" else CARD, 14, ACCENT if _hover == "journal" else LINE, 7)
	_ink(Rect2(r_j.position.x + 10, r_j.position.y + 10, r_j.size.x - 20, 26), "折纸手账", 16, INK, _serif)
	_ink(Rect2(r_j.position.x + 10, r_j.position.y + 36, r_j.size.x - 20, 20), "TAB · 说明书", 12, MUTED, _keys)
	var r_e := EXIT_BTN
	_box(r_e, CARD_SOFT if _hover == "exit_bench" else CARD, 14, ACCENT if _hover == "exit_bench" else LINE, 7)
	_ink(Rect2(r_e.position.x + 10, r_e.position.y + 10, r_e.size.x - 20, 26), "收起台面", 16, INK, _serif)
	_ink(Rect2(r_e.position.x + 10, r_e.position.y + 36, r_e.size.x - 20, 20), "ESC · 返回场景", 12, MUTED, _keys)


func _message(message: String, alpha: float, x := 960.0, y := 884.0) -> void:
	var width := clampf(_body.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 48.0, 160.0, 980.0)
	x = clampf(x, width * 0.5 + 24.0, 1896.0 - width * 0.5)
	var r := Rect2(roundf(x - width * 0.5), y + (1.0 - alpha) * 6.0, width, 42.0)
	_box(r, Color(CARD_SOLID, alpha * 0.96), 21, Color(LINE, alpha), 6)
	_ink(r.grow(-10), message, 16, Color(INK, alpha), _body)


func _stamp() -> void:
	var age := 2.1 - _stamp_time
	var alpha := clampf(minf(age / 0.14, _stamp_time / 0.36), 0.0, 1.0)
	var scale_factor := 1.0 + 0.14 * pow(maxf(0.0, 1.0 - age / 0.22), 2.0)
	_canvas.draw_set_transform(Vector2(960, 816), 0.0, Vector2.ONE * scale_factor)
	_box(Rect2(-188, -46, 376, 92), Color(CARD_SOLID, alpha * 0.98), 16, Color(LINE, alpha), 10)
	_ink(Rect2(-170, -34, 340, 38), _stamp_form, 26, Color(INK, alpha), _serif)
	_ink(Rect2(-170, 8, 340, 26), "%s · 吹气鼓起成形" % _stamp_tier, 16, Color(ACCENT, alpha), _body)
	_canvas.draw_set_transform(Vector2.ZERO)
