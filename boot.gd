extends Node
## Main scene. The autoloads have already loaded the profile and the farm's
## data and moved a v2 save into slot 1; all that is left is to open the home
## screen. The loading screen goes up before this scene draws its first
## frame: it shows the same picture as the engine's boot splash, so there is
## no blank frame between the splash and the home screen (v5, Section 10.3).


func _ready() -> void:
	SceneRouter.cover_boot()
	SceneRouter.go_home.call_deferred()
