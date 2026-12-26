extends Node
## Pure 3-Property Pastoral Origami Compiler (Fire / Wood / Sound).
## Material locks the property domain; local geometry determines all physical numbers.
## Compiled living origami keeps the player's pure folded paper silhouette without
## slap-on cartoon eyes, treads, or toy parts.
signal compiled(structure_id: String)

const Studio := preload("res://scripts/origami_bench/soul_studio.gd")
const Analyzer := preload("res://scripts/origami_bench/origami_analyzer.gd")
const CONFIG := "res://ai_config.local.json"
const MAX_CACHED := 64

const LOCOMOTION := ["GLIDE", "HOP", "BIPED_WALK", "FLOAT_SWIM", "HOVER_LIFT", "SPIN_WHIRL", "STATIC_STRUCT"]
const ACTIONS := ["FIRE_SHOT", "LIGHT_AURA", "RESONATE_CHIME", "SOUND_RELAY", "WOOD_FLOAT", "WOOD_CARRY"]
const ACTION_ALIASES := {
	"SHOOT_PELLET": "FIRE_SHOT",
	"PUSH_CARRY": "WOOD_CARRY",
	"WATER_EXPAND": "WOOD_FLOAT",
	"CUT_DASH": "SOUND_RELAY",
	"WIND_BLOW": "RESONATE_CHIME",
}
const QUIRKS := ["none", "wobble_left", "wobble_right", "clumsy_hop", "fiery_recoil", "graceful_soar"]

# [locomotion, default action, name, quiet pastoral commentary]
const FORMS := {
	"fire_handlamp":["HOVER_LIFT", "LIGHT_AURA", "手提六角纸灯笼", "暖焰收进六角灯壁，提在手边能把浓雾里的路照得清亮。"],
	"fire_moth":    ["GLIDE", "LIGHT_AURA", "暖光折纸灯蛾", "轻薄火翼洒下微光，循着溪谷方向领你找到河岸石台。"],
	"fire_swallow": ["GLIDE", "FIRE_SHOT", "破藤火燕", "暖焰敛在翼尖，掠过处黑藤退散、灯塔复明。"],
	"fire_lantern": ["HOVER_LIFT", "LIGHT_AURA", "暖月孔明灯", "纸心收着一豆微光，借热流升上夜空唤醒弯月与纸镇。"],
	"fire_lance":   ["HOP", "FIRE_SHOT", "炽焰破藤矢", "多层火纸蓄住余烬，一击即可震裂前方的暗影路障。"],
	"fire_dragon":  ["GLIDE", "FIRE_SHOT", "炽翼火龙", "木脊承风、火翼生暖，折纸长尾掠过溪谷点亮灯塔。"],
	"sound_chime":  ["HOVER_LIFT", "RESONATE_CHIME", "共鸣纸风铃", "古铜折纹轻拢风声，摇响时与远处的金属铃牌温柔共鸣。"],
	"sound_bird":   ["GLIDE", "SOUND_RELAY", "传声纸雀", "沿折痕留下一缕铃音，随清风送到回音深处。"],
	"sound_frog":   ["HOP", "RESONATE_CHIME", "鸣铃声蛙", "褶腿轻蓄再跃，纸声荡开一圈柔和的钟鸣回响。"],
	"sound_moth":   ["GLIDE", "RESONATE_CHIME", "折剪声蝶", "中缝微抬双翼，振翅时把一串清脆纸铃带向高台。"],
	"sound_spinner":["SPIN_WHIRL", "RESONATE_CHIME", "回响纸蜻蜓", "剪开的纸瓣遇风轻转，在林溪间荡开细碎铃波。"],
	"wood_boat":    ["FLOAT_SWIM", "WOOD_FLOAT", "折纸乌篷小船", "竹青阔叶纸面吸水舒展，稳稳浮于溪面划向对岸码头。"],
	"wood_pad":     ["FLOAT_SWIM", "WOOD_FLOAT", "瓦楞荷叶浮垫", "放射状瓦楞叶脉稳稳吸水浮于溪面，可撑筏亦可连缀六叶成桥。"],
	"wood_scissors":["STATIC_STRUCT", "WOOD_CARRY", "锋利叶脉剪刀", "两片竹青阔叶交错成刃，折成后即可剪下树枝作桨并裁开纸翼。"],
	"wood_glider":  ["GLIDE", "WOOD_FLOAT", "清溪纸叶舟", "宽阔柔韧的竹青叶翼吸水即稳，可化作轻盈渡溪叶舟。"],
	"wood_walker":  ["BIPED_WALK", "WOOD_CARRY", "瓦楞浮叶架", "多层叠压的竹青叶脉稳固承托，入水舒展不沉。"],
	"wood_shelter": ["STATIC_STRUCT", "WOOD_CARRY", "青叶浮垫", "以青溪阔叶纸折成平整叶檐，亲水浮稳。"],
}

const SYSTEM_PROMPT := """你是《牧月纸镇》的手工折纸记录官。画风克制、静谧、手工棉纸绘本感。
游戏严格采用纯三属性体系（无重卡坦克/机械风）：
1. fire（火纸）：仅限照明驱影（LIGHT_AURA）与破藤火矢攻击（FIRE_SHOT）。
2. wood（木纸）：仅限浮水渡溪（WOOD_FLOAT）、承重推箱（WOOD_CARRY）与稳态滑翔（GLIDE）。
3. sound（声纸）：仅限远距传声（SOUND_RELAY）与共鸣敲钟/风铃（RESONATE_CHIME）。
请只输出合法 JSON：name（2-6字安静的手工折纸名）、archetype、locomotion、action、quirk、commentary（12-26字克制温柔的绘本短句，禁止感叹号玩笑和机械军工词汇）、easter_egg_title（可空）。living_parts 始终返回空数组 []。"""

var _cache := {}
var _pending := {}


func awaken(nodes: Array, states: Array, stats: Dictionary, offline := false) -> Dictionary:
	var key := structure_id(states)
	var local_only := offline or _offline() or _is_blank(stats)
	var entry := ("local:" if local_only else "live:") + key
	while _pending.has(entry):
		await compiled
	if _cache.has(entry):
		var saved: Dictionary = _cache[entry].duplicate(true)
		saved.cache_hit = true
		saved.ai_latency_ms = 0
		_measure(saved, stats)
		return saved
	_pending[entry] = true
	var parts := summarize(states)
	var png := PackedByteArray()
	if not local_only and FileAccess.file_exists(CONFIG):
		var cfg := _object(FileAccess.get_file_as_string(CONFIG))
		if cfg.get("enabled", false):
			png = await Studio.capture(self, nodes, stats)
	var soul := compile_local(stats, parts) if local_only or png.is_empty() else await compile_async(png, stats, parts)
	soul.structure_id = key
	soul.cache_hit = false
	soul.snapshot_bytes = png.size()
	if _cache.size() >= MAX_CACHED:
		_cache.erase(_cache.keys()[0])
	_cache[entry] = soul.duplicate(true)
	_pending.erase(entry)
	compiled.emit(key)
	return soul


static func _offline() -> bool:
	var args := OS.get_cmdline_user_args()
	return args.has("--offline") or args.has("--qa-m2-offline") or OS.get_cmdline_args().has("--offline")


static func structure_id(states: Array) -> String:
	var structure := []
	for sheet: Dictionary in states:
		var faces := []
		var cuts := []
		var folds := []
		for face: Dictionary in sheet.get("faces", []):
			faces.append([face.verts, face.get("uvs", []), face.layer, face.get("flipped", false)])
		for cut: Dictionary in sheet.get("cuts", []):
			var spans := []
			for span: Dictionary in cut.get("segments", [cut]):
				spans.append([span.a, span.b])
			cuts.append(spans)
		for fold: Dictionary in sheet.get("folds", []):
			folds.append([fold.a, fold.b, fold.get("quality", 0.0)])
		var marks := []
		for stroke: Dictionary in sheet.get("stamps", []):
			marks.append([stroke.a, stroke.b, stroke.gold])
		var component := [faces, cuts, folds, marks, sheet.get("paper_type", "fire"), sheet.get("transform", Transform3D.IDENTITY)]
		var shape: String = sheet.get("paper_shape", "square")
		if shape != "square":
			component.append(shape)
		var lifts: Dictionary = sheet.get("sculpt_angles", {})
		if not lifts.is_empty():
			var hinges := lifts.keys()
			hinges.sort()
			var angles := []
			for hinge in hinges:
				angles.append([int(hinge), roundi(float(lifts[hinge]) / 5.0) * 5])
			component.append(angles)
		structure.append(component)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(var_to_bytes(structure))
	return digest.finish().hex_encode()


static func summarize(states: Array) -> Dictionary:
	var pieces := []
	var cross_folds := 0
	var upright := 0
	var angles := 0
	var side_folds := 0
	for sheet: Dictionary in states:
		var pose: Transform3D = sheet.get("transform", Transform3D.IDENTITY)
		var normal := pose.basis.y.normalized()
		var tilt := rad_to_deg(acos(clampf(absf(normal.y), 0.0, 1.0)))
		if tilt > 69.0:
			upright += 1
		for line: Dictionary in sheet.get("folds", []):
			var axis: Vector2 = (line.b - line.a).normalized()
			if absf(axis.x) > 0.96:
				cross_folds += 1
			elif absf(axis.y) > 0.96:
				side_folds += 1
			else:
				angles += 1
		var bounds := Rect2()
		var first := true
		for face: Dictionary in sheet.get("faces", []):
			for vertex: Vector2 in face.verts:
				if first:
					bounds.position = vertex
					first = false
				bounds = bounds.expand(vertex)
		pieces.append({
			"paper": sheet.get("paper_type", "fire"),
			"paper_shape": sheet.get("paper_shape", "square"),
			"tilt_deg": roundi(tilt),
			"width_cm": snappedf(bounds.size.x * pose.basis.x.length() * 100.0, 0.1),
			"length_cm": snappedf(bounds.size.y * pose.basis.z.length() * 100.0, 0.1),
			"faces": sheet.get("faces", []).size(),
			"folds": sheet.get("folds", []).size(),
			"cuts": sheet.get("cuts", []).size(),
		})
	return {
		"pieces": pieces,
		"cross_folds": cross_folds,
		"upright": upright,
		"diagonal_folds": angles,
		"side_folds": side_folds,
	}


static func allowed_actions_for_mix(mix: Dictionary) -> Array[String]:
	var pool: Array[String] = []
	if float(mix.get("fire", 0.0)) >= 0.08:
		pool.append("LIGHT_AURA")
		pool.append("FIRE_SHOT")
	if float(mix.get("wood", 0.0)) >= 0.08:
		pool.append("WOOD_FLOAT")
		pool.append("WOOD_CARRY")
	if float(mix.get("sound", 0.0)) >= 0.08:
		pool.append("RESONATE_CHIME")
		pool.append("SOUND_RELAY")
	if pool.is_empty():
		pool.append("LIGHT_AURA")
	return pool


static func dominant_property(mix: Dictionary) -> String:
	var best := "fire"
	var score := float(mix.get("fire", 0.0))
	for k in ["wood", "sound"]:
		if float(mix.get(k, 0.0)) > score:
			score = float(mix.get(k, 0.0))
			best = k
	return best


static func _recognize(s: Dictionary, parts: Dictionary) -> String:
	var mix: Dictionary = s.material_mix
	var dom := dominant_property(mix)
	var width := 1.0
	if s.get("projected_bounds") is Rect2:
		var size: Vector2 = s.projected_bounds.size
		width = size.x / maxf(0.001, size.y)
	var cross_folds: int = parts.get("cross_folds", 0)
	var diag_folds: int = parts.get("diagonal_folds", 0)
	var side_folds: int = parts.get("side_folds", 0)

	# Multi-part assemblies (including cross-property emergent builds!)
	if s.part_count > 1:
		if Analyzer.has_dragon_wings(s, diag_folds):
			return "fire_dragon"
		if parts.get("upright", 0) > 0 and mix.wood >= 0.35:
			return "wood_walker"
		if mix.fire >= 0.45:
			return "fire_lance"
		if mix.sound >= 0.45:
			return "sound_bird"
		return "wood_boat" if s.cavity > 0.36 else "wood_walker"

	# Unfolded / cut / 3D-sculpted sheets
	if s.fold_count == 0:
		if Analyzer.is_butterfly(s):
			return "sound_moth" if dom == "sound" else ("fire_swallow" if dom == "fire" else "wood_glider")
		if s.cut_count > 0:
			return "sound_spinner" if dom == "sound" else ("fire_swallow" if dom == "fire" else "wood_glider")
		return "wood_shelter" if dom == "wood" else ("sound_bird" if dom == "sound" else "fire_lantern")

	# Strict Property Domain routing: Material locks the domain, Geometry picks the form!
	match dom:
		"fire":
			if side_folds >= 1 and cross_folds >= 1 and width < 0.85:
				return "fire_handlamp"
			if (side_folds > 0 and diag_folds >= 2 and width < 0.92 and s.spring < 0.28) or (s.cavity > 0.38 and s.aero < 0.55):
				return "fire_lantern"
			if diag_folds >= 3 and width >= 0.82 and s.aero < 0.72:
				return "fire_moth"
			if s.rigidity > 0.62 and s.aero < 0.45:
				return "fire_handlamp"
			return "fire_swallow"
		"sound":
			if s.cut_count >= 2 and s.spring < 0.4:
				return "sound_spinner"
			if (cross_folds >= 2 and s.spring > 0.35) or (s.cut_count > 0 and s.spring > 0.32) or (s.spring > 0.58 and s.aero < 0.67):
				return "sound_frog"
			if s.cut_count > 0:
				return "sound_spinner"
			return "sound_bird"
		"wood":
			if side_folds >= 2 and cross_folds == 0 and diag_folds >= 1 and width < 0.76:
				return "wood_scissors"
			if diag_folds >= 3 and cross_folds >= 1 and absf(width - 1.0) < 0.30 and s.aero < 0.52:
				return "wood_pad"
			if Analyzer.is_dart(s, diag_folds, width):
				return "wood_glider"
			if (width > 1.05 or s.cavity > 0.26) and cross_folds >= 1:
				return "wood_boat"
			if s.aero >= 0.56:
				return "wood_glider"
			if s.rigidity > 0.56 and s.aero < 0.46:
				return "wood_pad"
			return "wood_boat"
	return "fire_swallow"


static func _measure(dna: Dictionary, s: Dictionary) -> void:
	var buff: float = {"quirky": 0.72, "clean": 1.0, "artisan": 1.45}.get(s.craft_tier, 1.0)
	dna.buff_multiplier = buff
	dna.power = (0.62 + 0.38 * s.rigidity) * buff
	dna.lift = (0.34 + 0.76 * s.aero) * buff
	dna.jump = (0.64 + 0.80 * s.spring) * buff
	dna.resonance = (0.58 + 0.62 * float(s.get("resonance", 0.4))) * buff
	dna.cannon_impulse = (3.2 + 4.6 * maxf(s.rigidity, s.aero * 0.85)) * buff
	dna.stability = clampf(0.72 * s.symmetry + 0.28 * s.get("precision", 0.0) - 0.25 * absf(s.get("balance", 0.0)), 0.0, 1.0)


static func _is_blank(stats: Dictionary) -> bool:
	return stats.part_count == 1 and stats.fold_count == 0 and stats.cut_count == 0 and not stats.get("sculpted_3d", false)


static func compile_local(stats: Dictionary, parts_summary: Dictionary) -> Dictionary:
	if stats.is_empty() or not stats.has("material_mix"):
		return {}
	var kind := _recognize(stats, parts_summary)
	var form: Array = FORMS[kind]
	var dom := dominant_property(stats.material_mix)
	var soul := {
		"name": form[2],
		"archetype": kind,
		"property": dom,
		"commentary": form[3],
		"locomotion": form[0],
		"action": form[1],
		"living_parts": [],
		"quirk": "none",
		"easter_egg_title": "",
		"local_physics_hint": form[0],
		"ai_used": false,
		"ai_commentary_used": false,
		"ai_latency_ms": 0,
		"cache_hit": false,
		"snapshot_bytes": 0,
	}
	if _is_blank(stats):
		soul.name = "未折素纸"
		soul.locomotion = "GLIDE"
		soul.local_physics_hint = "GLIDE"
		soul.action = "LIGHT_AURA" if dom == "fire" else ("SOUND_RELAY" if dom == "sound" else "WOOD_FLOAT")
		soul.quirk = "wobble_left"
		soul.commentary = "未留一道折痕的素纸，借夜风轻飘出桌沿。"
	elif stats.symmetry < 0.65 or stats.craft_tier == "quirky":
		soul.quirk = "clumsy_hop" if soul.locomotion == "HOP" else ("wobble_left" if stats.get("balance", 0.0) < 0 else "wobble_right")
		match kind:
			"fire_lance":
				soul.name = "偏芯火矢"
				soul.commentary = "折脊微斜，暖焰依旧指向前方的暗影纸墙。"
			"sound_frog":
				soul.name = "斜褶声蛙"
				soul.commentary = "后腿微偏一寸，落步时仍带出清脆的纸铃回响。"
			"wood_walker":
				soul.name = "微倾浮叶"
				soul.commentary = "叶脉略倾半分，贴着水面仍稳稳浮行。"
			"wood_boat":
				soul.name = "浅舷小叶舟"
				soul.commentary = "一侧船檐稍低，顺着溪水缓波仍能稳稳靠岸。"
			_:
				var side := "左" if soul.quirk == "wobble_left" else "右"
				soul.name = "偏翼纸雀" if dom == "sound" else ("偏翼青叶舟" if dom == "wood" else "偏翼火燕")
				soul.commentary = side + "翼略宽半分，恰好借晚风绕过半道溪湾。"
	elif stats.craft_tier == "artisan":
		if kind == "sound_frog":
			soul.name = "双褶声蛙"
			soul.easter_egg_title = "双褶鸣钟"
		elif kind == "fire_lance":
			soul.quirk = "fiery_recoil"
			soul.easter_egg_title = "炽焰破藤"
		elif soul.locomotion == "GLIDE":
			soul.quirk = "graceful_soar"
			soul.easter_egg_title = "金线御风"
	_measure(soul, stats)
	return soul


static func _object(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) == OK and parser.data is Dictionary:
		return parser.data
	return {}


static func parse_response(content: String) -> Dictionary:
	var start := content.find("{")
	var end := content.rfind("}")
	if start < 0 or end < start:
		return {}
	var result := _object(content.substr(start, end - start + 1))
	if not result.is_empty():
		result.living_parts = []
	return result


static func _words(value: Variant, low: int, high: int, fallback: String) -> String:
	if not value is String:
		return fallback
	var line: String = value.strip_edges().replace("\n", "").replace("\r", "").replace("\t", "")
	if line.length() < low or line.length() > high:
		return fallback
	for i in line.length():
		var code := line.unicode_at(i)
		if code >= 0x3400 and code <= 0x9fff:
			return line
	return fallback


static func _coherent(local: Dictionary, ai: Dictionary, stats: Dictionary) -> Dictionary:
	var soul := local.duplicate(true)
	soul.ai_commentary_used = false
	soul.living_parts = []
	if ai.is_empty():
		return soul
	soul.name = _words(ai.get("name"), 2, 8, local.name)
	var commentary := _words(ai.get("commentary"), 6, 36, "")
	if not commentary.is_empty():
		soul.commentary = commentary
		soul.ai_commentary_used = true
	soul.easter_egg_title = _words(ai.get("easter_egg_title"), 2, 8, "")
	soul.ai_used = true

	var kind: String = ai.archetype if ai.get("archetype") is String and FORMS.has(ai.archetype) else local.archetype
	var move: String = ai.locomotion if ai.get("locomotion") in LOCOMOTION else local.locomotion
	var raw_action: String = str(ai.get("action", local.action))
	raw_action = ACTION_ALIASES.get(raw_action, raw_action)
	var allowed := allowed_actions_for_mix(stats.material_mix)
	var action: String = raw_action if raw_action in allowed else local.action
	var quirk: String = ai.quirk if ai.get("quirk") in QUIRKS else local.quirk

	var sculpted_wings: bool = stats.get("sculpted_dart", false) or Analyzer.is_butterfly(stats)
	if sculpted_wings:
		move = "GLIDE"
	if float(stats.material_mix.get("wood", 0.0)) < 0.08 and move == "FLOAT_SWIM":
		move = local.locomotion
	if stats.symmetry < 0.65 and local.quirk in ["wobble_left", "wobble_right", "clumsy_hop"]:
		quirk = local.quirk

	soul.archetype = kind
	soul.locomotion = move
	soul.action = action
	soul.quirk = quirk
	soul.living_parts = []
	_measure(soul, stats)
	return soul


func compile_async(snapshot_png: PackedByteArray, stats: Dictionary, parts_summary: Dictionary) -> Dictionary:
	var local := compile_local(stats, parts_summary)
	if _offline() or snapshot_png.is_empty() or not FileAccess.file_exists(CONFIG):
		return local
	var cfg := _object(FileAccess.get_file_as_string(CONFIG))
	if not cfg.get("enabled", false):
		return local
	var allowed := allowed_actions_for_mix(stats.material_mix)
	var telemetry := {
		"local_quirk": local.quirk,
		"materials": stats.material_mix,
		"allowed_actions": allowed,
		"parts": parts_summary,
	}
	for key in ["fold_count", "cut_count", "part_count", "symmetry", "aero", "spring", "cavity", "rigidity", "resonance", "craft_tier"]:
		telemetry[key] = stats[key]
	if stats.get("sculpted_3d", false):
		telemetry.sculpt_angle_max = stats.sculpt_angle_max
	var messages := [
		{"role": "system", "content": SYSTEM_PROMPT},
		{"role": "user", "content": [
			{"type": "image_url", "image_url": {"url": "data:image/png;base64," + Marshalls.raw_to_base64(snapshot_png)}},
			{"type": "text", "text": JSON.stringify(telemetry) + "\n请严格在 allowed_actions 内选择能力，并用克制的《牧月纸镇》绘本手工艺口吻命名与点评。\n" +
				JSON.stringify({"archetype": local.archetype, "locomotion": local.locomotion, "action": local.action})}]},
	]
	var start := Time.get_ticks_msec()
	var timeout := maxf(0.1, float(cfg.get("timeout_sec", 5.0)))
	var response := await _post(cfg, messages, timeout)
	var remaining := timeout - (Time.get_ticks_msec() - start) * 0.001
	var fallbacks: Variant = cfg.get("fallbacks", [])
	if response.dna.is_empty() and response.code > 0 and response.code != 429 and remaining > 0.35 and (
			fallbacks is Array and not fallbacks.is_empty() and fallbacks[0] is Dictionary):
		response = await _post(fallbacks[0], messages, remaining)
	var soul := _coherent(local, response.dna, stats)
	soul.ai_latency_ms = Time.get_ticks_msec() - start
	soul.snapshot_bytes = snapshot_png.size()
	return soul


func _post(cfg: Dictionary, messages: Array, timeout: float) -> Dictionary:
	var answer := {"code": 0, "dna": {}}
	if cfg.get("format", "openai_compat") != "openai_compat" or not cfg.get("enabled", true):
		return answer
	for field in ["endpoint", "model", "api_key"]:
		if not cfg.get(field) is String or cfg[field].strip_edges().is_empty():
			return answer
	if not (cfg.endpoint.begins_with("https://") or cfg.endpoint.begins_with("http://")):
		return answer
	var request := HTTPRequest.new()
	request.use_threads = true
	request.timeout = timeout
	request.max_redirects = 0
	request.body_size_limit = 262144
	add_child(request)
	var body := {
		"model": cfg.model,
		"messages": messages,
		"max_tokens": 220,
		"temperature": 0.25,
		"response_format": {"type": "json_object"},
	}
	var headers := PackedStringArray(["Authorization: Bearer " + cfg.api_key, "Content-Type: application/json"])
	var err := request.request(cfg.endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		request.queue_free()
		return answer
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return answer
	answer.code = result[1]
	if answer.code != 200:
		return answer
	var envelope := _object(result[3].get_string_from_utf8())
	var choices: Variant = envelope.get("choices")
	if not choices is Array or choices.is_empty() or not choices[0] is Dictionary:
		return answer
	var message: Variant = choices[0].get("message")
	if message is Dictionary and message.get("content") is String:
		answer.dna = parse_response(message.content)
	return answer
