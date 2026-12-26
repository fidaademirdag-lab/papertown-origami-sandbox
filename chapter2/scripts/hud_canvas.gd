extends Control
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

const L=preload("res://scripts/landmarks.gd")
const PROP_META=[
	{"tab":"火 之 页","title":"纸灯折法","name":"暖焰原纸","domain":"透光","swatch":Color("#eaa554"),"swatch_dark":Color("#c97c38"),"ink":RUST,"soft":Color("#fff3dd"),
	"lore1":"纸罩上有一道能反复开合的折痕。","lore2":"灯纸很薄，折的时候要留出灯腹。"},
	{"tab":"纸 蛙","title":"纸蛙折纸说明书","name":"绿叶纸与黑叶","domain":"同一种折法，两种后足","swatch":TEAL_LIGHT,"swatch_dark":Color("#387d76"),"ink":TEAL,"soft":TEAL_SOFT,
	"lore1":"绿叶纸有弹性，黑叶的边缘有细小的钩。","lore2":"同一张折图可以换用两种纸。"},
	{"tab":"火 燕","title":"火燕折纸说明书","name":"火纸","domain":"轻薄","swatch":Color("#ffe098"),"swatch_dark":Color("#d49837"),"ink":RUST,"soft":Color("#fce5d2"),
	"lore1":"火纸透着暖光，折痕最亮。","lore2":"两边的翼尖要对齐。"},
	{"tab":"溪 叶","title":"溪叶折纸说明书","name":"绿原叶","domain":"吸水","swatch":TEAL_LIGHT,"swatch_dark":TEAL,"ink":TEAL,"soft":TEAL_SOFT,
	"lore1":"叶脉从一点向外散开。","lore2":"叶片遇水会舒展。"}]
const KINDS=["lamp","green_frog","fire_swallow","mini_pad"]
const FOLDS=[["lamp","skylamp","firepaper"],["green_frog","sound_frog","leaf"],["firepaper","fire_swallow","fire_swallow"],["leaf","mini_pad","mini_pad"]]
const NAMES=[["值夜灯","孔明灯","暖焰原纸"],["绿纸蛙","黑纸蛙","换纸"],["火纸","火燕","发射"],["绿原叶","荷叶","转动"]]
const ROLES=[["照明","升空","折叠"],["跳跃","抓握","台面"],["折叠","瞄准","单击"],["取材","展开","调整"]]
const USES=[
	["T  开合灯罩","吹气撑开灯腹，让灯口朝下。","R  展开纸张　·　Z  撤销上一步"],
	["2  选择　·　空格 跳跃　·　WASD 转向","3  选择　·　E 抓握或松手　·　W / S 攀爬","F2  绿叶纸　·　F3  黑叶"],
	["在矮屋壁炉前按 E 取火纸。","4  选择　·　F 举起　·　移动鼠标瞄准","单击左键发射，右键收起。"],
	["E  采摘","将叶角向内折，沾水后展开。","Q / R  旋转　·　F  取回"]]
const TIPS=["Q / E  翻页","按住 F 预览跳跃，松开起跳。","光点标出火燕的飞行轨迹。","每次转动 15°。"]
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
	if kind=="green_frog":
		if not muted:
			fill_a=Color("#91b975")
			fill_b=Color("#4d8e66")
			stroke=TEAL
		kind="sound_frog"
	if kind=="sound_frog" and not muted and stroke!=TEAL:
		fill_a=Color("#645179")
		fill_b=Color("#392c52")
		stroke=Color("#23193b")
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
		var paper_color:=Color("fce5ac") if not muted else Color("bcb1ab70")
		for s in [-1.,1.]:
			var axis:=Vector2(s,1)*r
			var a:=c+axis*Vector2(.47,-.047)
			var b:=c+axis*Vector2(.88,.14)
			var foot:=c+axis*Vector2(.79,.619)
			var mid:=c+axis*Vector2(0,.547)
			draw_colored_polygon([a,b,foot,mid],fill_b)
			draw_colored_polygon([b,foot,c+axis*Vector2(.543,.377)],stroke)
			draw_colored_polygon([mid,foot,b],fill_b.lightened(.13))
			draw_colored_polygon([c,mid,a],fill_a if s<0 else fill_b)
			draw_colored_polygon([c,mid,c+axis*Vector2(.338,.329)],paper_color)
			var eye:=c+axis*Vector2(.329,-.389)
			var jaw:=c+axis*Vector2(.617,-.095)
			var crown:=c+axis*Vector2(0,-.334)
			draw_colored_polygon([crown,eye+axis*Vector2(.07,-.264),jaw,c+Vector2.DOWN*r*.174],fill_a.lightened(.12) if s<0 else fill_a)
			draw_colored_polygon([jaw,c+Vector2.DOWN*r*.174,c+axis*Vector2(.396,.32)],fill_b)
			draw_colored_polygon([a,c+axis*Vector2(.486,.481),c+axis*Vector2(.282,.717)],stroke)
			draw_circle(eye,.112*r,paper_color,true,-1.,true)
			draw_circle(eye,.061*r,stroke,true,-1.,true)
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
	if kind in ["wall_lamp","bridge"]:
		_field_icon(kind,center,radius,muted)
		return
	if kind=="fire_swallow":
		_swallow_icon(center,radius,muted)
		return
	if kind.begins_with("sound_") or kind=="green_frog":
		_draw_sound_origami_icon(kind, center, radius, muted)
		return
	if not ICONS.has(kind):
		return
	var tint := Color(0.42, 0.45, 0.50, 0.46) if muted else Color.WHITE
	draw_texture_rect(ICONS[kind], Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)


func slot_box(i: int) -> Rect2:
	var n_slots := 6
	var is_book := (i == n_slots - 1)
	var selected: bool = journal if is_book else (host.game.selected == i + 1)
	var center := Vector2(86.0 + 90.0 * float(i), 996.0 - (8.0 if selected else 0.0))
	var sz := Vector2.ONE * 96.0 * (1.06 if selected else 1.0)
	return Rect2(center - sz * 0.5, sz)

func _draw_interaction_anchor_and_pill(g, held_title: String, place_hint: String) -> void:
	if not g.camera.is_position_behind(g.action_point) and get_viewport_rect().has_point(g.camera.unproject_position(g.action_point)):
		var p: Vector2 = g.camera.unproject_position(g.action_point)
		if absf(p.x-960.)<104. and p.y>330. and p.y<811.:p.x+=119. if p.x>960. else -119.
		p=p.clamp(Vector2(20,35),Vector2(1900,805))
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

func toolbar(g) -> void:
	var n_slots := 6
	for i in n_slots:
		var r := slot_box(i)
		var is_book := (i == n_slots - 1)
		var is_sound := (i == 2)
		var kind: String = "book" if is_book else g.slot_kind(i + 1)
		var scale_factor := r.size.x / 96.0
		draw_set_transform(r.get_center(), 0.0, Vector2.ONE * scale_factor)
		var paper := Rect2(-48, -48, 96, 96)
		var pen := SOUND_INK if is_sound else (TEAL if i == 1 else Color("563c2b"))
		if kind == "":
			draw_texture_rect(EMPTY, paper, false)
			_txt(str(i + 1), -28, -15, 15, Color(pen, 0.44))
		else:
			var card_tex: Texture2D = CARDS[3] if (is_book or is_sound) else CARDS[0 if i in [0,3] else 1]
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
				var pat:String=["lantern","green_frog","frog","plane","lotus_pad"][i]
				if g.host.game.f.get("tier_"+pat,"")=="artisan":_txt("金",19,30,13,ACCENT,true,serif)
				if i==3 and g.host.game.fire_sheets>0:
					_box(Rect2(-33,17,34,18),Color("fff3d8"),7,Color("ca975b"))
					_txt("×"+str(g.host.game.fire_sheets),-16,30,12,RUST,true,keys)
		draw_set_transform(Vector2.ZERO)

func draw_book(g) -> void:
	var i: int = clampi(g.page_idx, 0, PROP_META.size() - 1)
	var pm: Dictionary = PROP_META[i]
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.08, 0.11, 0.18, 0.72))

	# Top Fire / Wood / Sound tabs + Close pill
	for page in 4:
		var t_meta: Dictionary = PROP_META[page]
		var active := (i == page)
		var tr := Rect2(296 + 196 * page, 108, 184, 52)
		var tab_fill := JADE if page in [1,3] else PARCH
		_box(tr, tab_fill if active else Color(CARD_SOFT, 0.88), 12,
			t_meta.swatch_dark if active else LINE, 6 if active else 2, 2 if active else 1)
		_box(Rect2(tr.position.x + 14, tr.position.y + 17, 16, 16), t_meta.swatch, 4, t_meta.swatch_dark)
		_ink(Rect2(tr.position.x + 36, tr.position.y, tr.size.x - 46, tr.size.y),
			t_meta.tab if g.manuals[page] else "折页 %02d"%(page+1), 18, t_meta.ink if active else MUTED, serif if active else face, HORIZONTAL_ALIGNMENT_LEFT)
		if page < g.unread.size() and g.unread[page]:
			draw_circle(Vector2(tr.end.x - 16, tr.position.y + 14), 5.0, ACCENT, true, -1.0, true)

	var close_r := Rect2(1494, 108, 178, 52)
	_box(close_r, CARD_SOLID, 12, LINE, 5)
	_ink(close_r, "关闭   Esc", 16, INK, serif)

	var sheet_col := Color("#e5f4ee") if i in [1,3] else Color("#fbf5e8")
	var show_col := Color("#d4eee4") if i in [1,3] else Color("#fff9ec")
	var book := Rect2(248, 172, 1424, 672)
	_box(book, sheet_col, 18, pm.swatch_dark, 16, 2)
	_line(Vector2(960, 192), Vector2(960, 824), Color(pm.swatch_dark, 0.45), 1.5)
	draw_rect(Rect2(952, 192, 16, 632), Color(pm.ink, 0.04))

	# Left Page: Three-Attribute Material & Self-Crafted Bonus
	_ink(Rect2(296, 206, 460, 28), "牧月纸镇  ·  山底纸镇折纸手账", 15, pm.ink, face, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(812, 206, 100, 28), "%02d / 04" % (i + 1), 15, pm.ink, keys, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(Vector2(296, 242), Vector2(912, 242), Color(pm.swatch_dark, 0.35), 1.0)

	var showcase := Rect2(296, 266, 616, 232)
	_box(showcase, show_col, 14, pm.swatch_dark)
	var is_disc:bool=g.manuals[i]
	if not is_disc:
		paper_icon("book",showcase.get_center(),68.,true)
	elif i==1:
		paper_icon("green_frog",showcase.get_center()-Vector2(101,0),102.0,false)
		paper_icon("sound_frog",showcase.get_center()+Vector2(101,0),102.0,false)
	else:paper_icon(KINDS[i],showcase.get_center(),86.0,false)
	_ink(Rect2(296,524,440,42),pm.title if is_disc else "折页 %02d"%(i+1),30,pm.ink,serif,HORIZONTAL_ALIGNMENT_LEFT)
	var stock_txt :="已收录" if is_disc else "未收录"
	var st_pill := Rect2(768, 530, 144, 32)
	_box(st_pill, CARD_SOLID, 8, pm.swatch_dark if is_disc else LINE)
	_ink(st_pill, stock_txt, 14, pm.ink if is_disc else MUTED, keys)

	if is_disc:
		_ink(Rect2(296, 584, 616, 26), "材质特性  ·  %s（%s）" % [pm.name, pm.domain], 17, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
		_ink(Rect2(296, 622, 616, 26), pm.lore1, 16, INK, face, HORIZONTAL_ALIGNMENT_LEFT)
		_ink(Rect2(296, 652, 616, 26), pm.lore2, 16, INK, face, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		for h in [602,638,674]:_line(Vector2(296,h),Vector2(912,h),Color(pm.ink,.12),1.0)

	var tier_box := Rect2(296, 706, 616, 98)
	_box(tier_box, Color(CARD_SOLID, 0.85), 12, Color(pm.swatch_dark, 0.4))
	_ink(Rect2(tier_box.position.x + 18, tier_box.position.y + 12, tier_box.size.x - 36, 24),
		"桌面折纸", 15, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(tier_box.position.x + 18, tier_box.position.y + 42, tier_box.size.x - 36, 22),
		"沿虚线折纸　·　空格 吹气", 14, INK, keys, HORIZONTAL_ALIGNMENT_LEFT)
	_ink(Rect2(tier_box.position.x + 18, tier_box.position.y + 68, tier_box.size.x - 36, 20),
		"M 镜像　 Z 撤销　 F 翻面　 R 全展开　 A 自动折　 Tab 手账　 Esc 返回", 13, MUTED, face, HORIZONTAL_ALIGNMENT_LEFT)

	# Right Page: 3 Blueprint Rows
	_ink(Rect2(1008, 206, 360, 28), "折法与用法", 20, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	var known: bool = i < g.manuals.size() and bool(g.manuals[i])
	var status_pill := Rect2(1494, 204, 130, 30)
	_box(status_pill, CARD_SOLID, 8, pm.swatch_dark if known else LINE)
	_ink(status_pill, "已收录 3 / 3" if known else "未解锁", 13, pm.ink if known else MUTED, keys)
	_line(Vector2(1008, 242), Vector2(1624, 242), Color(pm.swatch_dark, 0.35), 1.0)

	for j in 3:
		var row := Rect2(1008, 266 + j * 144, 616, 126)
		var lit: bool = known and g.reveal > (0.11 + j * 0.23)
		_recipe_row(row, i, j, lit)

	var foot_tip := "Q / E  翻页" if not known else str(TIPS[i])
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
	if not known:
		_ink(Rect2(icon_c-Vector2(44,44),Vector2(88,88)),"%02d"%(j+1),19,MUTED,serif)
		for w in [0,1]:
			var y:float=icon_c.y-12.+float(w)*26.
			_line(Vector2(r.position.x+132.,y),Vector2(r.end.x-40.-w*95.,y),Color(pm.ink,.12),1.)
		return
	paper_icon(FOLDS[i][j],icon_c,34.0,false)
	_ink(Rect2(r.position.x + 128, r.position.y + 22, 340, 32), "0%d   %s" % [j + 1, NAMES[i][j]], 21, pm.ink, serif, HORIZONTAL_ALIGNMENT_LEFT)
	var rpill := Rect2(r.end.x - 102, r.position.y + 24, 84, 26)
	_box(rpill, pm.soft, 7, pm.swatch_dark)
	_ink(rpill, ROLES[i][j], 13, pm.ink, face)
	_ink(Rect2(r.position.x + 128, r.position.y + 66, 468, 36), USES[i][j], 14, INK, face, HORIZONTAL_ALIGNMENT_LEFT)

signal command(id:String)
var ended:=false
var journal:=false
var quiet:=false
var guides:=false
var nav:=Vector3.ZERO
var page_idx:=0
var reveal:=1.
var unread:=[false,false,false,false]
var manuals:=[true,false,false,false]
var status:=""
var status_left:=0.
func setup(controller):
	host=controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func note(line,seconds:=2.8):
	status=line
	status_left=seconds
func slot_kind(slot:int)->String:
	var g=host.game
	match slot:
		1:return "lamp" if g.available(1) else ""
		2:return "green_frog" if g.has("gf") else ("leaf" if g.has("green") else "")
		3:return "sound_frog" if g.has("bf") else ("sound_paper" if g.has("leaf") else "")
		4:return "fire_swallow" if g.has("swallow") else ("firepaper" if g.has("light") else "")
		5:return ("leaf" if not g.has("lotus") else "mini_pad") if g.has("harvest") else ""
	return ""
func _process(dt):
	if host==null:return
	status_left=maxf(0.,status_left-dt)
	var g=host.game
	manuals=[true,g.has("frog"),g.has("blueprint"),g.has("harvest")]
	if journal:
		reveal=minf(1.,reveal+dt*1.29)
		if reveal>=1.:unread[page_idx]=false
	queue_redraw()
func switch_page(idx:int,learned:=false):
	page_idx=posmod(idx,4)
	if learned:unread[page_idx]=true
	reveal=0. if learned else .32
	if host.audio:host.audio.play(("learn_leaf" if page_idx in [1,3] else "learn_fire") if learned else "journal_flip")
func _input(event):
	if not host or not visible or (host.desk and host.desk.active and not journal):return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		var m:Vector2=event.position-position
		if journal:
			for i in 4:
				if Rect2(296+196*i,108,184,52).has_point(m):switch_page(i)
			if Rect2(1494,108,178,52).has_point(m):command.emit("resume")
			if not host.desk.active:
				for i in 4:
					if Rect2(573+i*196,885,180,48).has_point(m):command.emit(["save","load","safe","sound"][i])
			get_viewport().set_input_as_handled()
		elif not host.thrower.active:
			for i in 6:
				if slot_box(i).has_point(m):
					command.emit("journal" if i==5 else "f"+str(i+1))
					get_viewport().set_input_as_handled()
					return
			if ended:command.emit("hide_end")
func pill(line:String,y:float,pixels:=19):
	var w:=clampf(face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x+58.,165.,1190.)
	var r:=Rect2((1920.-w)*.5,y,w,54)
	_box(r,CARD,24,LINE,6)
	_ink(r,line,pixels,INK,serif)
func _draw():
	if host==null:return
	if quiet and not journal:return
	var g=host.game
	if journal:
		draw_book(self)
		if not host.desk.active:
			for i in 4:
				var r:=Rect2(573+i*196,885,180,48)
				_box(r,CARD_SOLID,12,LINE,4)
				_ink(r,["保存进度  K","读取进度  L","回到落脚处","声音  ·  "+("关" if host.audio.muted else "开")][i],16,INK,serif)
			toolbar(self)
		if status_left>0:pill(status,970.)
		return
	if host.desk and host.desk.active:return
	if ended:
		_box(Rect2(652,425,616,194),CARD,16,LINE,8)
		_ink(Rect2(668,456,584,45),"第二章　晨钟与半月鞋印",31,RUST,serif)
		_ink(Rect2(668,534,584,40),"脚印通向后山　·　单击继续探索",19,INK)
		return
	if host.thrower and host.thrower.active:
		if not host.thrower.fire_requested:
			pill("左键发射　·　右键收起",940.)
		return
	if host.mode!=0:
		pill("导演  ·  1–9 选段　回车连播　F11 切换" if host.mode==1 else "自由镜头  ·  右键旋转　中键平移　F11 返回",36.,17)
		return
	toolbar(self)
	if g.player.action!="":
		pill("W / S 攀爬　·　E 松手",899.)
		return
	if not g.focus.is_empty():
		_draw_interaction_anchor_and_pill({"camera":host.cam.lens,"action_point":g.focus.pos,"tm":g.elapsed,"hint":g.focus.label},"","")
	if status_left>0:pill(status,748.)
	elif g.speech_left>0 and not g.speech.is_empty():
		var speaker:String={"mark":"马克","watch":"守夜人","linen":"镇民"}.get(g.speaker,"")
		pill((speaker+"　" if speaker!="" else "")+g.speech,748.,21)
	# Tool controls are independent of the route and never cover the player.
	var lamp_action:String=g.shade_action()
	if not lamp_action.is_empty():
		_draw_shade_key(lamp_action)
	elif g.selected in [2,3,4] and g.available(g.selected) and not host.thrower.returning and not is_instance_valid(host.plants.lit_shot):
		var hint:String=g.tool_help()
		if g.selected==2 and host.cam.aim:hint="松开 F 跳跃"
		var width:=maxf(202.,face.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+52.)
		var hint_box:=Rect2(1870.-width,969.,width,54.)
		_box(hint_box,CARD,24,LINE,5)
		_ink(hint_box,hint,18,INK,serif)
	elif g.help_time>0 and not g.has("watch") and not guides and g.focus.is_empty():
		_box(Rect2(1550,969,320,55),CARD,22,LINE,4)
		_ink(Rect2(1550,969,320,55),"G 引路　·　Tab 手账　·　右键转向",17,INK)

func _draw_shade_key(action:String):
	var r:=Rect2(1678,968,192,56)
	_box(r,CARD,24,LINE,5)
	var key:=Rect2(r.position.x+14,r.position.y+11,34,34)
	_box(key,ACCENT_BG,10,ACCENT)
	_ink(key,"T",17,RUST,keys)
	_ink(Rect2(r.position.x+50,r.position.y,126,r.size.y),action,20,INK,serif)


func _swallow_icon(center:Vector2,r:float,muted:bool):
	var vertices:=[Vector2(.86,-.51),Vector2(.28,-.48),Vector2(.03,-.31),Vector2(-.93,-.68),Vector2(-.52,-.03),Vector2(-.26,.055),Vector2(-.79,.63),Vector2(-.21,.31),Vector2(-.09,.79),Vector2(.13,.13),Vector2(.88,.25),Vector2(.43,-.24),Vector2(.02,-.04)]
	var facets:=[[0,1,11],[1,2,12,11],[2,3,4],[2,4,5,12],[5,6,7,12],[7,8,9,12],[12,9,10],[11,12,10]]
	var paper:=["ebad4c","ffe58e","fffbd9","efb84d","ffedaa","eab04f","fff9cb","ffd66f"]
	if not muted:
		for i in 4:draw_circle(center,r*(1.05-.12*i),Color("fff6b628"))
	for i in facets.size():
		var pts:=PackedVector2Array()
		for j in facets[i]:pts.append(center+vertices[j]*r)
		draw_colored_polygon(pts,Color("9e958f88") if muted else Color(paper[i]))
		pts.append(pts[0])
		draw_polyline(pts,Color("#986621a9"),maxf(.75,r*.016),true)

func _field_icon(kind:String,c:Vector2,r:float,muted:bool):
	var ink:=Color("574571") if kind=="bridge" else Color("8b532c")
	var paper:=Color("9579ad") if kind=="bridge" else Color("fed373")
	if muted:
		ink=Color("a09caa88")
		paper=Color("bdbac38f")
	if kind=="wall_lamp":
		_box(Rect2(c-Vector2(.42,.59)*r,Vector2(.84,1.18)*r),paper,3,ink,0,2)
		for side in [-1,1]:
			_line(c+Vector2(-.51,.59*side)*r,c+Vector2(.50,.59*side)*r,ink,.12*r)
			for j in [-1,0,1]:
				_line(c+Vector2(.55*side,.16*j)*r,c+Vector2(.77*side,.28*j)*r,paper,.055*r)
		draw_colored_polygon([c+Vector2.UP*r*.33,c+Vector2(.17,.07)*r,c+Vector2.DOWN*r*.29,c+Vector2(-.17,.07)*r],CARD_SOLID)
		return
	var stem:=PackedVector2Array()
	for i in range(17):
		var x:float=(i-8.)/9.
		var pivot:=c+Vector2(x,.16-.38*x*x)*r
		stem.append(pivot)
		if i%3!=1:continue
		var k:float=-1. if i%2 else 1.
		var tip:=pivot+Vector2(-.25*x,k*.43)*r
		var mid:=tip.lerp(pivot,.52)
		draw_colored_polygon([pivot,mid+Vector2.RIGHT*.139*r,tip],paper)
		draw_colored_polygon([pivot,mid+Vector2.LEFT*.139*r,tip],ink)
	draw_polyline(stem,ink,r*.093,true)
