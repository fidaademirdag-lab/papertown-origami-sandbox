extends RefCounted

var remaining := 0.0
var duration := 0.0
var rig: Skeleton3D
var indices := PackedInt32Array()
var original: Array[Transform3D] = []
var position_offsets := PackedVector3Array()
var rotation_offsets: Array[Quaternion] = []
var scale_ratios := PackedVector3Array()
var anchors: Array[Node3D] = []
var anchor_source: Array[Transform3D] = []
var anchor_target: Array[Transform3D] = []
var anchor_previous: Array[Transform3D] = []

static func snapshot(source: Skeleton3D) -> Dictionary:
    var poses := {}
    for index in source.get_bone_count():
        poses[source.get_bone_name(index)] = source.get_bone_pose(index)
    return poses

func begin(previous: Dictionary, next_rig: Skeleton3D, seconds: float) -> void:
    rig = next_rig
    duration = seconds
    remaining = seconds
    for index in rig.get_bone_count():
        var bone_name := rig.get_bone_name(index)
        if not previous.has(bone_name):
            continue
        var before: Transform3D = previous[bone_name]
        var after := rig.get_bone_pose(index)
        var turn := before.basis.orthonormalized().get_rotation_quaternion() * after.basis.orthonormalized().get_rotation_quaternion().inverse()
        var ratio := before.basis.get_scale() / after.basis.get_scale()
        if before.is_equal_approx(after):
            continue
        indices.append(index)
        original.append(after)
        position_offsets.append(before.origin - after.origin)
        rotation_offsets.append(turn.normalized())
        scale_ratios.append(ratio)

func join_prop(from: Transform3D, next: Node3D) -> void:
    anchors.append(next)
    anchor_source.append(from)
    anchor_target.append(next.global_transform)
    anchor_previous.append(next.global_transform)

func restore() -> void:
    for i in indices.size():
        rig.set_bone_pose(indices[i], original[i])
    for i in anchors.size():
        anchors[i].global_transform = anchor_previous[i]

func apply(delta: float) -> void:
    remaining = maxf(0.0, remaining - delta)
    if remaining == 0.0:
        return
    var weight := smoothstep(0.0, 1.0, remaining / duration)
    for i in indices.size():
        var idx := indices[i]
        var pose := rig.get_bone_pose(idx)
        original[i] = pose
        var turn := Quaternion.IDENTITY.slerp(rotation_offsets[i], weight)
        var scale_value := pose.basis.get_scale() * Vector3.ONE.lerp(scale_ratios[i], weight)
        pose.origin += position_offsets[i] * weight
        pose.basis = Basis((turn * pose.basis.orthonormalized().get_rotation_quaternion()).normalized()) * Basis.from_scale(scale_value)
        rig.set_bone_pose(idx, pose)
    for i in anchors.size():
        var item := anchors[i]
        var authored := item.global_transform
        anchor_previous[i] = authored
        var correction := anchor_source[i].interpolate_with(anchor_target[i], 1.0 - weight) * anchor_target[i].affine_inverse()
        item.global_transform = correction * authored

