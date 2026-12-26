@tool
extends RefCounted

const LAYOUT=preload("res://scripts/furniture.json")
const MODELS=[
    preload("res://assets/furniture/01_Origami_Loveseat_Sofa.glb"),
    preload("res://assets/furniture/02_Origami_Jeanneret_Armchair.glb"),
    preload("res://assets/furniture/03_Origami_Loft_Single_Bed.glb"),
    preload("res://assets/furniture/04_Origami_Nightstand_Cubby.glb"),
    preload("res://assets/furniture/05_Origami_Writing_Desk_Set.glb"),
    preload("res://assets/furniture/06_Origami_Sliding_Bookcase.glb"),
    preload("res://assets/furniture/07_Origami_Standing_Mirror.glb"),
    preload("res://assets/furniture/08_Origami_Cardstock_Fireplace.glb"),
    preload("res://assets/furniture/09_Origami_Coffee_Table.glb"),
]
# The GLBs supply Cotton_Normal and roughness factors, with no roughness maps.
# Use the green channel of the chapter's existing matte paper ORM.
const MATTE=preload("res://assets/origami/01_Origami_Pine_Tree_Sizing_Matte.png")
const MATTE_MEAN=224.221795/255.

static func mount(parent:Node3D)->Dictionary:
    var roots={}
    var paper={}
    for i in MODELS.size():
        var row=LAYOUT.data[i]
        var id=i+1
        var model=MODELS[i].instantiate()
        assert(MODELS[i].resource_path.get_file()==row.file)
        model.name=row.file.get_basename()
        model.position=Vector3(row.xyz[0],row.xyz[1],row.xyz[2])
        model.rotation.y=row.yaw
        for kind in ["AnimationPlayer","Light3D","Camera3D"]:
            for node in model.find_children("*",kind,true,false):node.free()
        for part in model.find_children("*","MeshInstance3D",true,false):
            var label=String(part.name)
            if (id==3 and "Quilt" in label) or (id==8 and label.begins_with("Tongue_")):
                part.free()
                continue
            if id==7:
                part.layers=4
                if "Glass | silvered mirror" in label:
                    part.layers=8
                    part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                    continue
            for j in part.mesh.get_surface_count():
                var src=part.mesh.surface_get_material(j)
                if not src is StandardMaterial3D or src.roughness_texture or src.roughness>MATTE_MEAN:continue
                if not paper.has(src):
                    var m=src.duplicate()
                    m.roughness_texture=MATTE
                    m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
                    m.roughness=src.roughness/MATTE_MEAN
                    paper[src]=m
                part.set_surface_override_material(j,paper[src])
        parent.add_child(model)
        roots[id]=model
    return roots
