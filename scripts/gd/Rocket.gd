class_name Rocket
extends Node2D
## Rocket fired by the bazooka. Flies an arc from launch() start to end, then explodes.

## Multipliers set by the spawner from the player's upgrades, passed on to the Explosion.
var radius_scale := 1.0
var damage_scale := 1.0
## Shared by every rocket of one shot, so an enemy caught in several of their blasts
## only takes damage once (see Explosion.hit_group).
var hit_group: Dictionary = {}
## Where the rocket will land (global).
var target := Vector2.ZERO

var _start := Vector2.ZERO
var _arc_height := 0.0
var _duration := 1.0
var _t := 0.0
var _flying := false


func _process(delta: float) -> void:
	if not _flying:
		return
	_t = minf(_t + delta / _duration, 1.0)
	global_position = _bezier(_t)
	rotation = _bezier_tangent(_t).angle()
	if _t >= 1.0:
		_flying = false
		explode(target)


## Starts the rocket flying. Call after adding it to the tree.
func launch(start: Vector2, end: Vector2, duration: float, arc_height: float) -> void:
	_start = start
	target = end
	_duration = maxf(duration, 0.001)
	_arc_height = arc_height
	_t = 0.0
	_flying = true
	global_position = start


## Spawns an Explosion (which deals the damage) at world_position, then frees the rocket.
func explode(world_position: Vector2) -> void:
	Explosion.spawn(get_parent(), world_position, radius_scale, damage_scale, hit_group)
	queue_free()


func _control_point() -> Vector2:
	return (_start + target) / 2.0 + Vector2(0.0, -_arc_height)


func _bezier(t: float) -> Vector2:
	var mt := 1.0 - t
	return mt * mt * _start + 2.0 * mt * t * _control_point() + t * t * target


func _bezier_tangent(t: float) -> Vector2:
	var control := _control_point()
	return 2.0 * (1.0 - t) * (control - _start) + 2.0 * t * (target - control)
