extends RefCounted
## Up to eight pinned works. The JSON remains readable, while a compressed
## native Variant preserves polygon winding, UVs, typed vectors and exact hinge angles.
const Sheet := preload("res://scripts/paper_sheet.gd")
const FILE := "user://origami_codex.json"
const QA_FILE := "user://m2_qa_codex.json"
const MEDALS := ["初醒折灵","歪翼奇迹","极羽御风者","双褶跃泉","纸镇军工学家","工匠筑偶师","金线宗师"]
const LIMIT := 8
const MAX_BYTES := 64 * 1024 * 1024
var entries: Array = []
var achievements := {}
var _file: String

func _init(test := false, fresh := false) -> void:
	_file = QA_FILE if test else FILE
	for title in MEDALS:
		achievements[title] = false
	if fresh or not FileAccess.file_exists(_file):
		return
	var doc := JSON.new()
	if doc.parse(FileAccess.get_file_as_string(_file)) != OK or not doc.data is Dictionary:
		return
	var saved: Dictionary = doc.data
	if saved.get("version") != 1:
		return
	var unlocked: Variant = saved.get("achievements")
	if unlocked is Dictionary:
		for key in MEDALS:
			achievements[key] = unlocked.get(key, false) == true
	var items: Variant = saved.get("entries")
	if items is Array:
		for item in items:
			if item is Dictionary and item.has_all(["id","name","commentary","tier_name","best_distance","best_height","objectives","size","paper"]) and item.objectives is Array:
				entries.append(item)
				if entries.size() == LIMIT:
					break

func _commit() -> bool:
	var output := FileAccess.open(_file+".new", FileAccess.WRITE)
	if output == null:
		return false
	output.store_string(JSON.stringify({"version":1,"achievements":achievements,"entries":entries},"\t"))
	output.flush()
	var result := output.get_error()
	output.close()
	return result == OK and DirAccess.rename_absolute(ProjectSettings.globalize_path(_file+".new"),
		ProjectSettings.globalize_path(_file)) == OK

func award(soul: Dictionary, stats: Dictionary, distance: float, goals: Dictionary) -> Array:
	var earned: Array = []
	var conditions := [true, stats.craft_tier=="quirky" and distance>3.0,
		goals.lighthouse_lit, goals.chime_rung,
		goals.wall_breached and (soul.archetype=="tank" or soul.action=="SHOOT_PELLET"),
		goals.switch_activated and (soul.archetype=="robot" or soul.action=="PUSH_CARRY"),
		stats.craft_tier=="artisan"]
	for i in conditions.size():
		var medal: String = MEDALS[i]
		if conditions[i] and not achievements[medal]:
			achievements[medal] = true
			earned.append(medal)
	if not earned.is_empty() and not _commit():
		return ["手账写入失败"]
	return earned

func find_work(id: String) -> int:
	for i in entries.size():
		if entries[i].id == id:
			return i
	return -1

func pin(soul: Dictionary, stats: Dictionary, work: Dictionary, distance: float, height: float, goals: Dictionary) -> bool:
	var raw := var_to_bytes(work)
	if raw.size()>MAX_BYTES:
		return false
	var index := find_work(soul.structure_id)
	var record: Dictionary = entries.pop_at(index) if index>=0 else {"objectives":[],"best_distance":0.0,"best_height":0.0}
	record.merge({"id":soul.structure_id,"name":soul.name,"commentary":soul.commentary,
		"tier_name":stats.tier_name,"archetype":soul.archetype,"ai_used":soul.ai_used,
		"paper":Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD)),"size":raw.size()},true)
	entries.push_front(record)
	if entries.size()>LIMIT:
		entries.pop_back()
	_improve(record, distance, height, goals)
	return _commit()

func update_best(id: String, distance: float, height: float, goals: Dictionary) -> void:
	var i := find_work(id)
	if i>=0 and _improve(entries[i], distance, height, goals):
		_commit()

func _improve(record: Dictionary, distance: float, height: float, goals: Dictionary) -> bool:
	var changed: bool = distance>record.best_distance or height>record.best_height
	record.best_distance = maxf(record.best_distance,distance)
	record.best_height = maxf(record.best_height,height)
	for key in goals:
		if goals[key] and key not in record.objectives:
			record.objectives.append(key)
			changed = true
	return changed

func recall(index: int) -> Dictionary:
	if index<0 or index>=entries.size():
		return {}
	var item: Dictionary = entries[index]
	var raw_size := int(item.size)
	if raw_size<1 or raw_size>MAX_BYTES or not item.paper is String:
		return {}
	var packed := Marshalls.base64_to_raw(item.paper)
	if packed.is_empty():
		return {}
	var raw := packed.decompress(raw_size,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=raw_size:
		return {}
	# bytes_to_var never instantiates objects or runs code from a save.
	var work: Variant = bytes_to_var(raw)
	if not work is Dictionary:
		return {}
	if work.has("sheet") and _is_sheet(work.sheet):
		return work
	if work.get("records") is Array and work.records.size() in range(1,6) and work.has_all(["auto","selected"]):
		for p in work.records:
			if not p is Dictionary or not p.has_all(["state","position","yaw","tilt","scale"]) or not p.position is Vector3 or not _is_sheet(p.state):
				return {}
		return work
	return {}

func _is_sheet(state: Variant) -> bool:
	if not state is Dictionary or not state.has_all(["faces","cuts","folds","paper_type"]):
		return false
	if not state.faces is Array or state.faces.is_empty() or state.paper_type not in ["fire","water","cardstock"]:
		return false
	# Normalize each sheet, including parts which assemblies reuse directly
	# from their saved dictionary without resnapshotting a live PaperSheet.
	var shape: Variant = state.get("paper_shape","square")
	if shape not in ["square","a4"]:
		return false
	var stock := Sheet.stock_extents(shape)
	var extents: Variant = state.get("half_extents",stock)
	if not extents is Vector2 or not stock.is_equal_approx(extents):
		return false
	var lifts: Variant = state.get("sculpt_angles", {})
	if not lifts is Dictionary:
		return false
	var normalized := {}
	for hinge in lifts:
		if not (hinge is int or (hinge is String and hinge.is_valid_int())) or int(hinge) == 0:
			return false
		var angle: Variant = lifts[hinge]
		if not (angle is float or angle is int) or not is_finite(angle) or angle < 0.0 or angle > 165.0:
			return false
		if angle >= 0.5:
			normalized[int(hinge)] = float(angle)
	state.sculpt_angles = normalized
	state.paper_shape = shape
	state.half_extents = stock
	return true
