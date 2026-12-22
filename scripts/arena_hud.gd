extends Control
## Drawn in the same 1920 × 1080 design space as the bench. The album keeps
## mouse input modal, but only actual controls intercept it during a run.

signal command(id: String)

const INK := Color("#283f3f")
const NIGHT := Color("#152d30")
const TEAL := Color("#25645e")
const GOLD := Color("#e3bf7e")
const CREAM := Color("#fff1d1")
const WALNUT := Color("#77543a")
const BRICK := Color("#a8442e")
const BRASS := Color("#a0763c")
const PAPER := preload("res://assets/ui/card_journal.png")
const SEALS := [
	["初醒折灵", "第一次吹醒一件折纸作品", "moth", "#416e65"],
	["歪翼奇迹", "让一只「稚拙活物」飞出三米", "plane", "#536f87"],
	["极羽御风者", "点亮溪流尽头的灯塔", "tower", "#b0593b"],
	["双褶跃泉", "让高台上的金风铃响起来", "chime", "#79637b"],
	["纸镇军工学家", "用战车或纸炮轰开卡纸墙", "tank", "#9e5b41"],
	["工匠筑偶师", "用纸偶或纸箱压下黄铜机关", "robot", "#466d71"],
	["金线宗师", "折出一件「金线名物」并将它唤醒", "master", "#9a722d"],
]
const PRIZES := [
	Vector2(1090, 335), Vector2(1252, 335), Vector2(1414, 335), Vector2(1576, 335),
	Vector2(1171, 528), Vector2(1333, 528), Vector2(1495, 528),
]
const ACTIONS := {
	"SHOOT_PELLET": "发射纸炮", "PUSH_CARRY": "推一把", "LIGHT_AURA": "点亮光环",
	"CUT_DASH": "破风冲刺", "WATER_EXPAND": "鼓起船身", "WIND_BLOW": "唤起阵风",
}
const GIFTS := {
	"GLIDE": "乘风", "HOP": "二段跃", "TREAD_ROLL": "重炮", "BIPED_WALK": "强推",
	"FLOAT_SWIM": "逐浪", "HOVER_LIFT": "长明", "SPIN_WHIRL": "旋风", "STATIC_STRUCT": "坚壁",
}
const OBJECTIVES := {
	"lighthouse_lit": "灯塔已亮", "chime_rung": "风铃已响",
	"wall_breached": "纸墙已破", "switch_activated": "灯门已开",
}
const BUTTONS := {
	"action": [Rect2(544, 988, 228, 53), "Space / F", "绝活动作"],
	"relaunch": [Rect2(784, 988, 175, 53), "G", "再试一次"],
	"save": [Rect2(971, 988, 181, 53), "E", "收藏手账"],
	"codex": [Rect2(1164, 988, 152, 53), "Tab", "图鉴"],
	"recall": [Rect2(1328, 988, 204, 53), "R", "返回折纸桌"],
}
const DESK_VIEW := Rect2(1443, 984, 202, 56)
const DESK_TAB := Rect2(1657, 984, 174, 56)
const CLOSE_TAB := Rect2(1614, 98, 68, 126)
const PREV := Rect2(409, 859, 76, 50)
const NEXT := Rect2(654, 859, 76, 50)
const PAGE_SIZE := 4

var _serif := SystemFont.new()
var _body := SystemFont.new()
var _keys := SystemFont.new()
var _styles := {}
var _images := {}
var _hits := {}
var _mode := "desk"
var _overview := false
var _hover := ""
var _down := ""
var _soul := {}
var _stats := {}
var _distance := "0.00"
var _height := "0.00"
var _goals := {}
var _elapsed := 0.0
var _toast := ""
var _remaining := 0.0
var _open := false
var _entries: Array = []
var _achievements := {}
var _page := 0

func setup() -> void:
	name = "折灵手账"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_serif.font_names = PackedStringArray(["Noto Serif SC", "STKaiti", "KaiTi", "SimSun"])
	_serif.font_weight = 700
	_body.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans SC"])
	_body.font_weight = 500
	_keys.font_names = PackedStringArray(["Georgia", "Noto Serif", "Times New Roman"])
	_keys.font_weight = 700
	for label in ["moth", "mini_boat", "lamp", "book", "leaf"]:
		_images[label] = load("res://assets/ui/icon_%s.png" % label)
	for key: String in BUTTONS:
		_hotspot(key, BUTTONS[key][0])
	_hotspot("desk_tab", DESK_TAB)
	_hotspot("overview", DESK_VIEW)
	_hotspot("close", CLOSE_TAB)
	_hotspot("prev", PREV)
	_hotspot("next", NEXT)
	for i in PAGE_SIZE:
		_hotspot("row:%d" % i, _restore_box(i))
	for i in SEALS.size():
		_hotspot("prize:%d" % i, Rect2(PRIZES[i] - Vector2(77, 69), Vector2(154, 188)))
	_sync()

func mode(value: String) -> void:
	_mode = value
	_elapsed = 0.0
	_remaining = 0.0
	_sync()

func set_overview(active: bool) -> void:
	_overview = active
	queue_redraw()

func show_soul(soul: Dictionary, stats: Dictionary) -> void:
	_soul = soul.duplicate(true)
	_stats = stats.duplicate(true)
	_distance = "0.00"
	_height = "0.00"
	_goals.clear()
	queue_redraw()

func update_run(distance_m: float, height_m: float, objectives: Dictionary) -> void:
	var dist := "%.2f" % distance_m
	var high := "%.2f" % maxf(height_m, 0.0)
	if _goals == objectives and _distance == dist and _height == high:
		return
	_distance = dist
	_height = high
	_goals = objectives.duplicate()
	if _mode == "play" and not _open:
		queue_redraw()

func drawer(open: bool, entries: Array, achievements: Dictionary) -> void:
	if open and not _open:
		_page = 0
	_open = open
	_entries = entries.slice(0, 8)
	_achievements = achievements.duplicate()
	_page = mini(_page, _last_page())
	_sync()

func notify_player(message: String) -> void:
	_toast = message
	_remaining = 2.4
	queue_redraw()

func _hotspot(id: String, box: Rect2) -> void:
	var item := Control.new()
	item.name = id.replace(":", "_")
	item.position = box.position
	item.size = box.size
	item.mouse_filter = Control.MOUSE_FILTER_STOP
	item.mouse_default_cursor_shape = Control.CURSOR_HELP if id.begins_with("prize:") else Control.CURSOR_POINTING_HAND
	item.mouse_entered.connect(_enter.bind(id))
	item.mouse_exited.connect(_exit.bind(id))
	item.gui_input.connect(_on_button.bind(id))
	add_child(item)
	_hits[id] = item

func _sync() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if _open else Control.MOUSE_FILTER_IGNORE
	_hover = ""
	_down = ""
	for id: String in _hits:
		var show_item := false
		if _open:
			match id:
				"close": show_item = true
				"prev": show_item = _page > 0
				"next": show_item = _page < _last_page()
				_:
					show_item = id.begins_with("prize:") or (id.begins_with("row:") and
						_page * PAGE_SIZE + int(id.get_slice(":", 1)) < _entries.size())
		elif _mode == "desk":
			show_item = id in ["desk_tab","overview"]
		elif _mode == "play":
			show_item = BUTTONS.has(id)
		_hits[id].visible = show_item
	queue_redraw()

func _enter(id: String) -> void:
	_hover = id
	queue_redraw()

func _exit(id: String) -> void:
	if _hover == id:
		_hover = ""
		queue_redraw()

func _last_page() -> int:
	return maxi(0, ceili(float(_entries.size()) / PAGE_SIZE) - 1)

func _change_page(step: int) -> void:
	var target := clampi(_page + step, 0, _last_page())
	if target == _page:
		return
	_page = target
	_sync()
	command.emit("page_flip")

func _gui_input(event: InputEvent) -> void:
	if _open and event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_change_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT and not Rect2(184, 95, 1552, 890).has_point(event.position):
			accept_event()
			command.emit("codex")

func _on_button(event: InputEvent, id: String) -> void:
	if event is not InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if id.begins_with("prize:"):
		return
	accept_event()
	if event.pressed:
		_down = id
		if id=="action":
			command.emit(id)
		queue_redraw()
		return
	var pressed: bool = _down == id and Rect2(Vector2.ZERO, _hits[id].size).has_point(event.position)
	_down = ""
	queue_redraw()
	if not pressed or id=="action":
		return
	match id:
		"next": _change_page(1)
		"prev": _change_page(-1)
		"desk_tab", "close": command.emit("codex")
		_:
			if id.begins_with("row:"):
				command.emit("restore:%d" % (_page * PAGE_SIZE + int(id.get_slice(":", 1))))
			else:
				command.emit(id)

func _process(delta: float) -> void:
	_elapsed += delta
	if _open:
		return
	var fading := _remaining > 0.0
	_remaining = maxf(0.0, _remaining - delta)
	if _mode == "breath" or fading:
		queue_redraw()

func _draw() -> void:
	if _open:
		_album()
		return
	match _mode:
		"desk": _desk_tab()
		"breath": _ceremony()
		"play":
			_banner()
			_controls()
	if _remaining > 0:
		_message()

func _box(rect: Rect2, fill: Color, radius := 6, line := Color.TRANSPARENT, shadow := 0) -> void:
	var key := "%s/%s/%d/%d" % [fill.to_html(), line.to_html(), radius, shadow]
	if not _styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.corner_detail = 8
		if line.a > 0:
			style.set_border_width_all(1)
			style.border_color = line
		if shadow > 0:
			style.shadow_color = Color("#0815179e")
			style.shadow_offset = Vector2(0, shadow * .36)
			style.shadow_size = shadow
		_styles[key] = style
	draw_style_box(_styles[key], rect)

func _ink(box: Rect2, label: String, pixels: int, color: Color, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if label.is_empty():
		return
	if font == null:
		font = _body
	var sz := pixels
	while sz > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > box.size.x:
		sz -= 1
	var y := box.get_center().y + (font.get_ascent(sz) - font.get_descent(sz)) * .5
	draw_string(font, Vector2(box.position.x, y).round(), label, align, box.size.x, sz, color)

func _line(a: Vector2, b: Vector2, tint: Color, w := 1.5) -> void:
	draw_line(a, b, tint, w, true)

func _circle(p: Vector2, radius: float, tint: Color, w := -1.0) -> void:
	draw_circle(p, radius, tint, w < 0, w, true)

func _star(p: Vector2, r: float, c: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(p + Vector2.UP.rotated(PI * i / 4.0) * r * (1.0 if i%2 == 0 else .31))
	draw_colored_polygon(points, c)

func _fold(coords: Array, color: Color) -> void:
	var poly := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		poly.append(Vector2(coords[i], coords[i+1]))
	draw_colored_polygon(poly, color)

func _icon(id: String, center: Vector2, side: float, tint := Color.WHITE) -> void:
	draw_texture_rect(_images[id], Rect2(center - Vector2.ONE*side*.5, Vector2.ONE*side), false, tint)

func _paper(r: Rect2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(PAPER, r, Rect2(59, 58, 111, 145), tint)

func _key(x: float, y: float, label: String, color: Color, letter: Color) -> void:
	var width := maxf(32, _keys.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x+16)
	var r := Rect2(x, y-15, width, 30)
	_box(r, color, 6, Color(letter, .44))
	_ink(r, label, 18, letter, _keys)

func _desk_tab() -> void:
	var r := DESK_VIEW
	if _down=="overview":
		r.position.y += 2
	_box(r, Color("#ffdfa1") if _hover=="overview" else Color("#f7e7c4"), 13, BRASS, 6)
	_paper(r.grow(-4),Color("#fff3d8a0"))
	_box(r.grow(-5), Color.TRANSPARENT, 9, Color(BRASS,.58))
	var base := r.position
	# Two folded ridges and a little crescent echo the view across the creek.
	var p := base+Vector2(14,36)
	_fold([p.x,p.y,p.x+12,p.y-18,p.x+25,p.y],TEAL)
	_fold([p.x+12,p.y-18,p.x+25,p.y,p.x+16,p.y],NIGHT)
	_fold([p.x+16,p.y,p.x+26,p.y-13,p.x+34,p.y],Color("#81997e"))
	_circle(p+Vector2(23,-19),4.2,BRICK)
	_ink(Rect2(base+Vector2(50,0),Vector2(96,56)), "返回纸桌" if _overview and _hover=="overview" else "俯瞰纸谷", 21, INK, _serif)
	_key(base.x+154,base.y+28,"V",BRICK if _overview else TEAL,CREAM)
	_box(DESK_TAB, TEAL if _hover == "desk_tab" else Color("#142b2df2"), 13, GOLD, 6)
	_box(DESK_TAB.grow(-5), Color.TRANSPARENT, 9, Color(GOLD,.37))
	var tab := DESK_TAB.position
	_icon("book", tab + Vector2(30,28), 37)
	_ink(Rect2(tab + Vector2(52,0),Vector2(52,56)), "手账", 21, CREAM, _serif)
	_key(tab.x+110,tab.y+28,"Tab",Color(NIGHT,.85),GOLD)

func _ceremony() -> void:
	var box := Rect2(812, 129, 296, 54)
	_box(box, Color("#172e30ed"), 26, GOLD, 6)
	_ink(Rect2(858,130,204,45), "纸 灵 正 在 苏 醒", 21, CREAM, _serif)
	for side in [-1,1]:
		_star(Vector2(960+side*117,155),7.0 + 3*sin(_elapsed*6.0),GOLD)
	var progress := smoothstep(0.0, 1.6, _elapsed)
	_line(Vector2(880,176),Vector2(1040,176),Color(GOLD,.25),2)
	_line(Vector2(880,176),Vector2(880+160*progress,176),GOLD,2)
	_circle(Vector2(880+160*progress,176),2.5,CREAM)

func _tier_color(tier: String) -> Color:
	return {"金线名物": Color("#98601d"), "实用良品": TEAL, "待折原纸": TEAL}.get(tier, BRICK)

func _tier_tag(r: Rect2, tier: String, on_dark := false) -> void:
	var ink := _tier_color(tier)
	if on_dark:
		var accent: Color = {"金线名物": Color("#f1c978"),"实用良品": Color("#acdcca")}.get(tier, Color("#f4b394"))
		_box(r, Color(accent,.08),5,accent)
		_ink(r.grow(-3),tier,17,accent,_serif)
	else:
		_box(r, Color(ink,.07),4,Color(ink,.78))
		_ink(r.grow(-3),tier,17,ink,_serif)

func _banner() -> void:
	var card := Rect2(625, 24, 670, 100)
	_box(card, Color("#152e30f5"), 20, Color("#d9b775"), 9)
	_box(card.grow(-5), Color.TRANSPARENT, 15, Color(GOLD,.36))
	_circle(Vector2(686,74),35,Color("#0e2326"))
	_circle(Vector2(686,74),35,GOLD,1.3)
	_circle(Vector2(686,74),31,Color(GOLD,.42),1.0)
	_emblem(_soul.get("archetype","creature"), Vector2(686,74),.76)
	_ink(Rect2(740,34,221,44), _soul.get("name","纸灵"), 32, CREAM, _serif,HORIZONTAL_ALIGNMENT_LEFT)
	_tier_tag(Rect2(964,43,87,29),_stats.get("tier_name","实用良品"),true)
	var tier: String = _stats.get("craft_tier","clean")
	var badge: String = "灵巧  ×1.0"
	if tier == "artisan":
		badge = "%s  ×1.45" % GIFTS.get(_soul.get("locomotion",""),"金线")
	elif tier == "quirky":
		badge = "摇摆  ×0.72"
	_ink(Rect2(1058,39,115,36), badge,16,GOLD)
	_line(Vector2(1179,47),Vector2(1179,67), Color(GOLD,.47),1.0)
	var source := "AI 编译" if _soul.get("ai_used",false) else "本地编译"
	_ink(Rect2(1185,39,85,36), source,15,Color("#c7d1bc"))
	_ink(Rect2(740,77,533,33), _soul.get("commentary",""),20,Color("#f0e7d5"),_body,HORIZONTAL_ALIGNMENT_LEFT)
	var active := 0
	var last := ""
	for id: String in OBJECTIVES:
		if _goals.get(id,false):
			active += 1
			last = OBJECTIVES[id]
	var objective := "目标  %d / 4" % active
	if active==1:
		objective = last
	var values := ["距离  %s m" % _distance, "高度  %s m" % _height, objective]
	for i in values.size():
		var p := Rect2(742+148*i,133,140,37)
		var won := active>0 and i==2
		_box(p, Color("#81512bee") if won else Color("#13292cdd"),18,Color(GOLD,.86 if won else .49))
		var tint := CREAM if won else Color("#ffedcb")
		if i==2:
			_star(p.position+Vector2(21,18.5),6.0,GOLD)
			_ink(p.grow_individual(-19,0,-7,0),values[i],17,tint)
		else:
			_ink(p.grow(-3),values[i],17,tint)

func _controls() -> void:
	var dock := Rect2(372,973,1176,83)
	_box(dock, Color("#152c2ff5"),18,Color("#cba365"),10)
	_box(dock.grow(-5), Color.TRANSPARENT,13,Color(GOLD,.32))
	_key(393,1014,"WASD",NIGHT,GOLD)
	_ink(Rect2(474,988,60,53),"操控",21,CREAM,_serif)
	for id: String in BUTTONS:
		var spec: Array = BUTTONS[id]
		var r: Rect2 = spec[0]
		var hi := _hover == id
		if _down == id:
			r.position.y += 2
		var fill := Color("#fae9c4") if id!="action" else Color("#ffcb78")
		_box(r,fill if not hi else Color("#ffdf90"),9,Color("#bc985d"))
		_paper(r.grow(-3),Color("#fff4cbab") if id!="action" else Color("#f7c36d75"))
		_box(r.grow(-4), Color.TRANSPARENT,6,Color("#895b385e"))
		if hi:
			_box(r.grow(-2),Color("#fff4c146"),7,CREAM)
		var x := r.position.x
		var offset := 78 if id=="codex" else 55
		var label: String = spec[2]
		if id=="action":
			offset = 112
			label = "蓄力跃起" if _soul.get("locomotion","")=="HOP" else ACTIONS.get(_soul.get("action",""),label)
			if _soul.get("locomotion","")=="GLIDE":
				label = "振翼发射" if _soul.action=="SHOOT_PELLET" else "振翼乘风"
		_key(x+13,r.get_center().y,spec[1],TEAL if id!="action" else BRICK,CREAM)
		_ink(Rect2(x+offset,r.position.y,r.size.x-offset-13,r.size.y),label,21,INK,_serif)
	if _hover == "action" or _hover == "recall":
		var tip := "鼠标左键也能使出绝活" if _hover=="action" else "也可按 Esc 回到工作台"
		if _hover=="action" and _soul.locomotion=="GLIDE":
			tip = "W / S 升降  ·  A / D 转弯  ·  左键振翼"
		elif _hover=="action" and _soul.locomotion=="HOP":
			tip = "轻按跃起，长按蓄力，松开起跳"
		var r := Rect2(BUTTONS[_hover][0].get_center().x-168,920,336,42)
		_box(r,NIGHT,19,GOLD)
		_ink(r,tip,17,CREAM)

func _message() -> void:
	var width := clampf(_body.get_string_size(_toast,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+82,210,1068)
	var r := Rect2(roundf(960-width/2),840+(1-smoothstep(0,.26,_remaining))*8.0,width,54)
	var alpha := smoothstep(0,.26,_remaining)
	_box(r,Color(NIGHT,.96*alpha),25,Color(GOLD,alpha))
	_star(r.position+Vector2(24,27),6.0,Color(GOLD,alpha))
	_star(r.end-Vector2(24,27),6.0,Color(GOLD,alpha))
	_ink(r.grow(-9),_toast,20,Color(CREAM,alpha))


func _album() -> void:
	draw_rect(Rect2(0,0,1920,1080),Color("#071a25ac"))
	# A cloth cover, stepped page edges and a dark sewn gutter.
	var cover := Rect2(184,104,1552,868)
	_box(cover,Color("#2f5250"),26,Color("#d2ac6b"),25)
	_box(cover.grow(-8),Color.TRANSPARENT,20,Color(GOLD,.65))
	_box(cover.grow(-13),Color("#183733"),16,Color("#183231"))
	for i in range(4,-1,-1):
		var shade := Color("#dbc9a5") if i%2==0 else Color("#bca583")
		_box(Rect2(205,123+i*4,1509,813),shade,13,Color("#a48662"))
	for side in 2:
		var p := Rect2(211+749*side,122,749,810)
		_box(p,Color("#f8eacb"),11,Color("#bea47a"))
		_paper(p.grow(-3),Color("#fff7e8"))
		_box(p.grow(-18),Color.TRANSPARENT,7,Color("#96693d66"))
		for i in 41:
			var d := (1.0-float(i)/41.0)
			draw_rect(Rect2(958+side*2+(1 if side else -1)*i,125,2,804),Color(WALNUT,d*d*.16))
	_album_header()
	_collection()
	_trophies()
	for i in 7:
		var y := 209+i*105
		for side in [-1,1]:
			var p := Vector2(960+side*26,y)
			_circle(p,7.5,Color("#a47b46"))
			_circle(p,5.5,Color("#493021"))
		draw_arc(Vector2(960,y+38),45.5,-2.18,-.96,28,Color("#5d3e29a2"),6,true)
		draw_arc(Vector2(960,y+36),45.5,-2.18,-.96,28,Color("#986436"),5.5,true)
		draw_arc(Vector2(960,y+35),45.5,-2.18,-.96,28,Color("#eed499"),2.4,true)

func _album_header() -> void:
	_icon("book",Vector2(291,192),70)
	_ink(Rect2(340,155,285,72),"手账收藏柜",41,INK,_serif,HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(708,165,173,54),"折灵   %d / 8" % _entries.size(),21,WALNUT,_serif,HORIZONTAL_ALIGNMENT_RIGHT)
	_star(Vector2(1057,193),17,BRASS)
	_star(Vector2(1075,178),6,BRASS)
	_ink(Rect2(1091,155,295,72),"工坊纪念章",39,INK,_serif,HORIZONTAL_ALIGNMENT_LEFT)
	var count := 0
	for entry in SEALS:
		if _achievements.get(entry[0],false):
			count += 1
	_ink(Rect2(1404,165,172,54),"已集齐   %d / 7" % count if count==7 else "已点亮   %d / 7" % count,
		21,WALNUT,_serif,HORIZONTAL_ALIGNMENT_RIGHT)
	for x in [259,1019]:
		_line(Vector2(x,236),Vector2(x+630,236),Color(BRASS,.65))
		_line(Vector2(x,241),Vector2(x+630,241),Color(BRASS,.25),1)
		_star(Vector2(x,236),5,BRASS)
		_star(Vector2(x+630,236),5,BRASS)
	# A folded bookmark doubles as the close button.
	_fold([1612,103,1689,103,1689,224,1653,205,1612,225],Color("#734a2e42"))
	_fold([1614,98,1682,98,1682,220,1648,202,1614,220],Color("#bf5b3d") if _hover=="close" else BRICK)
	_fold([1614,98,1620,98,1620,217,1614,220],Color("#872e22"))
	_fold([1676,98,1682,98,1682,220,1676,217],Color("#cf724e"))
	_key(1623,133,"Tab",Color("#87321f"),CREAM)
	_ink(Rect2(1615,155,66,36),"合上",20,CREAM,_serif)

func _restore_box(i: int) -> Rect2:
	return Rect2(728,264+i*148,154,41)

func _collection() -> void:
	if _entries.is_empty():
		_icon("moth",Vector2(578,451),210,Color("#ae8154ac"))
		_ink(Rect2(286,582,588,54),"第一页，等你来写",30,INK,_serif)
		_ink(Rect2(271,649,620,48),"在纸谷按 E，收藏你唤醒的第一只折灵。",20,WALNUT)
		return
	for i in PAGE_SIZE:
		var index := _page*PAGE_SIZE + i
		if index >= _entries.size():
			break
		var entry: Dictionary = _entries[index]
		var y := 254+i*148
		var id := "row:%d"%i
		var at := Vector2(306,y+66)
		var accent := _tier_color(entry.tier_name)
		_circle(at,44,Color(accent,.14))
		_circle(at,44,Color(accent,.57),1.1)
		_circle(at,39,Color(accent,.88))
		_emblem(entry.get("archetype","creature"),at,.92)
		_ink(Rect2(367,y+6,215,47),entry.name,29,INK,_serif,HORIZONTAL_ALIGNMENT_LEFT)
		_tier_tag(Rect2(596,y+16,91,29),entry.tier_name)
		var r := _restore_box(i)
		if _down==id:
			r.position.y += 2
		var hi := _hover==id
		_box(r,Color("#32796a") if hi else TEAL,8,Color("#19554c"))
		_box(r.grow(-4),Color.TRANSPARENT,5,Color(GOLD,.95 if hi else .53))
		_ink(r,"召回工作台",19,CREAM,_serif)
		_ink(Rect2(368,y+55,514,37), entry.commentary,19,Color("#484d43"),_body,HORIZONTAL_ALIGNMENT_LEFT)
		var goals: Array = entry.objectives
		var items := ["最远  %.2f m" % entry.best_distance,"最高  %.2f m" % entry.best_height,
			"目标  %d / 4" % goals.size()]
		for j in 3:
			var x := 368+j*181
			_ink(Rect2(x,y+95,152,36),items[j],17,WALNUT,_body,HORIZONTAL_ALIGNMENT_LEFT)
			if j<2:
				_star(Vector2(x+151,y+113),4.5,Color(BRASS,.7))
		draw_dashed_line(Vector2(258,y+141),Vector2(888,y+141),Color(BRASS,.44),1.0,5.0)
	if _last_page()==0:
		_star(Vector2(471,884),5,BRASS)
		_star(Vector2(667,884),5,BRASS)
	else:
		for id: String in ["prev","next"]:
			var r := PREV if id=="prev" else NEXT
			var active := _page>0 if id=="prev" else _page<_last_page()
			if active:
				_box(r.grow(-4),TEAL if _hover==id else Color(TEAL,.08),6,TEAL)
			var shade := CREAM if _hover==id else TEAL if active else Color(WALNUT,.32)
			var c := r.get_center()
			var s := 1 if id=="next" else -1
			_line(c+Vector2(-10*s,0),c+Vector2(10*s,0),shade,2)
			for side in [-1,1]:
				_line(c+Vector2(10*s,0),c+Vector2(1*s,side*7),shade,2)
	_ink(Rect2(489,859,161,50),"第 %d / %d 页" % [_page+1,_last_page()+1],20,WALNUT,_serif)

func _trophies() -> void:
	for i in SEALS.size():
		var seal: Array = SEALS[i]
		var center: Vector2 = PRIZES[i]
		var active: bool = _achievements.get(seal[0],false)
		var hover := _hover=="prize:%d"%i
		var c := Color(seal[3]) if active else Color("#a69c83")
		var rim := Color("#e2ba76") if active else Color("#c8b996")
		draw_set_transform(center)
		for signum in [-1,1]:
			var s: int = signum
			_fold([0,30,35*s,29,46*s,75,28*s,67,17*s,81],c.darkened(.12))
			_fold([18*s,40,32*s,38,43*s,72,28*s,65],c)
			_line(Vector2(23*s,46),Vector2(31*s,63),Color(rim,.7),1)
		draw_set_transform(Vector2.ZERO)
		_circle(center+Vector2(0,3),58,Color("#62442038"))
		if hover:
			_circle(center,65,Color(c,.58),2)
		_circle(center,58,c.darkened(.24))
		_circle(center,56,rim)
		_circle(center,52,c)
		_circle(center,47,Color(CREAM,.76),1.2)
		for k in 12:
			_circle(center+Vector2.UP.rotated(k*TAU/12)*54,1.3,Color(WALNUT,.76))
		if active:
			_emblem(seal[2],center,1.12)
			_star(center+Vector2(47,-34),10,Color("#ad7426"))
			_star(center+Vector2(47,-34),6.5,CREAM)
		else:
			# A punched brass lock leaves the title and condition discoverable.
			draw_arc(center-Vector2(0,6),13,PI,TAU,20,CREAM,4,true)
			_box(Rect2(center-Vector2(19,7),Vector2(38,29)),CREAM,5)
			_circle(center+Vector2(0,5),4,c)
			_line(center+Vector2(0,6),center+Vector2(0,13),c,3.0)
		_ink(Rect2(center.x-78,center.y+82,156,39),seal[0],21,INK if active else WALNUT,_serif)
	_landscape()
	if _hover.begins_with("prize:"):
		var item: Array = SEALS[int(_hover.get_slice(":",1))]
		var prefix := "已达成" if _achievements.get(item[0],false) else "待达成"
		var tip := "%s   ·   %s" % [prefix,item[1]]
		var width := _body.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+65
		var rect := Rect2(1334-width/2,656,width,48)
		_box(rect,NIGHT,22,GOLD,5)
		_ink(rect,tip,19,CREAM)


## Faceted stamp artwork shared by the wax seals and the travelling nameplate.
func _emblem(kind: String, at: Vector2, zoom: float) -> void:
	var pulp := Color("#ffeab9")
	var edge := Color("#fffae3")
	var foil := Color("#ecb460")
	var shadow := Color("#b47442")
	var fold := Color("#d7aa79")
	var dark := Color("#563935")
	draw_set_transform(at,0.,Vector2.ONE*zoom)
	match kind:
		"frog":
			var jade := Color("#b5d49d")
			var mint := Color("#e5edc0")
			var moss := Color("#78a287")
			for side in [-1,1]:
				_fold([side*10,7,side*33,1,side*27,16,side*12,21],moss)
				_fold([side*10,7,side*33,1,side*27,16],jade)
				_fold([side*15,15,side*30,23,side*9,25],mint)
				_fold([side*6,-14,side*16,-27,side*25,-22,side*25,-5],jade)
			_fold([-28,-8,-14,-18,14,-18,28,-8,19,5,-19,5],jade)
			_fold([-28,-8,0,-4,0,-18,-14,-18],mint)
			_fold([-20,1,0,5,20,1,10,19,-10,19],mint)
			_fold([0,5,20,1,10,19],jade)
			for side in [-1,1]:
				_circle(Vector2(side*17,-16),6.5,pulp)
				_circle(Vector2(side*17,-16),3.7,dark)
				_circle(Vector2(side*17+1,-17),1.2,edge)
				_line(Vector2(side*8,-3),Vector2(0,0),dark,1.7)
		"dragon":
			var vermilion := Color("#e44b2f")
			var amber := Color("#f38e33")
			# Far wing, curled tail and the pale reverse of the folded neck.
			_fold([-8,4,-11,-31,1,-18,6,2],amber)
			_fold([-11,-31,1,-18,6,2],pulp)
			_fold([-31,4,-19,17,-4,9,4,17,-19,23],foil)
			_fold([-31,4,-19,17,-19,23],vermilion)
			_fold([-19,23,-4,9,8,-13,13,3,6,15],pulp)
			_fold([-19,23,6,15,-2,23],amber)
			_fold([8,-13,13,3,6,15],edge)
			# Swept near wing with two pleats, then the pair of folded horns.
			_fold([-30,-15,-9,-9,4,9,-7,13,-22,6,-14,3],foil)
			_fold([-30,-15,-9,-9,4,9],edge)
			_fold([-30,-15,-14,3,4,9],amber)
			_fold([-22,6,-14,3,-7,13],pulp)
			_fold([4,-27,16,-13,10,-9],vermilion)
			_fold([4,-27,12,-14,10,-9],amber)
			_fold([-4,-20,12,-12,6,-4],vermilion)
			_fold([-4,-20,8,-11,6,-4],Color("#a33228"))
			_fold([3,-7,11,-15,16,-13,18,-9,23,-8,22,-4,14,-3],pulp)
			_fold([3,-7,14,-3,21,0,16,2,8,0],foil)
			_fold([3,-7,11,-15,16,-13,8,-9],edge)
			_circle(Vector2(13,-9),2.1,dark)
			_circle(Vector2(28,0),6,Color("#ff9e424d"))
			_fold([28,-6,32,0,28,6,24,0],amber)
			_fold([28,-5,30,0,28,4,25,0],edge)
		"plane","bird":
			_fold([-37,-6,36,-26,-10,7],pulp)
			_fold([-10,7,36,-26,-5,30],shadow)
			_fold([-6,10,36,-26,-5,30],foil)
			_fold([-6,10,36,-26,14,24],edge)
			_fold([-6,10,14,24,7,13],fold)
			_line(Vector2(-35,9),Vector2(-20,15),pulp,1.7)
			_line(Vector2(-27,23),Vector2(-16,25),foil,1.7)
		"tank":
			_fold([-34,6,-24,-4,20,-4,33,5,27,24,-25,24],foil)
			_fold([-34,6,33,5,27,24,-25,24],pulp)
			_fold([-27,9,26,8,22,20,-21,20],dark)
			for i in 4:
				_circle(Vector2(-17+11*i,14),4,foil)
				_circle(Vector2(-17+11*i,14),1.8,shadow)
			_fold([-30,2,-21,-8,23,-8,32,2],edge)
			_fold([-20,-8,-17,-20,5,-23,15,-8],pulp)
			_fold([-17,-20,5,-23,15,-8,-5,-8],foil)
			_fold([8,-18,34,-31,37,-24,11,-11],edge)
			_fold([9,-15,36,-27,37,-23,11,-10],fold)
			_star(Vector2(-10,-14),4,shadow)
		"robot":
			_line(Vector2(0,-22),Vector2(0,-32),foil,2.7)
			_star(Vector2(0,-32),5,edge)
			_fold([-23,-21,-13,-25,16,-25,23,-19,22,-1,14,4,-15,4,-23,-2],foil)
			_fold([-23,-21,23,-19,20,-2,-23,-2],edge)
			_box(Rect2(-16,-17,32,13),dark,5)
			for side in [-1,1]:
				_circle(Vector2(side*8,-10),3,CREAM)
				_fold([side*17,7,side*26,4,side*32,17,side*24,24],pulp)
				_fold([side*17,7,side*32,17,side*24,24],fold)
				_fold([side*5,22,side*14,22,side*20,33,side*5,33],edge)
			_fold([-15,6,15,6,13,25,-13,25],foil)
			_fold([-15,6,15,6,0,19],pulp)
			_star(Vector2(0,14),5,shadow)
		"tower":
			_fold([-18,28,-11,-9,10,-9,17,28],pulp)
			_fold([4,-9,10,-9,17,28,7,28],fold)
			_fold([-13,4,12,-4,14,6,-15,14],BRICK)
			_fold([-21,-11,20,-11,14,-6,-15,-6],foil)
			_fold([-10,-22,10,-22,10,-11,-10,-11],dark)
			_fold([-7,-20,6,-20,6,-12,-7,-12],edge)
			_fold([-17,-22,2,-34,16,-22],edge)
			_fold([2,-34,16,-22,6,-22],foil)
			_fold([10,-18,34,-26,34,-12,10,-15],Color("#ffe085cc"))
			_fold([-10,-18,-34,-26,-34,-12,-10,-15],Color("#ffe085cc"))
			_fold([-32,29,-17,23,0,27,14,22,31,29],edge)
		"chime":
			_line(Vector2(0,-35),Vector2(0,-22),edge,1.8)
			_fold([-28,2,-16,-19,0,-26,16,-19,28,2],foil)
			_fold([-28,2,-16,-19,-10,2],edge)
			_fold([-16,-19,0,-26,-10,2],pulp)
			_fold([-10,2,0,-26,7,2],edge)
			_fold([7,2,16,-19,28,2],shadow)
			_fold([-28,2,28,2,22,6,-19,6],fold)
			_circle(Vector2(0,8),5,pulp)
			_line(Vector2(0,11),Vector2(-1,19),edge,1.7)
			_fold([-8,16,5,17,12,35,-4,31],pulp)
			_fold([-8,16,12,35,-4,31],foil)
			_star(Vector2(-26,-19),6,CREAM)
			_star(Vector2(25,12),4.5,CREAM)
		"master":
			for i in 5:
				var center := Vector2.UP.rotated(TAU*i/5)
				var spike := center*36
				draw_colored_polygon(PackedVector2Array([Vector2.ZERO,center.rotated(-PI/5)*17,spike]),edge)
				draw_colored_polygon(PackedVector2Array([Vector2.ZERO,spike,center.rotated(PI/5)*17]),foil)
			_star(Vector2(-27,-22),6,pulp)
			_star(Vector2(29,20),5,pulp)
		_:
			var icon: String = {"boat":"mini_boat","lantern":"lamp","spinner":"leaf"}.get(kind,"moth")
			_icon(icon,Vector2.ZERO,78)
	draw_set_transform(Vector2.ZERO)

func _landscape() -> void:
	# A tiny pop-up landscape printed along the deckled lower edge.
	draw_set_transform(Vector2(1005,675))
	var pale := Color("#dfc396")
	_circle(Vector2(342,95),57,Color("#dfad5e79"))
	_circle(Vector2(342,95),66,Color("#bc8b427c"),1.0)
	for i in 22:
		var p := Vector2(342,95) + Vector2.UP.rotated(i*TAU/22.0)*72
		_line(p,p+(p-Vector2(342,95))*.06,Color("#b8823c90"),1.3)
	for p in [Vector2(151,84),Vector2(236,49),Vector2(408,33),Vector2(525,65),Vector2(571,101)]:
		_star(p,6,pale.darkened(.2))
		_star(p-Vector2(9,11),2.6,pale.darkened(.14))
	_fold([0,144,72,96,146,145,228,86,301,144,344,124,408,154,476,87,561,139,624,96,661,127,661,218,0,218],Color("#c5b8a8"))
	_fold([72,96,146,145,136,161],Color("#ae9d98"))
	_fold([228,86,301,144,279,158],Color("#aa9b9b"))
	_fold([476,87,561,139,509,173],Color("#9d9598"))
	_fold([624,96,634,159,661,127],Color("#a3979b"))
	_fold([0,131,103,164,205,126,346,162,450,134,582,158,661,116,661,219,0,219],Color("#8a9c90"))
	_fold([0,148,167,178,291,169,397,147,552,172,661,147,661,219,0,219],Color("#608383"))
	_fold([326,155,398,156,300,177,431,193,332,222,99,222,351,194,251,178],Color("#b3cac0"))
	_fold([326,155,398,156,325,160,251,178],Color("#dbd3ae"))
	_fold([250,178,353,194,98,222,230,221,385,193],Color("#d8d3ad"))
	_fold([0,166,101,178,190,196,60,218,0,218],Color("#466569"))
	_fold([661,169,531,185,395,222,661,222],Color("#405e65"))
	for p in [Vector3(45,190,.95),Vector3(103,192,1.42),Vector3(158,194,.75),Vector3(194,176,.65),
			Vector3(453,170,.68),Vector3(548,185,.92),Vector3(603,197,1.5),Vector3(639,205,.8)]:
		draw_set_transform(Vector2(1005+p.x,675+p.y),0,Vector2.ONE*p.z)
		_fold([-22,-9,3,-81,22,-10,0,-3],Color("#476668"))
		_fold([-22,-9,3,-81,0,-4],Color("#779387"))
		_fold([-14,-39,3,-81,16,-36,0,-30],Color("#62857b"))
		_fold([0,-30,3,-81,16,-36],Color("#37585c"))
		_line(Vector2(0,-7),Vector2(0,1),WALNUT,3.5)
	_emblem("tower",Vector2(1418,801),1.15)
	_icon("mini_boat",Vector2(1311,862),66,Color("#fff3bc"))
	for p in [Vector2(140,161),Vector2(263,200),Vector2(345,167),Vector2(413,206),Vector2(580,163)]:
		_star(Vector2(1005,675)+p,5,CREAM)

