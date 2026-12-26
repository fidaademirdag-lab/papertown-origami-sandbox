extends Control
## Three-Attribute HUD & Field Journal (Fire / Wood / Sound):
## Preserves authentic 2D transparent PNG folded-corner cotton paper card tags (`card_empty`,
## `card_fire`, `card_water`, `card_tool`, `card_journal`) while supporting the full 3-attribute
## origami system (Fire · 暖焰原纸 / Wood · 青溪阔叶木纸 / Sound · 残响声纸), 3-tab Journal,
## uniform-fontsize pixel-wrapped story dialogue, and Chapter 2 mystery clue tracking.

var host

const CARD := Color("#f7f4eef4")
const CARD_SOLID := Color("#f7f4ee")
const CARD_SOFT := Color("#ede8df")
const LINE := Color("#d7d0c4")
const LINE_SOFT := Color("#e4ddd2")
const INK := Color("#2e2a33")
const MUTED := Color("#6f6a76")
const ACCENT := Color("#b86636")
const ACCENT_BG := Color("#f5e3cc")
const TEAL := Color("204e4f")
const TEAL_LIGHT := Color("5fa89e")
const TEAL_SOFT := Color("e2f2ec")
const SOUND_INK := Color("#3c3562")
const SOUND_DARK := Color("#5d5488")
const SOUND_SWATCH := Color("#9a8fc4")
const SOUND_SOFT := Color("#ece8f8")
const RUST := Color("833f21")
const PARCH := Color("fff4df")
const JADE := Color("cfece2")
const LAVENDER := Color("e8e3f7")
const SHADOW := Color("#241f2c26")

const CARDS := [
	preload("res://assets/ui/card_fire.png"),
	preload("res://assets/ui/card_water.png"),
	preload("res://assets/ui/card_tool.png"),
	preload("res://assets/ui/card_journal.png"),
]
const EMPTY := preload("res://assets/ui/card_empty.png")
const ICONS := {
	"firepaper": preload("res://assets/ui/icon_firepaper.png"),
	"lamp": preload("res://assets/ui/icon_lamp.png"),
	"moth": preload("res://assets/ui/icon_moth.png"),
	"fire_swallow": preload("res://assets/ui/icon_moth.png"),
	"skylamp": preload("res://assets/ui/icon_skylamp.png"),
	"leaf": preload("res://assets/ui/icon_leaf.png"),
	"mini_boat": preload("res://assets/ui/icon_mini_boat.png"),
	"mini_pad": preload("res://assets/ui/icon_mini_pad.png"),
	"scissors": preload("res://assets/ui/icon_scissors.png"),
	"oar": preload("res://assets/ui/icon_oar.png"),
	"book": preload("res://assets/ui/icon_book.png"),
}

const PROP_META := [
	{
		"name": "火属性",
		"badge": "火",
		"tab": "火 之 页",
		"title": "暖焰原纸",
		"domain": "柔和暖光 · 热流升空",
		"swatch": Color("#eaa554"),
		"swatch_dark": Color("#c97c38"),
		"ink": Color("#833f21"),
		"soft": Color("#fff3dd"),
		"lore1": "凝结壁炉火簇的温热厚卡纸，泛着柔和明黄暖光，",
		"lore2": "可提灯驱散空白纸雾、放飞破藤火燕，或借热流升空唤月。",
		"hunt": "去一楼阁楼下的书房写字台找《暖焰折纸说明书》。",
	},
	{
		"name": "木属性",
		"badge": "木",
		"tab": "木 之 页",
		"title": "青溪阔叶木纸",
		"domain": "不发光 · 亲水浮行 · 轻木裁枝",
		"swatch": Color("#63b6a7"),
		"swatch_dark": Color("#387d76"),
		"ink": Color("#204e4f"),
		"soft": Color("#dff2eb"),
		"lore1": "浸润溪谷水汽的清透竹青木质纤维纸，质地柔韧不发光，",
		"lore2": "触水即舒展浮稳，可折乌篷小船、荷叶浮垫或锋利叶脉剪刀。",
		"hunt": "去河岸栈桥与阔叶树之间找《溪叶折纸说明书》。",
	},
	{
		"name": "声属性",
		"badge": "声",
		"tab": "声 之 页",
		"title": "残响声纸",
		"domain": "传递乐音 · 隔空共鸣",
		"swatch": Color("#9a8fc4"),
		"swatch_dark": Color("#5d5488"),
		"ink": Color("#3c3562"),
		"soft": Color("#ece8f8"),
		"lore1": "嵌着淡紫古铜音纹的轻薄棉纸，指尖轻拂便会泛起细碎铃音，",
		"lore2": "折成风铃、纸雀或声蛙后可荡开声波，与远处的金属铃牌隔空共鸣。",
		"hunt": "去山顶学堂教室的书车里找 Mark 藏起的纸折小提琴。",
	},
]

const KINDS := ["firepaper", "leaf", "sound_paper", "oar", "book"]
const FOLDS := [
	["lamp", "moth", "skylamp"],
	["mini_boat", "mini_pad", "scissors"],
	["sound_chime", "sound_bird", "sound_frog"],
]
const NAMES := [
	["手提六角纸灯笼", "暖光折纸灯蛾", "暖月孔明灯"],
	["折纸乌篷小船", "瓦楞荷叶浮垫", "锋利叶脉剪刀"],
	["共鸣纸风铃", "传声纸雀", "鸣铃声蛙"],
]
const ROLES := [
	["提灯照明", "暖光引路", "升空唤月"],
	["吸水渡溪", "六叶铺桥", "剪枝作桨"],
	["隔空共鸣", "远距传音", "跃起鸣钟"],
]
const USES := [
	[
		"提在手边驱散空白纸雾，亲手精折金线可扩大照亮范围。",
		"放飞轻盈暖光灯蛾，循着柔金微光出门寻找河岸石台。",
		"到河岸石台放飞升空，唤醒弯月与青溪对岸的山底纸镇。",
	],
	[
		"投入溪水膨胀为乌篷小船，配合树枝船桨划向对岸木码头。",
		"投入溪水舒展为瓦楞荷叶浮垫，铺齐 6 片可踏叶过河。",
		"解锁工坊纸张剪裁，并在阔叶树下剪下细树枝作船桨。",
	],
	[
		"摇响清脆声波与三钟架或小狗项圈名牌共振，唤醒隐藏机关与伙伴。",
		"沿折痕聚拢铃音乘风飞出，将温和回响传递到教室与林间深处。",
		"叠出双折弹力后腿，轻跃落地时激出一圈柔和的钟鸣涟漪。",
	],
]

var face := SystemFont.new()
var serif := SystemFont.new()
var keys := SystemFont.new()
var _styles: Dictionary = {}


func _ready() -> void:
	face.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans SC"])
	face.font_weight = 500
	serif.font_names = PackedStringArray(["Noto Serif SC", "Microsoft YaHei UI", "SimSun"])
	serif.font_weight = 700
	keys.font_names = PackedStringArray(["Segoe UI", "Microsoft YaHei UI", "Noto Sans"])
	keys.font_weight = 600
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _box(rect: Rect2, fill: Color, radius := 12, line := Color.TRANSPARENT, shadow := 0, line_w := 1) -> void:
	var key := "%s/%s/%d/%d/%d" % [fill.to_html(), line.to_html(), radius, shadow, line_w]
	if not _styles.has(key):
		var st := StyleBoxFlat.new()
		st.bg_color = fill
		st.set_corner_radius_all(radius)
		st.corner_detail = 8
		if line.a > 0.0:
			st.set_border_width_all(line_w)
			st.border_color = line
		if shadow > 0:
			st.shadow_color = SHADOW
			st.shadow_offset = Vector2(0, shadow * 0.35)
			st.shadow_size = shadow
		_styles[key] = st
	draw_style_box(_styles[key], rect)


func _ink(rect: Rect2, text: String, pixels: int, color: Color, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if text.is_empty():
		return
	if font == null:
		font = face
	var sz := pixels
	while sz > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > rect.size.x:
		sz -= 1
	var y := rect.get_center().y + (font.get_ascent(sz) - font.get_descent(sz)) * 0.5
	draw_string(font, Vector2(rect.position.x, y).round(), text, align, rect.size.x, sz, color)


func _txt(s: String, x: float, y: float, h: int, c: Color, mid := false, ft: Font = null) -> void:
	var f: Font = face if ft == null else ft
	if mid:
		x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, h).x * 0.5
	draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, h, c)


func _line(a: Vector2, b: Vector2, color: Color, width := 1.2) -> void:
	draw_line(a, b, color, width, true)


func _draw_sound_origami_icon(kind: String, c: Vector2, r: float, muted: bool) -> void:
	var fill_a := Color(0.56, 0.55, 0.62, 0.38) if muted else Color("#b6abe0")
	var fill_b := Color(0.48, 0.47, 0.54, 0.38) if muted else Color("#8a7ec0")
	var stroke := Color(0.40, 0.39, 0.45, 0.45) if muted else Color("#4a4176")
	var gold := Color(0.52, 0.50, 0.54, 0.40) if muted else Color("#d6a856")
	if kind == "sound_paper":
		var pts := PackedVector2Array([
			c + Vector2(-r * 0.62, -r * 0.48),
			c + Vector2(r * 0.42, -r * 0.60),
			c + Vector2(r * 0.64, r * 0.46),
			c + Vector2(-r * 0.44, r * 0.58),
		])
		draw_colored_polygon(pts, fill_a)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), stroke, 1.8, true)
		_line(pts[0], pts[2], Color(stroke, 0.45), 1.3)
		draw_arc(c, r * 0.32, -0.6, 2.5, 16, gold, 1.8, true)
	elif kind == "sound_bird":
		var wing_l := PackedVector2Array([c + Vector2(-r * 0.72, -r * 0.16), c + Vector2(0, -r * 0.04), c + Vector2(-r * 0.18, r * 0.36)])
		var body := PackedVector2Array([c + Vector2(-r * 0.18, r * 0.36), c + Vector2(r * 0.72, -r * 0.24), c + Vector2(r * 0.08, r * 0.10)])
		var wing_r := PackedVector2Array([c + Vector2(0, -r * 0.04), c + Vector2(r * 0.42, -r * 0.58), c + Vector2(r * 0.24, r * 0.06)])
		draw_colored_polygon(wing_r, fill_b)
		draw_colored_polygon(wing_l, fill_a)
		draw_colored_polygon(body, fill_b.lightened(0.14))
		draw_polyline(PackedVector2Array([wing_l[0], wing_l[1], wing_r[1], body[1], wing_l[2], wing_l[0]]), stroke, 1.7, true)
		draw_arc(c + Vector2(r * 0.46, -r * 0.24), r * 0.28, -0.8, 0.9, 12, gold, 1.7, true)
	elif kind == "sound_frog":
		var back := PackedVector2Array([c + Vector2(0, -r * 0.62), c + Vector2(r * 0.56, r * 0.08), c + Vector2(0, r * 0.46), c + Vector2(-r * 0.56, r * 0.08)])
		var leg_l := PackedVector2Array([c + Vector2(-r * 0.56, r * 0.08), c + Vector2(-r * 0.70, r * 0.54), c + Vector2(-r * 0.16, r * 0.42)])
		var leg_r := PackedVector2Array([c + Vector2(r * 0.56, r * 0.08), c + Vector2(r * 0.70, r * 0.54), c + Vector2(r * 0.16, r * 0.42)])
		draw_colored_polygon(leg_l, fill_b)
		draw_colored_polygon(leg_r, fill_b)
		draw_colored_polygon(back, fill_a)
		draw_polyline(PackedVector2Array([back[0], back[1], back[2], back[3], back[0]]), stroke, 1.7, true)
		draw_arc(c + Vector2(0, -r * 0.20), r * 0.52, -2.4, -0.74, 14, gold, 1.6, true)
	else:
		# sound_chime (origami bell wind-chime + clapper + resonance waves)
		_line(c + Vector2(0, -r * 0.74), c + Vector2(0, -r * 0.46), stroke, 1.8)
		var hood := PackedVector2Array([
			c + Vector2(-r * 0.24, -r * 0.46),
			c + Vector2(r * 0.24, -r * 0.46),
			c + Vector2(r * 0.54, r * 0.26),
			c + Vector2(-r * 0.54, r * 0.26),
		])
		draw_colored_polygon(hood, fill_a)
		var facet := PackedVector2Array([c + Vector2(0, -r * 0.46), c + Vector2(r * 0.54, r * 0.26), c + Vector2(0, r * 0.32)])
		draw_colored_polygon(facet, fill_b)
		draw_polyline(PackedVector2Array([hood[0], hood[1], hood[2], hood[3], hood[0]]), stroke, 1.8, true)
		_line(c + Vector2(0, r * 0.28), c + Vector2(0, r * 0.64), stroke, 1.6)
		draw_circle(c + Vector2(0, r * 0.56), r * 0.11, gold, true, -1.0, true)
		draw_arc(c + Vector2(0, -r * 0.04), r * 0.70, -0.55, 0.55, 12, gold, 1.6, true)
		draw_arc(c + Vector2(0, -r * 0.04), r * 0.70, PI - 0.55, PI + 0.55, 12, gold, 1.6, true)


func paper_icon(kind: String, center: Vector2, radius: float, muted := false) -> void:
	if kind.begins_with("sound_"):
		_draw_sound_origami_icon(kind, center, radius, muted)
		return
	if not ICONS.has(kind):
		return
	var tint := Color(0.42, 0.45, 0.50, 0.46) if muted else Color.WHITE
	draw_texture_rect(ICONS[kind], Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)


func _tier_short(tier: String) -> String:
	if tier == "artisan":
		return "金线"
	if tier == "quirky":
		return "随性"
	return "良品"


func _has_sound_slot() -> bool:
	return host != null and host.discovered.size() > 2 and bool(host.discovered[2])


func _hotbar_count() -> int:
	return 5 if _has_sound_slot() else 4


func slot_box(i: int) -> Rect2:
	var n_slots := _hotbar_count()
	var is_book := (i == n_slots - 1)
	var selected: bool = host.book_open if is_book else (host.equipped == i + 1)
	var center := Vector2(86.0 + 90.0 * float(i), 996.0 - (8.0 if selected else 0.0))
	var sz := Vector2.ONE * 96.0 * (1.06 if selected else 1.0)
	return Rect2(center - sz * 0.5, sz)


func click(p: Vector2) -> bool:
	var g = host
	if g == null:
		return false
	if g.book_open:
		for i in 3:
			if Rect2(296 + 196 * i, 108, 184, 52).has_point(p):
				g.journal(i)
				return true
		if Rect2(1494, 108, 178, 52).has_point(p):
			g.close_book()
			return true
		return true
	if g.state != "free" or g.jump_phase or not g.pawn.is_on_floor():
		return false
	var n_slots := _hotbar_count()
	for i in n_slots:
		if not slot_box(i).grow(-7.0).has_point(p):
			continue
		if i == n_slots - 1:
			g.press(KEY_TAB)
		else:
			g.equip(i + 1)
		return true
	return false


func _draw() -> void:
	if not host:
		return
	var g = host
	if g.book_open:
		journal(g)
		if g.state != "workbench":
			toolbar(g)
		return
	if g.state == "workbench":
		return

	var cinematic: bool = g.state in ["wake", "mirror", "fly", "pluck_leaf", "cut_branch", "inflate_water", "sail", "drown", "dialogue"] or (g.wide > 0.0 and not g.arrived)
	if g.arrived and g.wide > 0.0:
		_chapter_complete_banner()
		return

	if g.state == "drown" and g.drown_fade > 0.001:
		var df: float = clampf(g.drown_fade, 0.0, 1.0)
		draw_rect(Rect2(0, 0, 1920, 1080), Color(0.025, 0.075, 0.165, df * 0.90))

	if g.state == "wake" and g.t < 1.47:
		var open_eye := smoothstep(0.0, 1.04, g.t) - 0.51 * exp(-pow((g.t - 0.74) * 10.0, 2.0))
		var shade := Color(0.013, 0.018, 0.039, 1.0 - open_eye)
		draw_rect(Rect2(0, 0, 1920, 1080), shade)
		for j in range(18):
			var h := (1.0 - open_eye) * (500.0 + j * 7.0)
			for y in [0.0, 1080.0 - h]:
				draw_rect(Rect2(0, y, 1920, h), Color(0.01, 0.01, 0.025, 0.135))

	var held_title: String = g.held_item_title()
	var place_hint: String = g.put_down_short_label() if held_title != "" else ""

	if not cinematic:
		toolbar(g)
		_draw_npc_nameplates(g)
		_draw_ch2_clue_whisper(g)
		if g.flash > 0.0:
			discovery(g)

	if g.state == "dialogue":
		_draw_story_dialogue(g)
		return

	if g.jump_phase != 0:
		return

	if g.hint != "" and g.state == "free" and not cinematic:
		_draw_interaction_anchor_and_pill(g, held_title, place_hint)
	elif g.state == "in_boat":
		_draw_in_boat_pill(g)

	if g.remaining > 0.0 and g.flash <= 0.0:
		_draw_dialogue_card(g, cinematic)


func _draw_in_boat_pill(g) -> void:
	var txt := "W / E  划船渡河   ·   Space  下船" if g.has_oar else "已登船（缺少树枝船桨，无法划走）   ·   Space  下船"
	var w := clampf(serif.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 74.0, 320.0, 780.0)
	var r := Rect2(roundf(960.0 - w * 0.5), 842.0, w, 52.0)
	_box(r, CARD, 26, TEAL_LIGHT if g.has_oar else LINE, 8)
	_ink(r, txt, 18, TEAL if g.has_oar else INK, serif)


func _draw_ch2_clue_whisper(g) -> void:
	if g.pawn.position.z > -24.0:
		return
	var clue := ""
	if not g.town_gate_open:
		clue = "当前目标 · 镇门紧闭，看看门前有什么动静"
	elif not g.town_dawn:
		if not g.town_vines_inspected:
			clue = "当前目标 · 登上山顶白色钟楼，看看打钟人为何还没敲晨钟"
		elif not g.fire_swallow_unlocked:
			clue = "当前目标 · 钟楼大门被藤蔓堵死了，在周围寻找线索或别的通路"
		elif not g.town_vines_cleared:
			clue = "当前目标 · 试试用打钟人留下的《破藤火燕》打开钟楼"
		else:
			clue = "当前目标 · 进入白色钟楼，敲响大钟"
	elif not g.town_twins_talked:
		clue = "当前目标 · 天亮了，回喷泉广场看看醒来的镇民"
	elif not g.town_mark_talked:
		clue = "当前目标 · 前往山顶学堂寻找 Mark"
	elif not g.school_violin_inspected:
		clue = "当前目标 · 进学堂教室书车寻找 Mark 藏起的纸折小提琴"
	elif not g.school_corner_found and not g.has_school_sound_craft:
		clue = "当前目标 · 在学堂活动圆桌上用声纸折一件共鸣折纸"
	elif not g.school_corner_found:
		clue = "当前目标 · 到 Mark 的课桌旁摇响声纸折物，唤出小狗 Corner"
	elif not g.school_vine_clue_found:
		clue = "当前目标 · 查看教室后窗台上的焦黑藤蔓残迹"
	else:
		clue = "当前目标 · 循着藤蔓痕迹前往学堂后方的北侧森林山口"
	var w := clampf(face.get_string_size(clue, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 48.0, 260.0, 640.0)
	var r := Rect2(1920.0 - w - 34.0, 28.0, w, 40.0)
	_box(r, Color(CARD_SOLID, 0.90), 20, ACCENT if not g.town_dawn else TEAL_LIGHT, 6)
	_ink(r.grow(-12), clue, 15, INK, face)


func _draw_npc_nameplates(g) -> void:
	if g.pawn.position.z > -20.0:
		return
	for npc in g.town_npcs:
		if not is_instance_valid(npc) or not npc.visible:
			continue
		if npc == g.npc_gatekeeper and not g.town_gate_open:
			continue
		var d: float = g.pawn.position.distance_to(npc.global_position)
		if d > 11.0:
			continue
		var head_w: Vector3 = npc.world_head_pos() + Vector3(0.0, 0.24, 0.0)
		if g.camera.is_position_behind(head_w):
			continue
		var sp: Vector2 = g.camera.unproject_position(head_w)
		if sp.x < 80 or sp.x > 1840 or sp.y < 60 or sp.y > 920:
			continue
		var tag: String = str(npc.display_name) + ("  Zzz" if npc.is_sleeping else "")
		var tw := face.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 26.0
		var r := Rect2(roundf(sp.x - tw * 0.5), roundf(sp.y - 16.0), tw, 28.0)
		_box(r, Color(CARD_SOLID, 0.86), 14, npc.talk_accent, 4)
		_ink(r, tag, 14, npc.talk_accent, serif)


func _wrap_dialogue_lines(text: String, font: Font, font_sz: int, max_w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var rest := text.strip_edges()
	while not rest.is_empty():
		if font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x <= max_w:
			out.append(rest)
			break
		var cut := rest.length()
		for idx in range(1, rest.length() + 1):
			if font.get_string_size(rest.substr(0, idx), HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x > max_w:
				cut = maxi(1, idx - 1)
				break
		# Prefer breaking cleanly right after Chinese punctuation within the last 8 chars
		var best_break := cut
		for back in range(cut - 1, maxi(1, cut - 9), -1):
			var ch := rest[back]
			if ch in ["，", "。", "！", "？", "；", "：", "、", "”", "）"]:
				best_break = back + 1
				break
		out.append(rest.substr(0, best_break))
		rest = rest.substr(best_break).strip_edges()
	return out


func _draw_story_dialogue(g) -> void:
	if g.dialogue_idx >= g.dialogue_lines.size():
		return
	var line: Dictionary = g.dialogue_lines[g.dialogue_idx]
	var speaker: String = str(line.get("speaker", "Chloe"))
	var text: String = str(line.get("text", ""))
	var accent: Color = line.get("accent", ACCENT)

	var box_w := 1120.0
	var body_w := box_w - 76.0
	var font_sz := 20
	var wrapped := _wrap_dialogue_lines(text, face, font_sz, body_w)
	var line_count := maxi(1, wrapped.size())
	var box_h := 162.0 if line_count >= 3 else 134.0
	var r := Rect2(roundf(960.0 - box_w * 0.5), 996.0 - box_h, box_w, box_h)
	_box(r, Color(CARD_SOLID, 0.95), 18, accent, 12, 2)
	_box(Rect2(r.position.x + 16.0, r.position.y + 22.0, 4.5, r.size.y - 44.0), accent, 2)

	var sp_w := clampf(serif.get_string_size(speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 42.0, 120.0, 280.0)
	var badge := Rect2(r.position.x + 26.0, r.position.y - 22.0, sp_w, 38.0)
	_box(badge, accent, 12, Color("#fffdf8"), 5, 2)
	_ink(badge, speaker, 18, Color("#fffdf8"), serif)

	var body_x := r.position.x + 38.0
	var start_y := r.position.y + (24.0 if line_count >= 3 else (28.0 if line_count == 2 else 40.0))
	var line_step := 31.0
	for li in wrapped.size():
		var baseline := start_y + float(li) * line_step + face.get_ascent(font_sz)
		draw_string(face, Vector2(body_x, baseline).round(), wrapped[li], HORIZONTAL_ALIGNMENT_LEFT, body_w, font_sz, INK)

	var foot := "%d / %d   ·   E / Space / 左键 继续" % [g.dialogue_idx + 1, g.dialogue_lines.size()]
	_ink(Rect2(r.end.x - 310.0, r.end.y - 32.0, 290.0, 24.0), foot, 14, MUTED, keys, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_interaction_anchor_and_pill(g, held_title: String, place_hint: String) -> void:
	if not g.camera.is_position_behind(g.action_point):
		var p: Vector2 = g.camera.unproject_position(g.action_point)
		p = p.clamp(Vector2(140, 160), Vector2(1780, 790))
		var pulse := 0.5 + 0.5 * sin(g.tm * 3.2)
		draw_circle(p, 13.0 + 1.4 * pulse, Color(CARD_SOLID, 0.72), true, -1.0, true)
		draw_arc(p, 13.0 + 1.4 * pulse, 0.0, TAU, 32, ACCENT, 2.2, true)
		draw_circle(p, 3.8, ACCENT, true, -1.0, true)

	var main_txt := str(g.hint)
	var extra_txt := ("放到" + place_hint.trim_prefix("放到")) if held_title != "" else ""
	var w_main := face.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var w_extra := face.get_string_size(extra_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 68.0 if held_title != "" else 0.0
	var total_w := clampf(w_main + w_extra + 92.0, 210.0, 980.0)
	var r := Rect2(roundf(960.0 - total_w * 0.5), 842.0, total_w, 52.0)
	_box(r, CARD, 26, LINE, 8)

	var x := r.position.x + 14.0
	var key_e := Rect2(x, r.position.y + 10.0, 32.0, 32.0)
	_box(key_e, ACCENT_BG, 10, ACCENT)
	_ink(key_e, "E", 15, ACCENT, keys)
	x += 44.0

	_ink(Rect2(x, r.position.y, w_main + 8.0, r.size.y), main_txt, 19, INK, serif, HORIZONTAL_ALIGNMENT_LEFT)
	x += w_main + 22.0

	if held_title != "":
		_line(Vector2(x - 8.0, r.position.y + 14.0), Vector2(x - 8.0, r.end.y - 14.0), LINE_SOFT, 1.2)
		var key_g := Rect2(x + 6.0, r.position.y + 12.0, 28.0, 28.0)
		_box(key_g, CARD_SOFT, 8, LINE)
		_ink(key_g, "G", 13, MUTED, keys)
		_ink(Rect2(x + 42.0, r.position.y, w_extra - 44.0, r.size.y), extra_txt, 16, MUTED, face, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_dialogue_card(g, cinematic: bool) -> void:
	var msg := str(g.message)
	var font_sz := 23 if cinematic else 19
	var ft := serif if cinematic else face
	var w := clampf(ft.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x + 76.0, 260.0, 1260.0)
	var h := 68.0 if cinematic else 50.0
	var y := (922.0 + (22.0 if g.state == "wake" and g.t >= 4.30 else 0.0)) if cinematic else 772.0
	var r := Rect2(roundf(960.0 - w * 0.5), y, w, h)
	_box(r, CARD, 16, LINE, 9)
	_box(Rect2(r.position.x + 12.0, r.position.y + 14.0, 3.5, r.size.y - 28.0), ACCENT, 2)
	_ink(Rect2(r.position.x + 26.0, r.position.y, r.size.x - 42.0, r.size.y), msg, font_sz, INK, ft)


func _chapter_complete_banner() -> void:
	var card := Rect2(600, 118, 720, 146)
	_box(card, Color(CARD_SOLID, 0.94), 20, LINE, 12)
	_ink(Rect2(card.position.x + 20, card.position.y + 22, card.size.x - 40, 56),
		"牧 月 纸 镇  ·  第 一 章 完", 42, INK, serif)
	_line(Vector2(card.position.x + 160, card.position.y + 88),
		Vector2(card.end.x - 160, card.position.y + 88), LINE, 1.2)
	_ink(Rect2(card.position.x + 20, card.position.y + 96, card.size.x - 40, 34),
		"已渡过青溪，抵达山底纸镇门前", 18, MUTED, face)

	var foot := Rect2(760, 962, 400, 48)
	_box(foot, CARD, 24, LINE, 7)
	_ink(foot, "F5  重玩本章   ·   继续漫游", 17, INK, face)


## Authentic 2D Transparent Folded-Corner Cotton Paper Card Hotbar
func toolbar(g) -> void:
	var n_slots := _hotbar_count()
	for i in n_slots:
		var r := slot_box(i)
		var is_book := (i == n_slots - 1)
		var is_sound := (n_slots == 5 and i == 3)
		var kind: String = "book" if is_book else g.slot_kind(i + 1)
		var scale_factor := r.size.x / 96.0
		draw_set_transform(r.get_center(), 0.0, Vector2.ONE * scale_factor)
		var paper := Rect2(-48, -48, 96, 96)
		var pen := SOUND_INK if is_sound else (TEAL if i == 1 else Color("563c2b"))
		if kind == "":
			draw_texture_rect(EMPTY, paper, false)
			_txt(str(i + 1), -28, -15, 15, Color(pen, 0.44))
		else:
			var card_tex: Texture2D = CARDS[3] if (is_book or is_sound) else CARDS[mini(i, 3)]
			var card_tint := Color("#eeeaf9") if is_sound else Color.WHITE
			draw_texture_rect(card_tex, paper, false, card_tint)
			if is_book:
				paper_icon(kind, Vector2(2, -2), 23.0)
				_txt("Tab", -24, -17, 13, pen)
				_txt("%d/%d" % [g.manuals.count(true), g.manuals.size()], 13, 28, 17, pen, true, serif)
				if g.unread.has(true):
					draw_circle(Vector2(25, -24), 4.2, Color("b3402b"), true, -1.0, true)
			else:
				paper_icon(kind, Vector2.ZERO, 28.0 if is_sound else 30.0)
				_txt(str(i + 1), -30, -15, 15, pen)
				if i == 0 and g.item > 0:
					var tier_tag := _tier_short(str(g.fire_craft_tier))
					var ink_c := Color("b4471b") if g.fire_craft_tier == "artisan" else Color("6e4a31")
					_txt(tier_tag, 18, 30, 12, ink_c, true, serif)
				elif i == 1:
					if g.held_leaf_item > 0:
						var tier_tag2 := _tier_short(str(g.wood_craft_tier))
						var ink_c2 := Color("b4471b") if g.wood_craft_tier == "artisan" else TEAL
						_txt(tier_tag2, 18, 30, 12, ink_c2, true, serif)
					elif g.leaf_stock > 0:
						_txt("×" + str(g.leaf_stock), 17, 30, 16, TEAL, true)
				elif is_sound:
					if g.has_school_sound_craft or g.has_sound_chime:
						var tier_tag3 := _tier_short(str(g.sound_craft_tier))
						_txt(tier_tag3, 18, 30, 12, SOUND_INK, true, serif)
					elif g.sound_paper_stock > 0:
						_txt("×" + str(g.sound_paper_stock), 17, 30, 16, SOUND_INK, true)
		draw_set_transform(Vector2.ZERO)


func discovery(g) -> void:
	var i: int = clampi(g.flash_page, 0, PROP_META.size() - 1)
	var pm: Dictionary = PROP_META[i]
	var slide := 1.0 - smoothstep(0.0, 0.23, minf(g.flash, 3.6 - g.flash))
	var x := 1420.0 + 520.0 * slide
	var r := Rect2(x, 38.0, 464.0, 296.0)
	var card_bg := LAVENDER if i == 2 else (JADE if i == 1 else PARCH)
	_box(r, card_bg, 16, pm.swatch_dark, 10)

	var sw := Rect2(r.position.x + 18, r.position.y + 18, 34, 34)
	_box(sw, pm.swatch, 8, pm.swatch_dark)
	_ink(sw, str(pm.badge), 17, Color("#fffdf8"), serif)

	_ink(Rect2(r.position.x + 62, r.position.y + 14, 260, 26),
		"%s · %s" % [pm.title, pm.name], 18, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(r.position.x + 62, r.position.y + 39, 260, 20),
		"已收入背包 · 可在折纸台面自由折纸", 13, MUTED, face, HORIZONTAL_ALIGNMENT_LEFT)

	var badge := Rect2(r.end.x - 84, r.position.y + 20, 66, 26)
	_box(badge, CARD_SOLID, 8, pm.swatch_dark)
	_ink(badge, "已入包", 13, pm.ink, face)

	_line(Vector2(r.position.x + 18, r.position.y + 68), Vector2(r.end.x - 18, r.position.y + 68), Color(pm.swatch_dark, 0.35), 1.0)
	_ink(Rect2(r.position.x + 18, r.position.y + 76, r.size.x - 36, 22), pm.lore1, 14, INK, face, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(r.position.x + 18, r.position.y + 100, r.size.x - 36, 22), pm.lore2, 14, INK, face, HORIZONTAL_ALIGNMENT_LEFT)

	for j in 3:
		var q := Rect2(r.position.x + 18 + j * 146, r.position.y + 134, 136, 82)
		var lit: bool = g.manuals[i]
		_box(q, CARD_SOLID if lit else Color(INK, 0.12), 10, pm.swatch_dark if lit else LINE)
		paper_icon(FOLDS[i][j], q.get_center() - Vector2(0, 12), 22.0, not lit)
		_ink(Rect2(q.position.x + 4, q.position.y + 54, q.size.x - 8, 22),
			NAMES[i][j] if lit else "待寻说明书", 12, pm.ink if lit else MUTED, serif if lit else face)

	var next_tip := str(pm.hunt)
	if g.manuals[i]:
		next_tip = "去学堂活动圆桌按 E 铺声纸折纸" if i == 2 else ("去河岸草稿台按 E 铺木纸折纸" if i == 1 else "去客厅茶几或石案按 E 铺火纸折纸")
	_ink(Rect2(r.position.x + 18, r.position.y + 228, r.size.x - 36, 24), next_tip, 14, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(r.position.x + 18, r.position.y + 256, r.size.x - 36, 22), "Tab / B  翻阅三属性折纸手账", 13, MUTED, face, HORIZONTAL_ALIGNMENT_LEFT)


func journal(g) -> void:
	var i: int = clampi(g.page_idx, 0, PROP_META.size() - 1)
	var pm: Dictionary = PROP_META[i]
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.08, 0.11, 0.18, 0.72))

	# Top Fire / Wood / Sound tabs + Close pill
	for page in 3:
		var t_meta: Dictionary = PROP_META[page]
		var active := (i == page)
		var tr := Rect2(296 + 196 * page, 108, 184, 52)
		var tab_fill := LAVENDER if page == 2 else (JADE if page == 1 else PARCH)
		_box(tr, tab_fill if active else Color(CARD_SOFT, 0.88), 12,
			t_meta.swatch_dark if active else LINE, 6 if active else 2, 2 if active else 1)
		_box(Rect2(tr.position.x + 14, tr.position.y + 17, 16, 16), t_meta.swatch, 4, t_meta.swatch_dark)
		_ink(Rect2(tr.position.x + 36, tr.position.y, tr.size.x - 46, tr.size.y),
			t_meta.tab, 18, t_meta.ink if active else MUTED, serif if active else face, HORIZONTAL_ALIGNMENT_LEFT)
		if page < g.unread.size() and g.unread[page]:
			draw_circle(Vector2(tr.end.x - 16, tr.position.y + 14), 5.0, ACCENT, true, -1.0, true)

	var close_r := Rect2(1494, 108, 178, 52)
	_box(close_r, CARD_SOLID, 12, LINE, 5)
	_ink(close_r, "关闭   Esc", 16, INK, serif)

	var sheet_col := Color("#f1eef9") if i == 2 else (Color("#e5f4ee") if i == 1 else Color("#fbf5e8"))
	var show_col := Color("#e4def5") if i == 2 else (Color("#d4eee4") if i == 1 else Color("#fff9ec"))
	var book := Rect2(248, 172, 1424, 672)
	_box(book, sheet_col, 18, pm.swatch_dark, 16, 2)
	_line(Vector2(960, 192), Vector2(960, 824), Color(pm.swatch_dark, 0.45), 1.5)
	draw_rect(Rect2(952, 192, 16, 632), Color(pm.ink, 0.04))

	# Left Page: Three-Attribute Material & Self-Crafted Bonus
	_ink(Rect2(296, 206, 460, 28), "牧月纸镇  ·  三属性折纸手账", 15, pm.ink, face, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(812, 206, 100, 28), "%02d / 03" % (i + 1), 15, pm.ink, keys, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(Vector2(296, 242), Vector2(912, 242), Color(pm.swatch_dark, 0.35), 1.0)

	var showcase := Rect2(296, 266, 616, 232)
	_box(showcase, show_col, 14, pm.swatch_dark)
	var slot_idx := 4 if i == 2 else (i + 1)
	var k: String = g.slot_kind(slot_idx)
	paper_icon(k if k != "" else KINDS[i], showcase.get_center(), 84.0, k == "")

	var title_txt: String = g.kind_title(k) if k != "" else str(pm.title)
	_ink(Rect2(296, 524, 440, 42), title_txt, 30, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	var raw_count: int = g.sound_paper_stock if i == 2 else (g.leaf_stock if i == 1 else int(g.fire_paper))
	var is_disc: bool = i < g.discovered.size() and bool(g.discovered[i])
	var stock_txt := ("原纸 × %d" % raw_count) if is_disc else "尚未采集"
	var st_pill := Rect2(768, 530, 144, 32)
	_box(st_pill, CARD_SOLID, 8, pm.swatch_dark if is_disc else LINE)
	_ink(st_pill, stock_txt, 14, pm.ink if is_disc else MUTED, keys)

	_ink(Rect2(296, 584, 616, 26), "材质特性  ·  %s（%s）" % [pm.name, pm.domain], 17, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(296, 622, 616, 26), pm.lore1, 16, INK, face, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(296, 652, 616, 26), pm.lore2, 16, INK, face, HORIZONTAL_ALIGNMENT_LEFT)

	var tier_box := Rect2(296, 706, 616, 98)
	_box(tier_box, Color(CARD_SOLID, 0.85), 12, Color(pm.swatch_dark, 0.4))
	_ink(Rect2(tier_box.position.x + 18, tier_box.position.y + 12, tier_box.size.x - 36, 24),
		"亲手精折 · 匠心加成", 15, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(tier_box.position.x + 18, tier_box.position.y + 42, tier_box.size.x - 36, 22),
		"随性活物 ×0.72   ·   实用良品 ×1.0   ·   金线名物 ×1.45", 14, INK, keys, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(tier_box.position.x + 18, tier_box.position.y + 68, tier_box.size.x - 36, 20),
		"在台面多步精准对称落折可升金线，强化火纸照明、木舟渡溪航速与声纸共鸣回响。", 13, MUTED, face, HORIZONTAL_ALIGNMENT_LEFT)

	# Right Page: 3 Blueprint Rows
	_ink(Rect2(1008, 206, 360, 28), "三折形态说明书", 20, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	var known: bool = i < g.manuals.size() and bool(g.manuals[i])
	var status_pill := Rect2(1494, 204, 130, 30)
	_box(status_pill, CARD_SOLID, 8, pm.swatch_dark if known else LINE)
	_ink(status_pill, "已收录 3 / 3" if known else "残页 0 / 3", 13, pm.ink if known else MUTED, keys)
	_line(Vector2(1008, 242), Vector2(1624, 242), Color(pm.swatch_dark, 0.35), 1.0)

	for j in 3:
		var row := Rect2(1008, 266 + j * 144, 616, 126)
		var lit: bool = known and g.reveal > (0.11 + j * 0.23)
		_recipe_row(row, i, j, lit)

	var foot_tip := ""
	if not known:
		foot_tip = "线索  ·  " + str(pm.hunt)
	elif g.has_paper(i):
		if i == 2:
			foot_tip = "到学堂教室的白色活动圆桌按 E 铺开声纸折制共鸣折物，按 R 可重折。"
		elif i == 1:
			foot_tip = "到河岸草稿台按 E 在青石台面上折制木属性折物，按 R 可重折。"
		else:
			foot_tip = "到茶几、河岸石台或天窗石案按 E 在台面上折制火属性折物。"
	else:
		foot_tip = "在学堂教室书车或钟表台收集残响声纸。" if i == 2 else ("前往阔叶纸树摘取青溪阔叶木纸。" if i == 1 else "前往壁炉或天窗石案收集暖焰原纸。")
	_box(Rect2(1008, 720, 616, 84), CARD_SOLID, 12, Color(pm.swatch_dark, 0.45))
	_ink(Rect2(1026, 732, 580, 60), foot_tip, 15, pm.ink if known else MUTED, serif if known else face, HORIZONTAL_ALIGNMENT_LEFT)

	if g.reveal < 1.0:
		var w := 624.0 * pow(1.0 - g.reveal, 2.0)
		if w > 2.0:
			var px := 1626.0 - w
			draw_colored_polygon([Vector2(px, 256), Vector2(1628, 256), Vector2(1628, 706), Vector2(px + minf(w * 0.4, 58.0), 694)], sheet_col.darkened(0.08))
			_line(Vector2(px, 256), Vector2(px + minf(w * 0.4, 58.0), 694), pm.swatch_dark, 2.0)


func _recipe_row(r: Rect2, i: int, j: int, known: bool) -> void:
	var pm: Dictionary = PROP_META[i]
	_box(r, CARD_SOLID if known else Color(INK, 0.08), 12, pm.swatch_dark if known else LINE)
	var icon_c := r.position + Vector2(64, r.size.y * 0.5)
	_box(Rect2(icon_c - Vector2(44, 44), Vector2(88, 88)), pm.soft if known else Color(CARD_SOLID, 0.55), 10, LINE_SOFT)
	paper_icon(FOLDS[i][j], icon_c, 34.0, not known)
	if not known:
		_ink(Rect2(r.position.x + 128, r.position.y + 28, 460, 30), "？？？  折法未明", 20, MUTED, serif, HORIZONTAL_ALIGNMENT_LEFT)
		_ink(Rect2(r.position.x + 128, r.position.y + 66, 460, 26), "折痕残缺 · 可在台面自由试折，寻获说明书后解锁逐步引导", 14, MUTED, face, HORIZONTAL_ALIGNMENT_LEFT)
		return
	_ink(Rect2(r.position.x + 128, r.position.y + 22, 340, 32), "0%d   %s" % [j + 1, NAMES[i][j]], 21, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	var rpill := Rect2(r.end.x - 102, r.position.y + 24, 84, 26)
	_box(rpill, pm.soft, 7, pm.swatch_dark)
	_ink(rpill, ROLES[i][j], 13, pm.ink, face)
	_ink(Rect2(r.position.x + 128, r.position.y + 66, 468, 36), USES[i][j], 14, INK, face, HORIZONTAL_ALIGNMENT_LEFT)
