extends Node
## The original supplied clips remain unmodified on disk.
const FILES:={
	"night":"amb_night_wind_paper_leaves.ogg","river":"amb_creek_flow.ogg","bell":"bell_tower_great.wav",
	"dull":"bell_gate_tree.wav","door":"sfx_door_latch_open.ogg","fold":"sfx_paper_peek_chime.ogg",
	"leap":"sfx_jump_takeoff.ogg","land":"sfx_jump_land_wood.ogg","lift":"mus_stinger_02_lantern_unveil.ogg",
	"grass1":"sfx_step_grass_01.ogg","grass2":"sfx_step_grass_02.ogg","wood1":"sfx_step_wood_01.ogg","wood2":"sfx_step_wood_02.ogg"}
var clips: Dictionary={}
var channels: Array[AudioStreamPlayer]=[]
var wind: AudioStreamPlayer
var creek: AudioStreamPlayer
var index:=0
var muted:=false
func build():
	name="Soundscape"
	for id in FILES:
		clips[id]=load("res://assets/audio/"+FILES[id])
	for i in 12:
		var player:=AudioStreamPlayer.new()
		add_child(player)
		channels.append(player)
	wind=_loop("night",-24.)
	creek=_loop("river",-31.)

func _loop(id: String, level: float) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.stream=clips[id].duplicate()
	player.stream.loop=true
	player.volume_db=level
	add_child(player)
	player.play()
	return player

func play(id: String):
	if muted:return
	var tag: String={"rustle":"door","fire":"leap","ash":"land","finish":"fold","water":"fold"}.get(id,id)
	if not clips.has(tag):return
	var a:=channels[index]
	index=(index+1)%channels.size()
	a.stream=clips[tag]
	a.pitch_scale={"dull":.68,"fire":.68,"ash":.71,"rustle":1.29,"water":.86,"finish":.92}.get(id,randf_range(.96,1.04) if "grass" in id or "wood" in id else 1.)
	a.volume_db={"dull":-17.,"bell":-4.7,"lift":-13.,"door":-12.,"fold":-19.,"fire":-11.,"finish":-8.}.get(id,-16.)
	a.play()

func set_mute(value: bool):
	muted=value
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"),value)
	wind.stream_paused=value
	creek.stream_paused=value
	if muted:
		for a in channels:a.stop()

func mix_ambience(dt: float, pos: Vector3, dawn: float):
	var river:=maxf(smoothstep(10.,30.,pos.z),smoothstep(67.,86.,-pos.z))
	var in_room:=(pos.z< -35.6 and pos.z> -41.5 and pos.x<15.0 and pos.x> -1.8) or (pos.z< -58. and pos.z> -68.5 and pos.x<2.2)
	wind.volume_db=lerpf(wind.volume_db,(-28. if in_room else -20.)-dawn*4.5,minf(2.*dt,1.))
	creek.volume_db=lerpf(creek.volume_db,lerpf(-39.,-16.,river),minf(2.*dt,1.))
