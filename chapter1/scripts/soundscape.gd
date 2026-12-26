extends RefCounted
## 《牧月纸镇》第一章 · 实录 CC0 空间声场、关键节点弱音钢琴点彩与火/水两段式纸艺反馈管理器

const BASE := "res://assets/audio/"

const LOOP_FILES := [
    "amb_hearth_fire",
    "amb_paper_room",
    "amb_night_wind_paper_leaves",
    "amb_tree_paper_foliage",
    "amb_creek_flow",
    "amb_creek_dock_lap",
    "amb_night_crickets",
    "amb_paper_lantern_sway",
    "amb_window_whisper_pages",
    "amb_window_lullaby_hum",
]

const ONESHOT_FILES := [
    "amb_owl_distant",
    "amb_nightingale_far",
    "mus_felt_sparse_01",
    "mus_felt_sparse_02",
    "mus_felt_sparse_03",
    "mus_stinger_01_door_moon",
    "mus_stinger_02_lantern_unveil",
    "mus_stinger_03_river_crossing",
    "sfx_acquire_fire_paper",
    "sfx_acquire_water_paper",
    "sfx_hint_fire",
    "sfx_hint_water",
    "sfx_manual_unlock_fire",
    "sfx_manual_unlock_water",
    "sfx_paper_unseal",
    "sfx_paper_touch",
    "sfx_paper_bend",
    "sfx_paper_peek_chime",
    "sfx_paper_crease_iron",
    "sfx_origami_pop_fire",
    "sfx_origami_pop_water",
    "sfx_paper_undo",
    "sfx_quilt_push",
    "sfx_quilt_settle",
    "sfx_step_wood_01",
    "sfx_step_wood_02",
    "sfx_step_wood_03",
    "sfx_step_wood_04",
    "sfx_step_grass_01",
    "sfx_step_grass_02",
    "sfx_step_grass_03",
    "sfx_step_grass_04",
    "sfx_step_lotus_pad",
    "sfx_jump_takeoff",
    "sfx_jump_land_wood",
    "sfx_jump_land_grass",
    "sfx_door_latch_open",
    "sfx_gather_fire_wisps",
    "sfx_pluck_leaf",
    "sfx_scissors_snip",
    "sfx_water_inflate",
    "sfx_oar_stroke_01",
    "sfx_oar_stroke_02",
    "sfx_oar_stroke_03",
    "sfx_ui_card_equip",
    "sfx_journal_open",
    "sfx_journal_flip",
    "sfx_journal_close",
    "sfx_item_place",
    "sfx_item_pickup",
    "sfx_dialogue_cue",
]

var host: Node3D
var enabled := false
var root: Node3D
var streams := {}
var players_2d := []
var players_3d := []

# 持续环境声节点
var wind_2d: AudioStreamPlayer
var hearth_3d: AudioStreamPlayer3D
var room_3d: AudioStreamPlayer3D
var broadleaf_3d: AudioStreamPlayer3D
var pine_3d: AudioStreamPlayer3D
var creek_3d: AudioStreamPlayer3D
var dock_3d: AudioStreamPlayer3D
var crickets_w_3d: AudioStreamPlayer3D
var crickets_e_3d: AudioStreamPlayer3D
var lantern_w_3d: AudioStreamPlayer3D
var lantern_e_3d: AudioStreamPlayer3D
var window_whisper_3d: AudioStreamPlayer3D
var window_hum_3d: AudioStreamPlayer3D
var wildlife_3d: AudioStreamPlayer3D

# 音乐点彩与稀疏泛音状态
var music_player: AudioStreamPlayer
var stinger_played := {"door": false, "lantern": false, "river": false}
var pending_stinger := ""
var pending_stinger_delay := 0.0
var stinger_cooldown := 0.0
var sparse_timer := 15.5
var sparse_idx := 0
var wildlife_timer := 11.0

# 轮播索引（避免连续相同采样产生机械感）
var last_wood_idx := -1
var last_grass_idx := -1
var last_oar_idx := -1
var last_reward_tm := -10.0
var rng := RandomNumberGenerator.new()
var play_log := []

func setup(owner_node: Node3D) -> void:
    host = owner_node
    rng.seed = 20261221
    if DisplayServer.get_name() == "headless":
        enabled = false
        return
    root = Node3D.new()
    root.name = "PaperWorldSoundscape"
    host.add_child(root)

    for id: String in LOOP_FILES:
        var p: String = BASE + id + ".ogg"
        if ResourceLoader.exists(p):
            var s: AudioStream = load(p)
            if s is AudioStreamOggVorbis:
                s.loop = true
            streams[id] = s
    for id: String in ONESHOT_FILES:
        var p: String = BASE + id + ".ogg"
        if ResourceLoader.exists(p):
            var s: AudioStream = load(p)
            if s is AudioStreamOggVorbis:
                s.loop = false
            streams[id] = s

    enabled = not streams.is_empty()
    if not enabled:
        return

    # 1. 户外全局夜风与卡纸林叶立体底声（随室内遮蔽自动衰减）
    wind_2d = AudioStreamPlayer.new()
    wind_2d.name = "Amb_NightWindPaperLeaves"
    wind_2d.stream = streams.get("amb_night_wind_paper_leaves")
    wind_2d.volume_db = -24.0
    root.add_child(wind_2d)
    wind_2d.play()
    players_2d.append(wind_2d)

    # 2. 弱音钢琴点彩专用立体声通道（平时留白，关键节点单次点彩）
    music_player = AudioStreamPlayer.new()
    music_player.name = "Mus_FeltPianoStinger"
    music_player.volume_db = -5.5
    root.add_child(music_player)
    players_2d.append(music_player)

    # 3. 室内3D声源：一楼壁炉实录木柴纸火 & 纸屋静谧空气底声
    hearth_3d = _spawn_3d("Amb3D_HearthFire", "amb_hearth_fire", Vector3(-1.15, 0.81, 12.95), 2.8, 11.5, 1.5, 0.0, 4800.0)
    room_3d = _spawn_3d("Amb3D_PaperRoom", "amb_paper_room", Vector3(-1.85, 2.05, 14.35), 4.2, 11.0, -11.5, -9.5, 2600.0)

    # 4. 森林与溪流3D声源：阔叶纸树枝叶、西侧松林、动态溪面线、栈桥浅滩、草甸夜虫
    broadleaf_3d = _spawn_3d("Amb3D_BroadleafPaperTree", "amb_tree_paper_foliage", Vector3(3.65, 1.85, 2.25), 2.4, 10.5, -7.5, -5.0, 4600.0)
    pine_3d = _spawn_3d("Amb3D_WestPineFoliage", "amb_tree_paper_foliage", Vector3(-6.2, 2.1, 6.4), 2.8, 12.0, -9.5, -7.0, 4200.0)
    creek_3d = _spawn_3d("Amb3D_CreekFlowLine", "amb_creek_flow", Vector3(0.0, 0.05, -7.0), 4.2, 22.0, -5.5, -3.5, 5000.0)
    dock_3d = _spawn_3d("Amb3D_DockShallows", "amb_creek_dock_lap", Vector3(2.22, 0.05, -2.35), 1.9, 8.5, -7.5, -5.0, 4500.0)
    crickets_w_3d = _spawn_3d("Amb3D_MeadowCricketsW", "amb_night_crickets", Vector3(-4.4, 0.35, 6.8), 2.4, 13.0, -12.5, -9.5, 4800.0)
    crickets_e_3d = _spawn_3d("Amb3D_MeadowCricketsE", "amb_night_crickets", Vector3(4.8, 0.35, 5.4), 2.4, 13.0, -13.0, -10.0, 4800.0)

    # 5. 新山底纸镇（TOWN_ANCHOR=(6.8, 0, -40.4)）临河码头灯柱与亮暖光纸屋窗后闭户窃语翻书/轻哼
    lantern_w_3d = _spawn_3d("Amb3D_TownLanternW", "amb_paper_lantern_sway", Vector3(-0.6, 2.2, -16.8), 2.0, 10.5, -6.5, -4.5, 3600.0)
    lantern_e_3d = _spawn_3d("Amb3D_TownLanternE", "amb_paper_lantern_sway", Vector3(4.8, 2.6, -18.5), 2.0, 10.5, -6.5, -4.5, 3600.0)
    window_whisper_3d = _spawn_3d("Amb3D_CottageWindowWhispers", "amb_window_whisper_pages", Vector3(16.7, 4.5, -31.0), 1.2, 6.2, -9.5, -13.5, 1480.0)
    window_whisper_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
    window_hum_3d = _spawn_3d("Amb3D_CottageWindowLullaby", "amb_window_lullaby_hum", Vector3(5.6, 3.8, -29.5), 1.2, 6.2, -14.5, -17.5, 1420.0)
    window_hum_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE

    # 6. 远林动态夜鸟（破雾前猫头鹰 / 破雾后夜莺）移动3D点声源
    wildlife_3d = AudioStreamPlayer3D.new()
    wildlife_3d.name = "Amb3D_DistantNightWildlife"
    wildlife_3d.unit_size = 5.5
    wildlife_3d.max_distance = 36.0
    wildlife_3d.max_db = -6.0
    wildlife_3d.panning_strength = 0.82
    wildlife_3d.attenuation_filter_cutoff_hz = 3200.0
    root.add_child(wildlife_3d)
    players_3d.append(wildlife_3d)

func _spawn_3d(node_name: String, stream_id: String, pos: Vector3, u_size: float, max_d: float, vol_db: float, ceil_db: float, lp_hz: float) -> AudioStreamPlayer3D:
    var p := AudioStreamPlayer3D.new()
    p.name = node_name
    p.stream = streams.get(stream_id)
    p.position = pos
    p.unit_size = u_size
    p.max_distance = max_d
    p.volume_db = vol_db
    p.max_db = ceil_db
    p.panning_strength = 0.80
    p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    p.attenuation_filter_cutoff_hz = lp_hz
    root.add_child(p)
    if p.stream != null:
        p.play(rng.randf_range(0.0, maxf(0.1, p.stream.get_length() * 0.7)))
    players_3d.append(p)
    return p

func play(id: String, db: float = -5.0, pitch: float = 1.0) -> void:
    if not enabled or not streams.has(id):
        return
    var ap := AudioStreamPlayer.new()
    ap.stream = streams[id]
    ap.volume_db = db
    ap.pitch_scale = pitch
    root.add_child(ap)
    ap.finished.connect(ap.queue_free)
    ap.play()
    if play_log.size() < 240:
        play_log.append([snappedf(host.tm, 0.01), id, snappedf(db, 0.1)])

func play_3d_oneshot(id: String, pos: Vector3, db: float = -4.0, pitch: float = 1.0, u_size: float = 2.6, max_d: float = 14.0) -> void:
    if not enabled or not streams.has(id):
        return
    var ap := AudioStreamPlayer3D.new()
    ap.stream = streams[id]
    ap.position = pos
    ap.volume_db = db
    ap.max_db = db + 1.5
    ap.pitch_scale = pitch
    ap.unit_size = u_size
    ap.max_distance = max_d
    ap.panning_strength = 0.8
    root.add_child(ap)
    ap.finished.connect(ap.queue_free)
    ap.play()
    if play_log.size() < 240:
        play_log.append([snappedf(host.tm, 0.01), id + "@3D", snappedf(db, 0.1)])

func trigger_stinger(kind: String, delay_s: float = 0.0) -> void:
    if not enabled or stinger_played.get(kind, true):
        return
    stinger_played[kind] = true
    if delay_s > 0.01:
        pending_stinger = kind
        pending_stinger_delay = delay_s
    else:
        _start_stinger_now(kind)

func _start_stinger_now(kind: String) -> void:
    var id := ""
    var db := -5.2
    match kind:
        "door":
            id = "mus_stinger_01_door_moon"
            db = -5.8
        "lantern":
            id = "mus_stinger_02_lantern_unveil"
            db = -4.5
        "river":
            id = "mus_stinger_03_river_crossing"
            db = -5.2
    if id == "" or not streams.has(id):
        return
    var s_stream: AudioStream = streams[id]
    music_player.stop()
    music_player.stream = s_stream
    music_player.volume_db = db
    music_player.pitch_scale = 1.0
    music_player.play()
    stinger_cooldown = s_stream.get_length() + 9.0
    sparse_timer = maxf(sparse_timer, stinger_cooldown + 6.0)
    if play_log.size() < 240:
        play_log.append([snappedf(host.tm, 0.01), id, snappedf(db, 0.1)])

func play_paper_reward(is_water: bool) -> void:
    last_reward_tm = host.tm
    play("sfx_acquire_water_paper" if is_water else "sfx_acquire_fire_paper", -2.8, 1.0)

func play_manual_unlock(is_water: bool) -> void:
    last_reward_tm = host.tm
    play("sfx_manual_unlock_water" if is_water else "sfx_manual_unlock_fire", -3.2, 1.0)

func play_origami_pop(is_water: bool) -> void:
    last_reward_tm = host.tm
    play("sfx_origami_pop_water" if is_water else "sfx_origami_pop_fire", -3.0, 1.0)

func play_dialogue_cue(seen_world: bool) -> void:
    # 若刚刚响起原纸获取/说明书解锁/折纸成物奖励音，不叠播放白提示音以免干扰两段式尾韵
    if host.tm - last_reward_tm < 0.85:
        return
    play("sfx_dialogue_cue", -17.5, 1.04 if seen_world else 0.94)

func play_step(surface: String, fast: bool, crouching: bool) -> void:
    if not enabled:
        return
    if surface == "lotus":
        play("sfx_step_lotus_pad", -6.5 if not fast else -5.2, rng.randf_range(0.95, 1.06))
        return
    var idx := rng.randi_range(1, 4)
    if surface == "wood":
        if idx == last_wood_idx:
            idx = (idx % 4) + 1
        last_wood_idx = idx
        var base_db := -13.5 if crouching else (-9.2 if fast else -11.2)
        play("sfx_step_wood_0%d" % idx, base_db, rng.randf_range(0.95, 1.06))
    else:
        if idx == last_grass_idx:
            idx = (idx % 4) + 1
        last_grass_idx = idx
        var base_db := -13.8 if crouching else (-9.5 if fast else -11.5)
        play("sfx_step_grass_0%d" % idx, base_db, rng.randf_range(0.95, 1.06))

func play_oar_stroke() -> void:
    if not enabled:
        return
    var idx := rng.randi_range(1, 3)
    if idx == last_oar_idx:
        idx = (idx % 3) + 1
    last_oar_idx = idx
    play("sfx_oar_stroke_0%d" % idx, -5.8, rng.randf_range(0.95, 1.05))

func tick(dt: float, player_pos: Vector3, indoor: bool, door_open_ratio: float, day_level: float, game_state: String) -> void:
    if not enabled:
        return

    # 1. 处理延迟触发的情绪高点弱音钢琴点彩（如推开门栓0.42s后落入第一颗毡钢琴音）
    if pending_stinger != "":
        pending_stinger_delay -= dt
        if pending_stinger_delay <= 0.0:
            var k := pending_stinger
            pending_stinger = ""
            _start_stinger_now(k)

    stinger_cooldown = maxf(0.0, stinger_cooldown - dt)

    # 2. 溪流3D声源沿14m宽河道中心线 Z=-7.0 实时贴合玩家横坐标
    creek_3d.position = Vector3(clampf(player_pos.x, -16.0, 16.0), 0.05, -7.0)

    # 3. 室内外墙体与木门声学遮蔽（在屋内且门关闭时压低户外风声、溪水与虫鸣，并降低低通截止频率）
    var house_factor := smoothstep(11.55, 12.35, player_pos.z) * (1.0 - smoothstep(4.35, 4.85, absf(player_pos.x)))
    var door_bleed := clampf(door_open_ratio, 0.0, 1.0) * (1.0 - smoothstep(1.2, 5.5, player_pos.distance_to(Vector3(-3.45, 0.8, 12.0))))
    var outdoor_muffle := clampf(house_factor * (1.0 - 0.55 * door_bleed), 0.0, 1.0)

    wind_2d.volume_db = lerpf(-8.5, -23.5, outdoor_muffle)
    room_3d.volume_db = lerpf(-28.0, -13.0, house_factor)
    hearth_3d.attenuation_filter_cutoff_hz = lerpf(2100.0, 4800.0, maxf(house_factor, door_bleed))

    var outdoor_lp := lerpf(4800.0, 1150.0, outdoor_muffle)
    var outdoor_atten_db := -11.5 * outdoor_muffle
    creek_3d.volume_db = -5.0 + outdoor_atten_db
    creek_3d.attenuation_filter_cutoff_hz = outdoor_lp
    dock_3d.volume_db = -7.2 + outdoor_atten_db
    dock_3d.attenuation_filter_cutoff_hz = outdoor_lp
    broadleaf_3d.volume_db = -7.2 + outdoor_atten_db
    broadleaf_3d.attenuation_filter_cutoff_hz = outdoor_lp
    pine_3d.volume_db = -9.2 + outdoor_atten_db
    crickets_w_3d.volume_db = -12.5 + outdoor_atten_db - 2.5 * day_level
    crickets_e_3d.volume_db = -13.0 + outdoor_atten_db - 2.5 * day_level

    # 4. 牧月纸镇夜晚灯笼轻叩与亮灯纸屋窗后闭户窃语/轻哼（仅在孔明灯唤醒小镇灯火后或过河后激活）
    var town_awake := smoothstep(0.05, 0.65, day_level)
    var town_gain_db := lerpf(-42.0, 0.0, town_awake)
    lantern_w_3d.volume_db = -6.5 + town_gain_db
    lantern_e_3d.volume_db = -6.5 + town_gain_db
    window_whisper_3d.volume_db = -9.5 + town_gain_db
    window_hum_3d.volume_db = -14.5 + town_gain_db

    # 5. 户外远林稀疏夜鸟（破雾前：深雾远林猫头鹰低鸣；破雾唤醒弯月后：清透夜莺远鸣）
    if outdoor_muffle < 0.55 and not wildlife_3d.playing:
        wildlife_timer -= dt
        if wildlife_timer <= 0.0:
            var side_x := rng.randf_range(9.5, 16.5) * (-1.0 if rng.randf() < 0.5 else 1.0)
            if day_level < 0.45:
                wildlife_3d.stream = streams.get("amb_owl_distant")
                wildlife_3d.position = Vector3(side_x, rng.randf_range(3.8, 6.5), rng.randf_range(-2.0, 9.5))
                wildlife_3d.volume_db = -8.5
                wildlife_3d.pitch_scale = rng.randf_range(0.95, 1.04)
                wildlife_timer = rng.randf_range(19.0, 29.0)
            else:
                wildlife_3d.stream = streams.get("amb_nightingale_far")
                wildlife_3d.position = Vector3(side_x, rng.randf_range(3.5, 6.2), rng.randf_range(-9.5, 4.5))
                wildlife_3d.volume_db = -9.5
                wildlife_3d.pitch_scale = rng.randf_range(0.96, 1.05)
                wildlife_timer = rng.randf_range(17.0, 26.0)
            if wildlife_3d.stream != null:
                wildlife_3d.play()

    # 6. 平时自由漫游留白期的极稀疏弱音钢琴泛音点缀（每隔17-25s轻落1-2颗泛音，绝不覆盖Stinger或折纸专注态）
    if game_state == "free" and not host.book_open and stinger_cooldown <= 0.0 and not music_player.playing:
        sparse_timer -= dt
        if sparse_timer <= 0.0:
            sparse_idx = (sparse_idx % 3) + 1
            var sp_id := "mus_felt_sparse_0%d" % sparse_idx
            if streams.has(sp_id):
                music_player.stream = streams[sp_id]
                music_player.volume_db = -14.5
                music_player.pitch_scale = 1.0
                music_player.play()
            sparse_timer = rng.randf_range(18.0, 26.0)

func stop_all() -> void:
    pending_stinger = ""
    if root != null and is_instance_valid(root):
        for n in root.find_children("*", "AudioStreamPlayer", true, false):
            n.stop()
            n.stream = null
        for n3 in root.find_children("*", "AudioStreamPlayer3D", true, false):
            n3.stop()
            n3.stream = null
    players_2d.clear()
    players_3d.clear()
    streams.clear()
    enabled = false
