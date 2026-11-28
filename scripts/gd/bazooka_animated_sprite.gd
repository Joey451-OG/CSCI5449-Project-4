extends AnimatedSprite2D
@onready var parent: Player = $".."
@onready var aim_shadow: Sprite2D = $"../Shadows/AimShadow"

## How far from the player the rocket lands, along the aim direction.
@export var rocket_tip_offset: float = 60.0
@export var rocket_arc_height: float = 80.0
@export var rocket_duration: float = 0.5

const ROCKET_SCENE := preload("res://scenes/Rocket.tscn")

var _aim_distance: float
var _orbit_radius: float
var _prev_firing := false
var _rocket: Rocket = null
var _rocket_start := Vector2.ZERO
var _rocket_end := Vector2.ZERO
var _rocket_t := 1.0


func _ready() -> void:
	_orbit_radius = position.length()
	_aim_distance = aim_shadow.position.length()

func _process(delta: float) -> void:
	var to_mouse := (get_global_mouse_position() - parent.global_position).normalized()
	position = to_mouse * _orbit_radius
	rotation = to_mouse.angle()
	flip_v = absf(rotation) > PI / 2.0

	var aim_target := parent.global_position + to_mouse * _aim_distance

	var is_firing := parent.bazooka_state == parent.STATE.FIRING
	if is_firing and not _prev_firing:
		_launch_rocket(aim_target)
	_prev_firing = is_firing

	# While a rocket is in the air the shadow stays pinned to its impact point;
	# otherwise it follows the aim.
	var rocket_in_flight := _rocket != null and _rocket_t < 1.0
	aim_shadow.global_position = _rocket_end if rocket_in_flight else aim_target

	if _rocket and _rocket_t < 1.0:
		_rocket_t = minf(_rocket_t + delta / rocket_duration, 1.0)
		_rocket.position = parent.to_local(_bezier(_rocket_start, _rocket_end, _rocket_t))
		_rocket.rotation = _bezier_tangent(_rocket_start, _rocket_end, _rocket_t).angle()
		if _rocket_t >= 1.0:
			_rocket.explode(_rocket_end)
			_rocket = null

	match(parent.bazooka_state):
		parent.STATE.IDLE:
			play("idle")
		parent.STATE.FIRING:
			play("fire")


func _launch_rocket(target: Vector2) -> void:
	if _rocket:
		_rocket.queue_free()
	var scaled_tip_offset := rocket_tip_offset * scale.x
	_rocket_start = global_position + Vector2(scaled_tip_offset, 0.0).rotated(rotation)
	_rocket_end = target
	_rocket_t = 0.0
	_rocket = ROCKET_SCENE.instantiate()
	parent.add_child(_rocket)


func _bezier(start: Vector2, end: Vector2, t: float) -> Vector2:
	var control := (start + end) / 2.0 + Vector2(0.0, -rocket_arc_height)
	var mt := 1.0 - t
	return mt * mt * start + 2.0 * mt * t * control + t * t * end


func _bezier_tangent(start: Vector2, end: Vector2, t: float) -> Vector2:
	var control := (start + end) / 2.0 + Vector2(0.0, -rocket_arc_height)
	return 2.0 * (1.0 - t) * (control - start) + 2.0 * t * (end - control)


func _on_animation_finished() -> void:
	parent.bazooka_state = parent.STATE.IDLE
