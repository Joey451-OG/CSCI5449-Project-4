@tool
class_name BaseEnemy
extends CharacterBody2D

@export var SPEED := 80.0
@export var MAX_HEALTH := 100.0
@export var DETECT_RANGE := 400.0
@export var ATTACK_RANGE := 60.0
@export var ATTACK_DAMAGE := 10.0
@export var ATTACK_COOLDOWN := 1.5
## Seconds the sprite takes to fade to black and fully transparent on death, before the enemy is freed.
@export var DEATH_FADE_SECONDS := 1.0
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
## Roughly how many seconds of wandering it takes to drift into DETECT_RANGE of the player
## (and start chasing), however far away the enemy starts. Each wander move leans toward the
## player just enough to stay on schedule; when behind, the enemy also pauses less and then
## moves faster (up to SPEED). Restarts whenever the enemy goes back to wandering. 0 = no pull.
@export var SECONDS_TO_WANDER_TO_PLAYER := 10.0

@export_group("Size")
## Sprite size at 0 health, as a fraction of full size: enemies shrink as they take damage
## and puff back up when healed, so their size doubles as a health readout.
@export_range(0.1, 1.0) var MIN_HEALTH_SIZE := 0.6
## Seconds to grow or shrink to the new size after taking damage or being healed.
@export var SIZE_TWEEN_SECONDS := 0.15

enum STATE { IDLE, MOVING, ATTACKING, DEAD }

var current_state: STATE = STATE.IDLE
## Set by make_boss() before the enemy enters the tree. Subclasses check it for boss abilities.
var is_boss := false
var _boss_health_multiplier := 1.0
var _boss_size_multiplier := 1.0
var health: float
var _attack_timer := 0.0
var _player: Player = null
var _health_bar: Node2D = null
var _wander_dir := Vector2.ZERO
var _wander_timer := 0.0
## Seconds spent wandering since the enemy last chased/attacked (or spawned).
var _wander_time := 0.0
## Speed of the current wander move, and how much to shorten the next pause (1 = normal).
var _wander_speed := 0.0
var _wander_pause_scale := 1.0

## Overall size from upgrades (e.g. Bulking Bonanza). Change it with set_size_multiplier().
var size_multiplier := 1.0
## The sprite's editor scale, before health and size_multiplier are applied.
var _base_sprite_scale := Vector2.ONE
## Editor [position, scale] of every other Node2D child (hitbox, health bar, ...), scaled by size_multiplier.
var _base_child_transforms := {}
var _size_tween: Tween

@onready var sprite: AnimatedSprite2D = $Sprite

func _ready() -> void:
	_health_bar = get_node_or_null("HealthBar") as Node2D
	if Engine.is_editor_hint():
		queue_redraw()
		return
	MAX_HEALTH *= _boss_health_multiplier
	health = MAX_HEALTH
	add_to_group("enemy")
	_capture_base_size()  # Before boss size and upgrades, which change the size.
	if _boss_size_multiplier != 1.0:
		set_size_multiplier(size_multiplier * _boss_size_multiplier)
	_apply_player_upgrades()
	_stop_wandering()
	_update_health_bar(true)

## Turns this enemy into a boss: more max health, bigger, faster or slower, always tracking
## the player (DETECT_RANGE = INF), and is_boss set for its ability. Call before it enters
## the tree (EnemySpawner does).
func make_boss(health_multiplier: float, size_multiplier_: float, speed_multiplier := 1.0) -> void:
	is_boss = true
	DETECT_RANGE = INF
	SPEED *= speed_multiplier
	_boss_health_multiplier = health_multiplier
	_boss_size_multiplier = size_multiplier_

## Applies the enemy side of the player's upgrades that have affects_enemies set.
func _apply_player_upgrades() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	for upgrade: Upgrade in player.upgrades:
		if upgrade != null and upgrade.affects_enemies:
			upgrade.apply_to_enemy(self)

## Updates the health bar and the sprite's health-based size (tweened unless instant).
func _update_health_bar(instant := false) -> void:
	if _health_bar != null and _health_bar.has_method("set_ratio"):
		_health_bar.set_ratio(health / MAX_HEALTH)
	_update_sprite_size(instant)

## Scales the sprite between MIN_HEALTH_SIZE and full size by health / MAX_HEALTH.
func _update_sprite_size(instant := false) -> void:
	if sprite == null:
		return
	var target := _base_sprite_scale * get_current_size()
	if _size_tween != null:
		_size_tween.kill()
	if instant or SIZE_TWEEN_SECONDS <= 0.0 or not is_inside_tree():
		sprite.scale = target
		return
	_size_tween = create_tween()
	_size_tween.tween_property(sprite, "scale", target, SIZE_TWEEN_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Size relative to the editor size: size_multiplier times the health-based shrink.
func get_current_size() -> float:
	var ratio: float = clampf(health / MAX_HEALTH, 0.0, 1.0) if MAX_HEALTH > 0.0 else 1.0
	return size_multiplier * lerpf(MIN_HEALTH_SIZE, 1.0, ratio)

## Movement speed multiplier from the current size (smaller = faster).
func get_speed_scale() -> float:
	return SizeSpeed.speed_scale(get_current_size())

func _capture_base_size() -> void:
	if sprite != null:
		_base_sprite_scale = sprite.scale
	for child: Node in get_children():
		if child is Node2D and child != sprite:
			_base_child_transforms[child] = [child.position, child.scale]

## Makes the whole enemy bigger or smaller: the sprite, its hitbox and other children
## (the health bar is moved to stay above the sprite, but keeps its size).
func set_size_multiplier(value: float) -> void:
	size_multiplier = value
	for key: Variant in _base_child_transforms:
		if not is_instance_valid(key):
			continue
		var child := key as Node2D
		var base: Array = _base_child_transforms[child]
		child.position = base[0] * value
		if child != _health_bar:
			child.scale = base[1] * value
	_update_health_bar(true)

## Melee reach: grows with this enemy's size and with the player's, so a bulked-up
## Billy is easier to hit.
func get_attack_range() -> float:
	var player_size := _player.size_multiplier if _player != null else 1.0
	return ATTACK_RANGE * size_multiplier * player_size

func _draw() -> void:
	if not Engine.is_editor_hint() and not SHOW_DEBUG_CIRCLES:
		return
	_draw_debug_circles()

## Override in subclasses (call super()) to add extra range circles.
func _draw_debug_circles() -> void:
	draw_arc(Vector2.ZERO, get_attack_range(), 0.0, TAU, 64, Color.RED, 2.0)
	if is_finite(DETECT_RANGE):  # Bosses track the player from anywhere (INF).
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
	# Smaller enemies move faster, bigger ones slower. Scaled only for the move so code
	# that sets velocity from SPEED doesn't need to know about size.
	var speed_scale := get_speed_scale()
	velocity *= speed_scale
	move_and_slide()
	velocity /= speed_scale

## True while idle and partway through a wander move (use to pick Run vs Idle animation).
func is_wandering() -> bool:
	return current_state == STATE.IDLE and _wander_dir != Vector2.ZERO

## Alternates between standing still and short moves in a random direction.
func _apply_wander(delta: float) -> void:
	_wander_time += delta
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		if _wander_dir == Vector2.ZERO or _wander_pause_scale <= 0.0:
			_start_wander_move()
		else:
			_wander_dir = Vector2.ZERO
			_wander_timer = randf_range(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX) * _wander_pause_scale
	velocity = _wander_dir * _wander_speed

## Ends any wander move and starts a pause, so wandering resumes after a rest.
## Also restarts the SECONDS_TO_WANDER_TO_PLAYER clock.
func _stop_wandering() -> void:
	_wander_dir = Vector2.ZERO
	_wander_timer = randf_range(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX)
	_wander_time = 0.0
	_wander_pause_scale = 1.0

## Picks the next wander move. Works out the average speed needed to drift into DETECT_RANGE
## of the player by SECONDS_TO_WANDER_TO_PLAYER, then leans the move toward the player
## (and, if that isn't enough, shortens pauses and speeds up) to hit it.
func _start_wander_move() -> void:
	var dir := _pick_group_wander_direction()
	var base_speed := SPEED * WANDER_SPEED_SCALE
	var pull := 0.0
	_wander_speed = base_speed
	_wander_pause_scale = 1.0
	_wander_timer = randf_range(WANDER_MOVE_MIN, WANDER_MOVE_MAX)

	var to_player := Vector2.ZERO
	if _player != null and _player.current_state != Player.STATE.DEAD:
		to_player = _player.global_position - global_position
	if SECONDS_TO_WANDER_TO_PLAYER > 0.0 and base_speed > 0.0 and not to_player.is_zero_approx():
		# Aim a bit inside DETECT_RANGE so the enemy actually crosses it.
		var dist_left := maxf(to_player.length() - DETECT_RANGE * 0.8, 0.0)
		var time_left := maxf(SECONDS_TO_WANDER_TO_PLAYER - _wander_time, 0.5)
		var needed := dist_left / time_left  # Average px/s toward the player.
		var avg_move := (WANDER_MOVE_MIN + WANDER_MOVE_MAX) * 0.5
		var avg_pause := (WANDER_PAUSE_MIN + WANDER_PAUSE_MAX) * 0.5
		var duty := avg_move / maxf(avg_move + avg_pause, 0.001)  # Fraction of time moving.
		if needed <= base_speed * duty:
			# Leaning toward the player is enough.
			pull = needed / (base_speed * duty)
		else:
			pull = 1.0
			var needed_duty := needed / base_speed
			if needed_duty < 1.0 and avg_pause > 0.0:
				# Walk straight at them and pause less.
				_wander_pause_scale = avg_move * (1.0 - needed_duty) / needed_duty / avg_pause
			else:
				# Still behind: no pauses, and move faster (up to SPEED).
				_wander_pause_scale = 0.0
				_wander_speed = minf(needed, SPEED)
	if pull > 0.0:
		var blended := dir.lerp(to_player.normalized(), pull)
		dir = to_player.normalized() if blended.is_zero_approx() else blended.normalized()
	_wander_dir = dir

## Random direction nudged toward (or away from) the center of nearby allies, so each
## enemy slowly settles about WANDER_GROUP_DISTANCE from the middle of the group.
func _pick_group_wander_direction() -> Vector2:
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
	if dist <= get_attack_range():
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
	GGameManager.play_sfx(GGameManager.Sfx.ENEMY_HURT)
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
	# Fade to black and to full transparency at the same time, then free the enemy.
	if sprite == null:
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color(0.0, 0.0, 0.0, 0.0), DEATH_FADE_SECONDS)
	tween.tween_callback(queue_free)
