extends Control
# Chapter 1 cotton cards, font setup and drawing helpers.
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

var face := SystemFont.new()
var serif := SystemFont.new()
var keys := SystemFont.new()
var _styles:Dictionary={}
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



func draw_tool(item:int,center:Vector2,r:float):
	if item!=3:
		paper_icon(host.icons[item],center,r)
		return
	var s=r/24.
	draw_set_transform(center,0.,Vector2.ONE*s)
	draw_colored_polygon(PackedVector2Array([Vector2(-24,10),Vector2(-14,-12),Vector2(15,-12),Vector2(24,10),Vector2(11,5),Vector2(0,15),Vector2(-11,5)]),Color("#366954"))
	draw_colored_polygon(PackedVector2Array([Vector2(-20,-14),Vector2(20,-14),Vector2(0,13)]),Color("#78b976"))
	for j in [-1,1]:draw_circle(Vector2(j*12,-9),2.25,Color("#163f32"),true,-1.,true)
	draw_set_transform(Vector2.ZERO)
