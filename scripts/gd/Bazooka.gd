extends Marker2D
## Invisible launch point for rockets. It orbits the player toward the mouse;
## its distance from the player in the editor sets the orbit radius.
## Rocket count, spread, size, damage and radius come from the player's upgrade stats.

@onready var parent: Player = $".."
@onready var aim_shadow: Sprite2D = $"../Shadows/AimShadow"

@export var rocket_arc_height: float = 80.0
@export var rocket_duration: float = 0.5

const ROCKET_SCENE := preload("res://scenes/Rocket.tscn")

var _orbit_radius: float
## Furthest a rocket can land from the player; set by AimShadow's distance from the player in the editor.
var _max_aim_radius: float
## Center rocket of the most recent shot; the aim shadow stays on its target while it flies.
var _lead_rocket: Rocket = null


func _ready() -> void:
	_orbit_radius = position.length()
	_max_aim_radius = aim_shadow.position.length()
	parent.bolt_finished.connect(_on_player_bolt_finished)


func _process(_delta: float) -> void:
	var to_mouse := get_global_mouse_position() - parent.global_position
	var aim_dir := to_mouse.normalized()
	position = aim_dir * _orbit_radius * parent.size_multiplier
	rotation = aim_dir.angle()
	# Land on the cursor, but no further than the max radius.
	var aim_target := parent.global_position + to_mouse.limit_length(_max_aim_radius)

	if parent.bazooka_state == parent.STATE.FIRING:
		_fire(aim_target)
		parent.bazooka_state = parent.STATE.IDLE

	# While the last shot is in the air the shadow stays pinned to its impact point;
	# otherwise it follows the aim.
	aim_shadow.global_position = _lead_rocket.target if is_instance_valid(_lead_rocket) else aim_target


## Fires rockets_per_shot rockets, fanned out around the aim by rocket_spread_degrees.
func _fire(aim_target: Vector2) -> void:
	var count := maxi(parent.rockets_per_shot, 1)
	var offset := aim_target - parent.global_position
	# One shared dictionary per shot: an enemy hit by several of its explosions is damaged once.
	var hit_group := {}
	for i in count:
		var angle := deg_to_rad((i - (count - 1) / 2.0) * parent.rocket_spread_degrees)
		var rocket := _spawn_rocket()
		rocket.hit_group = hit_group
		# Bigger rockets fly slower (smaller things move quickly, larger things slowly).
		var duration := rocket_duration / SizeSpeed.speed_scale(parent.rocket_size_multiplier)
		rocket.launch(global_position, parent.global_position + offset.rotated(angle), duration, rocket_arc_height)
		if i == floori(count / 2.0):
			_lead_rocket = rocket


## Creates a rocket in the world with the player's current upgrade multipliers applied.
func _spawn_rocket() -> Rocket:
	var rocket: Rocket = ROCKET_SCENE.instantiate()
	rocket.scale = Vector2.ONE * parent.rocket_size_multiplier
	rocket.radius_scale = parent.explosion_radius_multiplier * parent.rocket_size_multiplier
	rocket.damage_scale = parent.rocket_damage_multiplier
	# Added to the world, not the player, so rockets don't move with Billy.
	parent.get_parent().add_child(rocket)
	return rocket


## Blast Bolt: once the bolt animation ends, a full-size explosion where the bolt started.
func _on_player_bolt_finished(from: Vector2) -> void:
	if not parent.bolt_leaves_explosion:
		return
	Explosion.spawn(parent.get_parent(), from, parent.explosion_radius_multiplier)
