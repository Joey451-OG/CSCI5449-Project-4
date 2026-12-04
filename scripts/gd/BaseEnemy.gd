@tool
class_name BaseEnemy
extends CharacterBody2D

@export var SPEED := 80.0
@export var MAX_HEALTH := 100.0
@export var DETECT_RANGE := 400.0
@export var ATTACK_RANGE := 60.0
@export var ATTACK_DAMAGE := 10.0
@export var ATTACK_COOLDOWN := 1.5
## Draw the range circles in-game (they are always drawn in the editor).
@export var SHOW_DEBUG_CIRCLES := false:
	set(value):
		SHOW_DEBUG_CIRCLES = value
		queue_redraw()

@export_group("Wander")
## Fraction of SPEED used while wandering idly.
@export_range(0.0, 1.0) var WANDER_SPEED_SCALE := 0.4
## Seconds spent standing still between wander moves (random in this range).
@export var WANDER_PAUSE_MIN := 1.0
@export var WANDER_PAUSE_MAX := 3.0
## Seconds each wander move lasts (random in this range).
@export var WANDER_MOVE_MIN := 0.5
@export var WANDER_MOVE_MAX := 1.5
## How much each wander move leans toward nearby allies (0 = fully random, 1 = straight at them).
@export_range(0.0, 1.0) var WANDER_GROUP_PULL := 0.35
## Allies within this distance pull wandering toward them.
@export var WANDER_GROUP_RADIUS := 600.0
## Distance from the allies' center this enemy likes to wander at.
## 0 keeps it in the middle of the group; larger values keep it on the outside.
@export var WANDER_GROUP_DISTANCE := 0.0
## Within this much of WANDER_GROUP_DISTANCE, wander moves are fully random so the group doesn't pile up.
@export var WANDER_GROUP_TOLERANCE := 100.0

enum STATE { IDLE, MOVING, ATTACKING, DEAD }

var current_state: STATE = STATE.IDLE
var health: float
var _attack_timer := 0.0
var _player: Player = null
var _health_bar: Node2D = null
var _wander_dir := Vector2.ZERO
var _wander_timer := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite

func _ready() -> void:
	_health_bar = get_node_or_null("HealthBar") as Node2D
	if Engine.is_editor_hint():
		queue_redraw()
		return
	health = MAX_HEALTH
	add_to_group("enemy")
	_apply_player_upgrades()
	_stop_wandering()
	_update_health_bar()

## Applies the enemy side of the player's upgrades that have affects_enemies set.
func _apply_player_upgrades() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	for upgrade: Upgrade in player.upgrades:
		if upgrade != null and upgrade.affects_enemies:
			upgrade.apply_to_enemy(self)

func _update_health_bar() -> void:
	if _health_bar != null and _health_bar.has_method("set_ratio"):
		_health_bar.set_ratio(health / MAX_HEALTH)

func _draw() -> void:
	if not Engine.is_editor_hint() and not SHOW_DEBUG_CIRCLES:
		return
	_draw_debug_circles()

## Override in subclasses (call super()) to add extra range circles.
func _draw_debug_circles() -> void:
	draw_arc(Vector2.ZERO, ATTACK_RANGE, 0.0, TAU, 64, Color.RED, 2.0)
	draw_arc(Vector2.ZERO, DETECT_RANGE, 0.0, TAU, 64, Color.GREEN, 2.0)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if current_state == STATE.DEAD:
		return
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_refresh_player_ref()
	_update_state()
	if current_state == STATE.IDLE:
		_apply_wander(delta)
	else:
		_stop_wandering()
		_apply_movement()
	move_and_slide()

## True while idle and partway through a wander move (use to pick Run vs Idle animation).
func is_wandering() -> bool:
	return current_state == STATE.IDLE and _wander_dir != Vector2.ZERO

## Alternates between standing still and short moves in a random direction.
func _apply_wander(delta: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		if _wander_dir == Vector2.ZERO:
			_wander_dir = _pick_wander_direction()
			_wander_timer = randf_range(WANDER_MOVE_MIN, WANDER_MOVE_MAX)
		else:
			_wander_dir = Vector2.ZERO
			_wander_timer = randf_range(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX)
	velocity = _wander_dir * SPEED * WANDER_SPEED_SCALE

## Ends any wander move and starts a pause, so wandering resumes after a rest.
func _stop_wandering() -> void:
	_wander_dir = Vector2.ZERO
	_wander_timer = randf_range(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX)

## Random direction nudged toward (or away from) the center of nearby allies, so each
## enemy slowly settles about WANDER_GROUP_DISTANCE from the middle of the group.
func _pick_wander_direction() -> Vector2:
	var dir := Vector2.from_angle(randf() * TAU)
	var sum := Vector2.ZERO
	var count := 0
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as BaseEnemy
		if enemy == null or enemy == self or enemy.current_state == STATE.DEAD:
			continue
		if global_position.distance_to(enemy.global_position) <= WANDER_GROUP_RADIUS:
			sum += enemy.global_position
			count += 1
	if count == 0:
		return dir
	var to_center := sum / count - global_position
	var dist := to_center.length()
	var pull_dir: Vector2
	if dist > WANDER_GROUP_DISTANCE + WANDER_GROUP_TOLERANCE:
		pull_dir = to_center / dist
	elif dist < WANDER_GROUP_DISTANCE - WANDER_GROUP_TOLERANCE and not is_zero_approx(dist):
		pull_dir = -to_center / dist
	else:
		return dir
	var blended := dir.lerp(pull_dir, WANDER_GROUP_PULL)
	# Opposite vectors can cancel out; fall back to the pull direction.
	return pull_dir if blended.is_zero_approx() else blended.normalized()

## Plays Run while wandering (facing the move direction), otherwise Idle.
func _play_idle_anim() -> void:
	if is_wandering():
		if sprite != null and not is_zero_approx(velocity.x):
			sprite.flip_h = velocity.x < 0.0
		_play_anim("Run")
	else:
		_play_anim("Idle")

func _refresh_player_ref() -> void:
	if is_instance_valid(_player):
		return
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		_player = players[0] as Player

func _update_state() -> void:
	if _player == null:
		current_state = STATE.IDLE
		return
	var dist := global_position.distance_to(_player.global_position)
	if dist <= ATTACK_RANGE:
		if _attack_timer <= 0.0:
			_attack_timer = ATTACK_COOLDOWN
			current_state = STATE.ATTACKING
			_perform_attack()
	elif dist <= DETECT_RANGE:
		current_state = STATE.MOVING
	else:
		current_state = STATE.IDLE

func _apply_movement() -> void:
	match current_state:
		STATE.MOVING:
			if _player != null:
				velocity = (_player.global_position - global_position).normalized() * SPEED
		_:
			velocity = velocity.move_toward(Vector2.ZERO, SPEED)

func _perform_attack() -> void:
	pass

func _play_anim(anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(anim_name):
		return
	if sprite.animation != StringName(anim_name) or not sprite.is_playing():
		sprite.play(anim_name)

func take_damage(amount: float) -> void:
	if current_state == STATE.DEAD:
		return
	health = maxf(health - amount, 0.0)
	_update_health_bar()
	if health <= 0.0:
		_die()

func heal(amount: float) -> void:
	if current_state == STATE.DEAD:
		return
	health = minf(health + amount, MAX_HEALTH)
	_update_health_bar()

func _die() -> void:
	current_state = STATE.DEAD
	velocity = Vector2.ZERO
	set_physics_process(false)
	await get_tree().create_timer(1.0).timeout
	queue_free()
