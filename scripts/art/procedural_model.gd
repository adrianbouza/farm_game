class_name ProceduralModel
extends MeshInstance3D
## A mesh built from the Models library. Each asset scene is one of these, so
## it can later be replaced by an artist-made .glb without touching code.

@export var model_id: String = ""
@export var material_kind: String = "toon"


func _ready() -> void:
	build()


func build() -> void:
	if mesh == null and model_id != "":
		mesh = MeshKit.build(Models.parts(model_id), "model_" + model_id)
		material_override = MeshKit.material(material_kind)
