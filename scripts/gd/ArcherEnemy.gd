@tool
class_name ArcherEnemy
extends BaseEnemy
## Keeps between FLEE_DISTANCE and PREFERRED_DISTANCE (+50) of the player and shoots arrows.
## Never moves and shoots at once: it stands still while its Fire animation plays.
## Inside that wanted range it has no reason to move, so it fires as soon as its cooldown
## is ready. Outside it (repositioning), it first stops and plays one full Idle cycle
## (the wind-up) before each shot, then goes back to moving once the shot is done.

@export var PREFERRED_DISTANCE := 300.0
@export var FLEE_DISTANCE := 150.0

@export_group("Boss")
## Arrows a Boss Archer fires per shot, fanned out around the aim like a buckshot.
@export var BOSS_ARROW_COUNT := 3
## Angle between neighbouring arrows in a Boss Archer's spread.
@export var BOSS_ARROW_SPREAD_DEGREES := 15.0

const ARROW_SCENE := preload("res://scenes/Arrow.tscn")
const IDLE_ANIM := &"Idle"
const FIRE_ANIM := &"Fire"
## Past PREFERRED_DISTANCE by more than this, the archer walks toward the player.
const PREFERRED_DISTANCE_SLACK := 50.0

## Seconds left of the current shot's Fire animation; the archer stands still until it's 0.
var _fire_anim_left := 0.0
## Seconds left of the wind-up before a shot; < 0 when not winding up.
var _windup_left := -1.0
## True while standing still in IDLE because the player is in range (waiting for the
## cooldown inside the wanted range, or winding up): stops BaseEnemy's wandering.
var _holding := false

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
	if _player != null and (current_state == STATE.MOVING or _holding):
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

## True when the archer is happy with its distance to the player and won't move.
func _is_in_wanted_range(dist: float) -> bool:
	return dist >= FLEE_DISTANCE and dist <= PREFERRED_DISTANCE + PREFERRED_DISTANCE_SLACK

func is_winding_up() -> bool:
	return _windup_left >= 0.0

func _update_state() -> void:
	var delta := get_physics_process_delta_time()
	_holding = false
	# Finish the current shot before doing anything else (no moving while firing).
	if _fire_anim_left > 0.0:
		_fire_anim_left = maxf(_fire_anim_left - delta, 0.0)
		if _fire_anim_left > 0.0:
			current_state = STATE.ATTACKING
			return
	if _player == null:
		_windup_left = -1.0
		current_state = STATE.IDLE
		return
	var dist := global_position.distance_to(_player.global_position)
	if dist > get_attack_range():
		_windup_left = -1.0
		current_state = STATE.MOVING if dist <= DETECT_RANGE else STATE.IDLE
		return
	var in_wanted_range := _is_in_wanted_range(dist)
	if _attack_timer <= 0.0:
		if in_wanted_range:
			_fire()
			return
		# Wants to move and shoot: stop and wind up first.
		if not is_winding_up():
			_start_windup()
		else:
			_windup_left = maxf(_windup_left - delta, 0.0)
		if _windup_left <= 0.0:
			_fire()
			return
		_hold()
		return
	# Cooldown running: reposition if needed, otherwise stand and wait.
	_windup_left = -1.0
	if in_wanted_range:
		_hold()
	else:
		current_state = STATE.MOVING

## Stands still in IDLE (Idle animation, facing the player) instead of wandering.
func _hold() -> void:
	_holding = true
	current_state = STATE.IDLE

## Starts one full Idle cycle from its first frame.
func _start_windup() -> void:
	_windup_left = _get_animation_seconds(IDLE_ANIM)
	_stop_wandering()  # So Idle plays, not Run.
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(IDLE_ANIM):
		sprite.play(IDLE_ANIM)
		sprite.set_frame_and_progress(0, 0.0)

## Shoots now and stands still for one full Fire animation.
func _fire() -> void:
	_windup_left = -1.0
	_attack_timer = ATTACK_COOLDOWN
	_fire_anim_left = _get_animation_seconds(FIRE_ANIM)
	current_state = STATE.ATTACKING
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(FIRE_ANIM):
		sprite.play(FIRE_ANIM)
		sprite.set_frame_and_progress(0, 0.0)
	_perform_attack()

## Stands still instead of wandering while holding position near the player.
func _apply_wander(delta: float) -> void:
	if _holding:
		_stop_wandering()
		velocity = velocity.move_toward(Vector2.ZERO, SPEED)
		return
	super(delta)

func _apply_movement() -> void:
	if _player == null or current_state != STATE.MOVING:
		velocity = velocity.move_toward(Vector2.ZERO, SPEED)
		return
	var dist := global_position.distance_to(_player.global_position)
	if dist < FLEE_DISTANCE:
		velocity = (global_position - _player.global_position).normalized() * SPEED
	elif dist > PREFERRED_DISTANCE + PREFERRED_DISTANCE_SLACK:
		velocity = (_player.global_position - global_position).normalized() * SPEED
	else:
		velocity = velocity.move_toward(Vector2.ZERO, SPEED)

## Seconds one cycle of the given animation lasts at the sprite's current speed_scale.
func _get_animation_seconds(anim: StringName) -> float:
	if sprite == null or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return 0.0
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(anim) * absf(sprite.speed_scale)
	if fps <= 0.0:
		return 0.0
	var total := 0.0
	for i in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / fps

## Fires an arrow at the player's current position (a Boss Archer fires BOSS_ARROW_COUNT in a
## spread); damage is only dealt by arrows that hit.
func _perform_attack() -> void:
	if _player == null:
		return
	sprite.flip_h = _player.global_position.x < global_position.x
	var aim := _player.global_position - global_position
	var count := maxi(BOSS_ARROW_COUNT, 1) if is_boss else 1
	for i in count:
		var angle := deg_to_rad((i - (count - 1) / 2.0) * BOSS_ARROW_SPREAD_DEGREES)
		var arrow := ARROW_SCENE.instantiate() as Arrow
		# Added to the archer's parent so the arrow flies independently of the archer.
		get_parent().add_child(arrow)
		arrow.launch(global_position, aim.rotated(angle), ATTACK_DAMAGE)
	GGameManager.play_sfx(GGameManager.Sfx.ARCHER_FIRE)
