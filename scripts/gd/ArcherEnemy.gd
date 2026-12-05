@tool
class_name ArcherEnemy
extends BaseEnemy

@export var PREFERRED_DISTANCE := 300.0
@export var FLEE_DISTANCE := 150.0

const ARROW_SCENE := preload("res://scenes/Arrow.tscn")

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
	if _player != null and current_state == STATE.MOVING:
		sprite.flip_h = _player.global_position.x < global_position.x
	match current_state:
		STATE.IDLE:
			_play_idle_anim()
		STATE.MOVING:
			_play_anim("Run")
		STATE.ATTACKING:
			_play_anim("Fire")
		STATE.DEAD:
			if sprite != null:
				sprite.stop()

func _draw_debug_circles() -> void:
	super()
	draw_arc(Vector2.ZERO, PREFERRED_DISTANCE, 0.0, TAU, 64, Color.CYAN, 2.0)
	draw_arc(Vector2.ZERO, FLEE_DISTANCE, 0.0, TAU, 64, Color.ORANGE, 2.0)

func _apply_movement() -> void:
	if _player == null or current_state == STATE.IDLE or current_state == STATE.DEAD:
		velocity = velocity.move_toward(Vector2.ZERO, SPEED)
		return
	var dist := global_position.distance_to(_player.global_position)
	if dist < FLEE_DISTANCE:
		velocity = (global_position - _player.global_position).normalized() * SPEED
	elif dist > PREFERRED_DISTANCE + 50.0:
		velocity = (_player.global_position - global_position).normalized() * SPEED
	else:
		velocity = velocity.move_toward(Vector2.ZERO, SPEED)

## Fires an arrow at the player's current position; damage is only dealt if it hits.
func _perform_attack() -> void:
	if _player == null:
		return
	sprite.flip_h = _player.global_position.x < global_position.x
	var arrow := ARROW_SCENE.instantiate() as Arrow
	# Added to the archer's parent so the arrow flies independently of the archer.
	get_parent().add_child(arrow)
	arrow.launch(global_position, _player.global_position - global_position, ATTACK_DAMAGE)
	GGameManager.play_sfx(GGameManager.Sfx.ARCHER_FIRE)
