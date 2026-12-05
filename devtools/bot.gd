class_name FarmBot
extends Node
## Simple autoplayer used by the tests and the screenshot tool: harvests the
## first carrot field, stocks the carrot shelf, serves customers and collects
## the cash, in a loop. It only steers the player; all rules stay the same.

enum Step { HARVEST, STOCK, SERVE, COLLECT }

var player: Player
var main: Node3D
var step: Step = Step.HARVEST
var enabled: bool = true
var _timer: float = 0.0


func _physics_process(delta: float) -> void:
	if not enabled or player == null:
		return
	var field: Field = main.get_node("World/Fields/CarrotField1")
	var shelf: Shelf = main.get_node("World/FarmStand/ShelfCarrot")
	var checkout: Checkout = main.get_node("World/FarmStand/Checkout")
	var cash_pad: CashPad = main.get_node("World/FarmStand/CashPad")
	_timer += delta
	match step:
		Step.HARVEST:
			if player.stack.is_full() or (not field.has_ripe() and player.stack.total() > 0) or _timer > 12.0:
				_go(Step.STOCK)
			elif field.has_ripe():
				_steer(field.nearest_ripe(player.global_position))
			else:
				_steer(field.global_position + Vector3(0, 0, 3.2))
		Step.STOCK:
			_steer(shelf.to_global(Vector3(0, 0, -1.3)))
			if player.stack.count(&"carrot") == 0 or (shelf.is_full() and _timer > 1.5) or _timer > 8.0:
				_go(Step.SERVE)
		Step.SERVE:
			_steer(checkout.to_global(Vector3(0, 0, -1.3)))
			var busy := not checkout.queue.is_empty() or get_tree().get_nodes_in_group("customers").any(
				func(c: Customer) -> bool: return c.state != Customer.State.LEAVING)
			if (_timer > 3.0 and not busy) or _timer > 14.0:
				_go(Step.COLLECT)
		Step.COLLECT:
			_steer(cash_pad.global_position)
			if (GameState.cash_pad_value == 0 and _timer > 0.6) or _timer > 5.0:
				_go(Step.HARVEST)


func _go(s: Step) -> void:
	step = s
	_timer = 0.0


## Walks towards `target` along the navigation mesh (so crates are avoided).
func _steer(target: Vector3) -> void:
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, target, true)
	var next := target
	for p in path:
		if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() > 0.35:
			next = p
			break
	next.y = 0.0
	if path.size() > 0 and Vector2(path[path.size() - 1].x - target.x, path[path.size() - 1].z - target.z).length() < 0.5 and next == path[path.size() - 1]:
		next = Vector3(target.x, 0, target.z)
	player.auto_move = next
