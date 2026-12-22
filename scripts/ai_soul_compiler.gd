extends Node
## A model may name a soul and choose its abilities. Only local geometry
## supplies their numerical strength, even on a cache hit.
signal compiled(structure_id: String)

const Studio := preload("res://scripts/soul_studio.gd")
const Analyzer := preload("res://scripts/origami_analyzer.gd")
const CONFIG := "res://ai_config.local.json"
const MAX_CACHED := 64
const LOCOMOTION := ["GLIDE","HOP","TREAD_ROLL","BIPED_WALK","FLOAT_SWIM","HOVER_LIFT","SPIN_WHIRL","STATIC_STRUCT"]
const ACTIONS := ["SHOOT_PELLET","PUSH_CARRY","LIGHT_AURA","CUT_DASH","WATER_EXPAND","WIND_BLOW"]
const PARTS := ["paper_treads","paper_cannon","paper_eyes","paper_legs","paper_wings","paper_fins"]
const QUIRKS := ["none","wobble_left","wobble_right","clumsy_hop","fiery_recoil","graceful_soar"]
# [locomotion, default action, essential accessories, name, commentary]
const FORMS := {
	"plane":["GLIDE","CUT_DASH",["paper_wings","paper_eyes"],"风信纸鸢","两道折痕兜住了风，正好替你捎一封信。"],
	"bird":["GLIDE","CUT_DASH",["paper_wings","paper_eyes"],"极羽火燕","翼尖蘸了点火光，飞远些就能点亮那座灯塔。"],
	"dragon":["GLIDE","SHOOT_PELLET",["paper_wings","paper_eyes"],"炽翼纸龙","折起的长尾拨开云朵，嘴里藏着一颗暖烘烘的火星。"],
	"tank":["TREAD_ROLL","SHOOT_PELLET",["paper_treads","paper_cannon"],"炽焰纸铁牛","履带咕噜一转，炮口就忍不住打个火花嗝。"],
	"robot":["BIPED_WALK","PUSH_CARRY",["paper_legs","paper_eyes"],"咔哒盒兵","把小肩膀借给它，再重的纸箱也能挪一挪。"],
	"frog":["HOP","WIND_BLOW",["paper_legs","paper_eyes"],"双褶蹦蹦蛙","后腿里的小弹簧，正在偷偷丈量风铃的高度。"],
	"boat":["FLOAT_SWIM","WATER_EXPAND",["paper_fins","paper_eyes"],"浮月纸篷舟","船舷捧起一汪月色，连水纹都舍不得散开。"],
	"lantern":["HOVER_LIFT","LIGHT_AURA",["paper_eyes"],"暖月灯笼","肚子里留了一小团暖光，它想分给对岸的人家。"],
	"spinner":["SPIN_WHIRL","WIND_BLOW",["paper_wings","paper_eyes"],"旋风纸蜻蜓","剪开的纸瓣刚遇见风，就跳起了圆舞曲。"],
	"creature":["STATIC_STRUCT","PUSH_CARRY",["paper_eyes"],"安眠纸堡","稳稳撑起一方屋檐，等小纸灵来这里歇脚。"]
}
const SYSTEM_PROMPT := """你是《牧月纸镇》的折纸工匠。玩家给你同一件作品的俯视、斜视、侧视图和几何读数。先看轮廓、折向和部件如何相连，再想象它在纸谷能做什么。右下角是火纸、水纸、重卡纸的用量，不代表生物种类。请只交付一个合法 JSON 对象。
从画面寻找能实际使用的结构，纸谷的玩法如下：
· 掠过小溪的飞机、燕子、飞龙用 GLIDE。歪翼会飞偏，较低的 symmetry 会拉低 aero。LIGHT_AURA 能照亮灯塔，CUT_DASH 能破风。FLOAT_SWIM 表示有船舷、鳍或蹼的水中划行。
· 左右两条履带夹着车身，上面有细长、仰起的炮管，常见组合是 tank、TREAD_ROLL、SHOOT_PELLET。只有 SHOOT_PELLET 能从炮口发射纸弹击破积木墙。
· 直立躯干配方脑袋、双臂或双脚，常见组合是 robot、BIPED_WALK、PUSH_CARRY。PUSH_CARRY 可以用手推箱子压下机关。
· 褶腿青蛙用 HOP，灯笼用 HOVER_LIFT，旋翼用 SPIN_WHIRL，纸屋可用 STATIC_STRUCT。WATER_EXPAND 鼓起船身，WIND_BLOW 扇出一阵风。
外形、移动和绝活可以自由组合。几何建议仅用于辨认不清的部分。看见混搭创意时以图为准。例如重卡长身和后掠火纸翼可以是 dragon + GLIDE + SHOOT_PELLET，直升机可用 SPIN_WHIRL + SHOOT_PELLET，蛙坦克可用 HOP + SHOOT_PELLET。不能只凭纸材或件数认成坦克。
命名像绘本小伙伴，借拟声词、折痕、形状取名，避免“火焰守护者”“火焰守卫”等套话。灵感：歪炮纸铁牛、咔哒盒兵、扑棱歪尾燕、双褶蹦蹦蛙、浮月纸篷舟、炽翼纸飞龙、旋风纸蜻蜓。commentary 用一句约 15 至 24 字的俏皮中文，写出看得见的小动作，不复述数值。例：“翅尖一边高一边低，绕个弯也能捎来月亮。” 不输出能力数值。
返回字段 name、archetype、locomotion、action、living_parts、quirk、commentary、easter_egg_title。name 2-10 字，commentary 6-44 字，easter_egg_title 2-8 字或空串。
archetype 可选 tank/robot/plane/frog/boat/lantern/bird/dragon/spinner/creature。living_parts 是数组，按造型挑选 paper_eyes、paper_wings、paper_cannon、paper_treads、paper_legs、paper_fins。quirk 可选 none/wobble_left/wobble_right/clumsy_hop/fiery_recoil/graceful_soar。symmetry < 0.65 保留 local_quirk。单片 fire >= 0.8 且 aero >= 0.55 不可选 FLOAT_SWIM。"""

var _cache := {}
var _pending := {}

func awaken(nodes: Array, states: Array, stats: Dictionary, offline := false) -> Dictionary:
	var key := structure_id(states)
	# The blank sheet is a scripted encounter, even with live appraisal enabled.
	var local_only := offline or _offline() or _is_blank(stats)
	var entry := ("local:" if local_only else "live:")+key
	while _pending.has(entry):
		await compiled
	if _cache.has(entry):
		var saved: Dictionary = _cache[entry].duplicate(true)
		saved.cache_hit = true
		saved.ai_latency_ms = 0
		_measure(saved,stats)
		return saved
	_pending[entry] = true
	var parts := summarize(states)
	var png := PackedByteArray()
	if not local_only:
		png = await Studio.capture(self,nodes,stats)
	var soul := compile_local(stats,parts) if local_only or png.is_empty() else await compile_async(png,stats,parts)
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
	# Exclude curl history, temporary mesh, GPU objects and input/guide IDs.
	# Ordered components avoid depending on Dictionary insertion order.
	var structure := []
	for sheet: Dictionary in states:
		var faces := []
		var cuts := []
		var folds := []
		for face: Dictionary in sheet.get("faces",[]):
			faces.append([face.verts,face.get("uvs",[]),face.layer,face.get("flipped",false)])
		for cut: Dictionary in sheet.get("cuts",[]):
			var spans := []
			for span: Dictionary in cut.get("segments",[cut]):
				spans.append([span.a,span.b])
			cuts.append(spans)
		for fold: Dictionary in sheet.get("folds",[]):
			folds.append([fold.a,fold.b,fold.get("quality",0.0)])
		var marks := []
		for stroke: Dictionary in sheet.get("stamps",[]):
			marks.append([stroke.a,stroke.b,stroke.gold])
		var component := [faces,cuts,folds,marks,sheet.get("paper_type","fire"),sheet.get("transform",Transform3D.IDENTITY)]
		# Square was the only stock in v1. Its implicit tag keeps existing
		# Codex records and personal bests addressable by the same ID.
		var shape: String = sheet.get("paper_shape","square")
		if shape != "square":
			component.append(shape)
		var lifts: Dictionary = sheet.get("sculpt_angles", {})
		if not lifts.is_empty():
			# Drag order must not change the identity. Permanent creases use
			# negative IDs, so keep the sign when sorting the hinge keys.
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
		var pose: Transform3D = sheet.get("transform",Transform3D.IDENTITY)
		var normal := pose.basis.y.normalized()
		var tilt := rad_to_deg(acos(clampf(absf(normal.y),0.0,1.0)))
		if tilt > 69.0:
			upright += 1
		for line: Dictionary in sheet.get("folds",[]):
			var axis: Vector2 = (line.b-line.a).normalized()
			if absf(axis.x)>.96:
				cross_folds += 1
			elif absf(axis.y)>.96:
				side_folds += 1
			else:
				angles += 1
		var bounds := Rect2()
		var first := true
		for face: Dictionary in sheet.get("faces",[]):
			for vertex: Vector2 in face.verts:
				if first:
					bounds.position = vertex
					first = false
				bounds = bounds.expand(vertex)
		pieces.append({"paper":sheet.get("paper_type","fire"),"paper_shape":sheet.get("paper_shape","square"),
			"tilt_deg":roundi(tilt),
			"width_cm":snappedf(bounds.size.x*pose.basis.x.length()*100.,.1),
			"length_cm":snappedf(bounds.size.y*pose.basis.z.length()*100.,.1),
			"faces":sheet.get("faces",[]).size(),"folds":sheet.get("folds",[]).size(),"cuts":sheet.get("cuts",[]).size()})
	return {"pieces":pieces,"cross_folds":cross_folds,"upright":upright,"diagonal_folds":angles,"side_folds":side_folds}

static func _recognize(s: Dictionary, parts: Dictionary) -> String:
	var material: Dictionary = s.material_mix
	var width := 1.0
	if s.get("projected_bounds") is Rect2:
		var size: Vector2 = s.projected_bounds.size
		width = size.x/maxf(.001,size.y)
	if s.part_count > 1:
		# Folded wings provide a geometric reason to recognize a flying
		# assembly before its upright tail or mixed paper suggests a vehicle.
		if Analyzer.has_dragon_wings(s,parts.get("diagonal_folds",0)):
			return "dragon"
		if parts.get("upright",0)>0 or s.get("predicted_form")=="工匠纸偶":
			return "robot"
		if material.cardstock>.12 and material.fire>.08:
			return "tank"
		if material.water>.42:
			return "boat"
		return "creature"
	if s.fold_count == 0:
		if Analyzer.is_butterfly(s):
			return "bird"
		return "spinner" if s.cut_count>0 else "creature"
	if s.cut_count>=2 and s.spring<.4:
		return "spinner"
	if Analyzer.is_dart(s,parts.get("diagonal_folds",0),width):
		return "plane"
	# Paired, transverse hinges can spring even on an uncut sheet.
	var cross_folds: int = parts.get("cross_folds",0)
	if (cross_folds>=2 and s.spring>.36) or (s.cut_count>0 and s.spring>.33) or (s.spring>.62 and s.aero<.67):
		return "frog"
	if s.cut_count>0:
		return "spinner"
	if material.cardstock>.65 and s.aero<.52:
		return "creature"
	if material.water>.50 and (width>1.08 or s.cavity>.27) and cross_folds>=1:
		return "boat"
	if (parts.get("side_folds",0)>0 and parts.get("diagonal_folds",0)>=2 and width<.9 and s.spring<.26) or (s.cavity>.38 and s.aero<.55):
		return "lantern"
	return "bird" if s.craft_tier=="artisan" else "plane"

static func _measure(dna: Dictionary, s: Dictionary) -> void:
	var buff: float = {"quirky":.72,"clean":1.0,"artisan":1.45}.get(s.craft_tier,1.0)
	dna.buff_multiplier = buff
	dna.power = (.62+.38*s.rigidity)*buff
	dna.lift = (.34+.76*s.aero)*buff
	dna.jump = (.64+.80*s.spring)*buff
	dna.cannon_impulse = (2.6+4.4*s.rigidity)*buff
	dna.stability = clampf(.72*s.symmetry+.28*s.get("precision",0.0)-.25*absf(s.get("balance",0.0)),0.,1.)

static func _is_blank(stats: Dictionary) -> bool:
	return stats.part_count == 1 and stats.fold_count == 0 and stats.cut_count == 0 and not stats.get("sculpted_3d",false)

static func compile_local(stats: Dictionary, parts_summary: Dictionary) -> Dictionary:
	var kind := _recognize(stats,parts_summary)
	var form: Array = FORMS[kind]
	var soul := {"name":form[3],"archetype":kind,"commentary":form[4],"locomotion":form[0],"action":form[1],
		"living_parts":form[2].duplicate(),"quirk":"none","easter_egg_title":"","local_physics_hint":form[0],
		"ai_used":false,"ai_commentary_used":false,"ai_latency_ms":0,"cache_hit":false,"snapshot_bytes":0}
	if _is_blank(stats):
		soul.name = "逃跑空白纸"
		soul.locomotion = "GLIDE"
		soul.local_physics_hint = "GLIDE"
		soul.action = "WIND_BLOW"
		soul.quirk = "wobble_left"
		soul.commentary = "还没来得及折呢，我就先借晚风溜出来透气啦！"
	elif Analyzer.is_butterfly(stats):
		soul.name = "月溪纸蝶"
		soul.commentary = "沿着中缝一抬翅，就把溪里的月亮剪成了两半。"
	elif stats.symmetry<.65 or stats.craft_tier=="quirky":
		soul.quirk = "clumsy_hop" if kind=="frog" else ("wobble_left" if stats.get("balance",0.)<0 else "wobble_right")
		match kind:
			"tank":
				soul.name = "歪炮纸铁牛"
				soul.commentary = "炮管歪了半寸，但吐出的小火豆依旧气势十足！"
			"frog":
				soul.name = "扑通歪脚蛙"
				soul.commentary = "两条后腿没商量好，一蹦就坐进了荷花里。"
			"robot":
				soul.name = "踢踏盒兵"
				soul.commentary = "一只纸靴慢半拍，推着箱子也能跳踢踏舞。"
			"boat":
				soul.name = "摇摇月牙舟"
				soul.commentary = "一边船舷低了些，正好捞起水里的小月亮。"
			"plane","bird":
				soul.name = "扑棱歪尾燕"
				var side := "左" if soul.quirk=="wobble_left" else "右"
				soul.commentary = side+"边多兜了一点风，恰好能绕个可爱的弯。"
	elif stats.craft_tier=="artisan":
		if kind=="frog":
			soul.name = "双褶响蛙"
			soul.easter_egg_title = "双褶跃泉"
		elif kind=="tank":
			soul.quirk = "fiery_recoil"
		elif soul.locomotion=="GLIDE":
			soul.quirk = "graceful_soar"
			soul.easter_egg_title = "金羽逐月"
	_measure(soul,stats)
	return soul

static func _object(text: String) -> Dictionary:
	# JSON.parse_string logs malformed input. Never log untrusted responses
	# or config text, including in error and timeout paths.
	var parser := JSON.new()
	if parser.parse(text)==OK and parser.data is Dictionary:
		return parser.data
	return {}

static func parse_response(content: String) -> Dictionary:
	var start := content.find("{")
	var end := content.rfind("}")
	if start<0 or end<start:
		return {}
	var result := _object(content.substr(start,end-start+1))
	var raw: Variant = result.get("living_parts",[])
	if raw is String:
		raw=Array(raw.replace("|",",").replace("，",",").split(",",false))
	var parts: Array[String] = []
	if raw is Array:
		for item in raw:
			if item is String:
				var part: String = item.strip_edges()
				if part in PARTS and not parts.has(part):
					parts.append(part)
	if not result.is_empty():
		result.living_parts = parts
	return result

static func _words(value: Variant, low: int, high: int, fallback: String) -> String:
	if not value is String:
		return fallback
	var line: String = value.strip_edges().replace("\n","").replace("\r","").replace("\t","")
	if line.length()<low or line.length()>high:
		return fallback
	for i in line.length():
		var code := line.unicode_at(i)
		if code>=0x3400 and code<=0x9fff:
			return line
	return fallback

static func _coherent(local: Dictionary, ai: Dictionary, stats: Dictionary) -> Dictionary:
	var soul := local.duplicate(true)
	soul.ai_commentary_used = false
	if ai.is_empty():
		return soul
	soul.name = _words(ai.get("name"),2,10,local.name)
	var commentary := _words(ai.get("commentary"),6,44,"")
	if not commentary.is_empty():
		soul.commentary = commentary
		soul.ai_commentary_used = true
	soul.easter_egg_title = _words(ai.get("easter_egg_title"),2,8,"")
	soul.ai_used = true
	var kind: String = ai.archetype if ai.get("archetype") is String and FORMS.has(ai.archetype) else local.archetype
	var move: String = ai.locomotion if ai.get("locomotion") in LOCOMOTION else local.locomotion
	var action: String = ai.action if ai.get("action") in ACTIONS else local.action
	var quirk: String = ai.quirk if ai.get("quirk") in QUIRKS else local.quirk
	# Appearance, movement and action are independent creative decisions.
	# A raised pair of cut wings or the tapered folded dart provides its
	# own flight surfaces. The AI still chooses the creature and action.
	var dart: bool = stats.part_count==1 and stats.aero>=.55 and stats.material_mix.fire>=.8
	var sculpted_wings: bool = stats.get("sculpted_dart",false) or Analyzer.is_butterfly(stats)
	if sculpted_wings or (dart and move=="FLOAT_SWIM"):
		move = "GLIDE"
	if stats.symmetry<.65 and local.quirk in ["wobble_left","wobble_right","clumsy_hop"]:
		quirk = local.quirk
	var accessories: Array = local.living_parts.duplicate()
	var raw_parts: Variant = ai.get("living_parts")
	if raw_parts is Array:
		accessories = []
		for part in raw_parts:
			if part is String and part in PARTS and not accessories.has(part):
				accessories.append(part)
	soul.archetype = kind
	soul.locomotion = move
	soul.action = action
	soul.quirk = quirk
	soul.living_parts = accessories
	_measure(soul,stats)
	return soul

func compile_async(snapshot_png: PackedByteArray, stats: Dictionary, parts_summary: Dictionary) -> Dictionary:
	var local := compile_local(stats,parts_summary)
	if _offline() or snapshot_png.is_empty() or not FileAccess.file_exists(CONFIG):
		return local
	var cfg := _object(FileAccess.get_file_as_string(CONFIG))
	if not cfg.get("enabled",false):
		return local
	var telemetry := {"local_quirk":local.quirk,"materials":stats.material_mix,"parts":parts_summary}
	for key in ["fold_count","cut_count","part_count","symmetry","aero","spring","cavity","rigidity","craft_tier"]:
		telemetry[key] = stats[key]
	if stats.get("sculpted_3d",false):
		telemetry.sculpt_angle_max = stats.sculpt_angle_max
	var messages := [
		{"role":"system","content":SYSTEM_PROMPT},
		{"role":"user","content":[
			{"type":"image_url","image_url":{"url":"data:image/png;base64,"+Marshalls.raw_to_base64(snapshot_png)}},
			{"type":"text","text":JSON.stringify(telemetry)+"\n按图辨认，核对下面的几何建议。若符合画面，保留这些功能并创作独特的名字和点评；若图像有不同创意，请自由改选。\n"+
				JSON.stringify({"archetype":local.archetype,"locomotion":local.locomotion,
					"action":local.action,"living_parts":local.living_parts})}]}]
	var start := Time.get_ticks_msec()
	var timeout := maxf(.1,float(cfg.get("timeout_sec",5.0)))
	var response := await _post(cfg,messages,timeout)
	# A timeout, connection failure or rate limit must never fan out to
	# another provider. An optional model shares the original time budget.
	var remaining := timeout-(Time.get_ticks_msec()-start)*.001
	var fallbacks: Variant = cfg.get("fallbacks",[])
	if response.dna.is_empty() and response.code>0 and response.code!=429 and remaining>.35 and (
			fallbacks is Array and not fallbacks.is_empty() and fallbacks[0] is Dictionary):
		response = await _post(fallbacks[0],messages,remaining)
	var soul := _coherent(local,response.dna,stats)
	soul.ai_latency_ms = Time.get_ticks_msec()-start
	soul.snapshot_bytes = snapshot_png.size()
	return soul

func _post(cfg: Dictionary, messages: Array, timeout: float) -> Dictionary:
	var answer := {"code":0,"dna":{}}
	if cfg.get("format","openai_compat")!="openai_compat" or not cfg.get("enabled",true):
		return answer
	for field in ["endpoint","model","api_key"]:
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
	var body := {"model":cfg.model,"messages":messages,"max_tokens":240,
		"temperature":.3,"response_format":{"type":"json_object"}}
	var headers := PackedStringArray(["Authorization: Bearer "+cfg.api_key,"Content-Type: application/json"])
	var err := request.request(cfg.endpoint,headers,HTTPClient.METHOD_POST,JSON.stringify(body))
	if err!=OK:
		request.queue_free()
		return answer
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0]!=HTTPRequest.RESULT_SUCCESS:
		return answer
	answer.code = result[1]
	if answer.code!=200:
		return answer
	var envelope := _object(result[3].get_string_from_utf8())
	var choices: Variant = envelope.get("choices")
	if not choices is Array or choices.is_empty() or not choices[0] is Dictionary:
		return answer
	var message: Variant = choices[0].get("message")
	if message is Dictionary and message.get("content") is String:
		answer.dna = parse_response(message.content)
	return answer
