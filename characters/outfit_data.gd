class_name OutfitData
extends Resource
## The fixed work clothes and tool of one helper job. Helpers combine it with
## a random face, skin tone and hair. A world can give a job another outfit
## (WorldData.outfits) without touching code.

@export var job_id: StringName
@export var display_name: String = ""
@export var hat: String = "none"
@export var hat_color: Color = Color.WHITE
@export var top: String = "tshirt"
@export var top_color: Color = Color.WHITE
## Shirt under overalls / a vest / an apron.
@export var top2_color: Color = Color("fbfbf5")
@export var bottom: String = "jeans"
@export var bottom_color: Color = Color("3b5aa8")
@export var boots: String = "work"
@export var boots_color: Color = Color("6b4a2e")
## "gloves", "knee_pads", "tool_belt", "name_badge".
@export var accessories: Array[String] = []
@export var accent_color: Color = Color("d2a679")
## The tool: where it is worn ("belt", "hand", "back", "ear", "front") and the
## animation the helper plays with it ("swipe", "chop", "mine", "hammer", "pour").
@export var prop_scene: PackedScene
@export var prop_slot: String = "hand"
## Resting pose of the tool inside its slot.
@export var prop_position: Vector3 = Vector3.ZERO
@export var prop_rotation: Vector3 = Vector3.ZERO      ## degrees
@export var action: StringName = &""
## Shown under the carried stack while the helper carries something.
@export var carry_scene: PackedScene
@export var badge_icon: Texture2D
@export var signature_color: Color = Color.WHITE
