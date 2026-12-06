extends Node
## Main scene. The autoloads have already loaded the profile, scanned the
## worlds and moved a v2 save into slot 1; all that is left is to open the
## home screen.


func _ready() -> void:
	SceneRouter.go_home.call_deferred()
