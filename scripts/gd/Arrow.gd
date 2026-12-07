class_name Arrow
extends Area2D
## Projectile fired by archers. Flies in a straight line and damages the player on contact.
## Passes through enemies; is destroyed by anything else it hits (e.g. walls) or after MAX_DISTANCE.

@export var SPEED := 900.0
@export var MAX_DISTANCE := 1400.0

var damage := 10.0
var _direction := Vector2.RIGHT
var _traveled := 0.0


## Call after adding the arrow to the tree.
func launch(from: Vector2, direction: Vector2, hit_damage: float) -> void:
	global_position = from
	_direction = direction.normalized()
	rotation = _direction.angle()
	damage = hit_damage


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var step := SPEED * delta
	global_position += _direction * step
	_traveled += step
	if _traveled >= MAX_DISTANCE:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is BaseEnemy:
		return
	if body is Player:
		if (body as Player).is_invulnerable():
			return  # Bolting: fly straight through.
		(body as Player).take_damage(damage)
	queue_free()
