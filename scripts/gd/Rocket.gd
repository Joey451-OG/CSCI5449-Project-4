@tool
class_name Rocket
extends Node2D
## Rocket fired by the bazooka. Flies an arc from launch() start to end, then explodes.
## Can also be exploded in place (e.g. Blast Bolt) by calling explode() without launching.

@export var AOE_RADIUS := 150.0
@export var AOE_DAMAGE := 50.0

## Multipliers set by the spawner from the player's upgrades.
var radius_scale := 1.0
var damage_scale := 1.0
## Where the rocket will land (global).
var target := Vector2.ZERO

var _start := Vector2.ZERO
var _arc_height := 0.0
var _duration := 1.0
var _t := 0.0
var _flying := false


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if not _flying:
		return
	_t = minf(_t + delta / _duration, 1.0)
	global_position = _bezier(_t)
	rotation = _bezier_tangent(_t).angle()
	if _t >= 1.0:
		_flying = false
		explode(target)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_arc(Vector2.ZERO, AOE_RADIUS, 0.0, TAU, 64, Color(1.0, 0.5, 0.0, 0.8), 2.0)


## Starts the rocket flying. Call after adding it to the tree.
func launch(start: Vector2, end: Vector2, duration: float, arc_height: float) -> void:
	_start = start
	target = end
	_duration = maxf(duration, 0.001)
	_arc_height = arc_height
	_t = 0.0
	_flying = true
	global_position = start


## Damages every enemy within the (scaled) radius of world_position, then frees the rocket.
func explode(world_position: Vector2) -> void:
	var radius := AOE_RADIUS * radius_scale
	var damage := AOE_DAMAGE * damage_scale
	for enemy: Node in get_tree().get_nodes_in_group("enemy"):
		if enemy is BaseEnemy:
			var dist := world_position.distance_to((enemy as BaseEnemy).global_position)
			if dist <= radius:
				(enemy as BaseEnemy).take_damage(damage)
	queue_free()


func _control_point() -> Vector2:
	return (_start + target) / 2.0 + Vector2(0.0, -_arc_height)


func _bezier(t: float) -> Vector2:
	var mt := 1.0 - t
	return mt * mt * _start + 2.0 * mt * t * _control_point() + t * t * target


func _bezier_tangent(t: float) -> Vector2:
	var control := _control_point()
	return 2.0 * (1.0 - t) * (control - _start) + 2.0 * t * (target - control)
