@tool
extends Node3D

# Frame this node with F to inspect the interior. Preview objects have no owner,
# so saving the level never serializes a second set of furniture or a quilt.
func _ready():
    if not Engine.is_editor_hint():return
    var world=Node3D.new()
    add_child(world)
    world.global_transform=Transform3D.IDENTITY
    var structure=preload("res://assets/Valley.glb").instantiate()
    var tongue=structure.get_node("Tongue").mesh
    for part in structure.get_children():
        if part.name not in ["House","PaperDetails","Facade","Door","EastWall","NearBank","FarBank"]:part.free()
    world.add_child(structure)
    var models=preload("res://scripts/furniture.gd").mount(world)
    var quilt=preload("res://assets/origami/BedQuilt_WakeUp.glb").instantiate()
    world.add_child(quilt)
    quilt.position=Vector3(-3.18,2.623,14.29)
    quilt.scale=Vector3.ONE*1.22
    var ap=quilt.get_node("AnimationPlayer")
    ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    ap.play("BedQuilt_WakeUp")
    ap.seek(212./24.,true)
    for i in 7:
        var flame=MeshInstance3D.new()
        flame.mesh=tongue
        world.add_child(flame)
        flame.position=models[8].position+Vector3((i-3)*.0968,.218,.066+.05456*cos(i*5.))
        flame.rotation.y=i*.4
        flame.scale=Vector3(1.,.82+.35*cos(i*2.1)+.19*sin(i),1.)*.88
    var moon=preload("res://assets/origami/04_Origami_Crescent_Moon.glb").instantiate()
    world.add_child(moon)
    moon.position=Vector3(-8.2,3.87,12.045)
    moon.scale=Vector3.ONE*.24
    moon.rotation.y=1.06
