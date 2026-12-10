class_name TouristTrains
extends Node
## v5 (8.1): the Train Station is Green Valley's finale. Finishing it plays a
## "Grand Opening" scene; from then on a tourist train stops every few minutes
## and 4 to 8 visitors with big baskets walk to the store. They are ordinary
## customers, so they count toward the customer cap. There are no train orders.

const STATION := &"train_station"
const INTERVAL_S := Vector2(180.0, 300.0)
const FIRST_S := 45.0
const VISITORS := Vector2i(4, 8)
const BIG_BASKET := Vector2i(6, 10)
const STOP_S := 14.0
const TRAVEL_S := 7.0
const FINALE_S := 9.0

var next_in: float = FIRST_S
var trains_total: int = 0
var visitors_total: int = 0
var finale_playing: bool = false
var _train: Node3D
var _to_spawn: int = 0
var _spawn_t: float = 0.0
var _big: CarrierData


static func instance() -> TouristTrains:
	var main := GameState.world()
	return main.get_node_or_null("TouristTrains") as TouristTrains if main != null else null


func _ready() -> void:
	EventBus.restoration_finished.connect(_on_restored)


func active() -> bool:
	return GameState.restoration_done(STATION)


## Where the train stops: on the railway, beside the station.
func platform() -> Vector3:
	var x := 35.5
	for s in get_tree().get_nodes_in_group("restoration_sites"):
		var site := s as Node3D
		if site != null and site.get("data") != null and (site.get("data") as RestorationData).id == STATION:
			x = site.global_position.x
	return Vector3(x, 0.0, _rail_z())


func _rail_z() -> float:
	var l := get_tree().get_first_node_in_group("landmarks") as Landmarks
	return l.rail_z if l != null else -28.0


## Where visitors step off, on the farm side of the track. Play-test 8: past
## the platform's west end (play-test 7 put a platform there, inside the
## station's collision box, and visitors stood stuck in it).
const EXIT_OFFSET := Vector3(-6.3, 0, 3.4)

func exit_point() -> Vector3:
	# Play-test 12: out of the station's front door (they walk through it from
	# the platform).
	var p := platform() + EXIT_OFFSET
	for s in get_tree().get_nodes_in_group("restoration_sites"):
		var site := s as Node3D
		if site != null and site.get("data") != null and (site.get("data") as RestorationData).id == STATION:
			p = site.to_global(Vector3(0, 0, 2.6))
	var main := GameState.world()
	if main != null:
		p = NavigationServer3D.map_get_closest_point(main.get_world_3d().navigation_map, p)
	return p


func _on_restored(id: StringName) -> void:
	if id == STATION and is_inside_tree():
		play_finale()


## The Grand Opening: the camera goes to the station, the first train pulls
## in under fireworks, and play simply continues.
func play_finale() -> void:
	if finale_playing:
		return
	finale_playing = true
	GameState.flags["finale_done"] = true
	EventBus.banner.emit("Grand Opening! Green Valley welcomes its visitors.")
	EventBus.camera_focus.emit(platform(), true)
	AudioManager.play("fanfare", 0.9, 0.0)
	AudioManager.haptic(60)
	arrive()
	var tw := create_tween()
	for i in 6:
		tw.tween_callback(func() -> void:
			Fx.confetti(platform() + Vector3(randf_range(-5.0, 5.0), randf_range(2.0, 4.5), randf_range(0.0, 4.0)))
			AudioManager.play("pop", randf_range(0.7, 1.2), -4.0))
		tw.tween_interval(FINALE_S / 6.0)
	tw.tween_callback(func() -> void:
		finale_playing = false
		EventBus.banner.emit("Tourist trains will now stop at the farm. Thank you for restoring Green Valley!"))


func _process(delta: float) -> void:
	if not active():
		return
	if _to_spawn > 0:
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			_spawn_t = 0.8
			_spawn_visitor()
	if _train != null:
		return
	next_in -= delta
	if next_in <= 0.0:
		arrive()


## A train pulls in, lets its visitors off and leaves.
func arrive() -> void:
	if _train != null:
		return
	next_in = randf_range(INTERVAL_S.x, INTERVAL_S.y)
	trains_total += 1
	var main := GameState.world()
	if main == null:
		return
	_train = MeshKit.model("veh_train")
	_train.name = "TouristTrain"
	main.add_child(_train)
	var stop := platform()
	_train.global_position = stop + Vector3(-70.0, 0, 0)
	var tw := _train.create_tween()
	tw.tween_property(_train, "global_position", stop, TRAVEL_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		AudioManager.play("pop", 0.6, -4.0)
		_to_spawn = randi_range(VISITORS.x, VISITORS.y)
		_spawn_t = 0.3)
	tw.tween_interval(STOP_S)
	tw.tween_property(_train, "global_position", stop + Vector3(80.0, 0, 0), TRAVEL_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_train.queue_free()
		_train = null)


func has_train() -> bool:
	return _train != null


func big_basket() -> CarrierData:
	if _big == null and GameState.world_data != null:
		for c in GameState.world_data.carriers:
			if c.id == &"basket":
				_big = c.duplicate()
				_big.display_name = "Big basket"
				_big.items_min = BIG_BASKET.x
				_big.items_max = BIG_BASKET.y
	return _big


func _spawn_visitor() -> void:
	_to_spawn -= 1
	var stand := get_tree().get_first_node_in_group("farm_stand") as FarmStand
	if stand == null:
		return
	var c := stand.spawn(exit_point(), big_basket())
	if c != null:
		c.set_meta("tourist", true)
		visitors_total += 1
