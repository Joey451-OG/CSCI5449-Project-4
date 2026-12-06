class_name Player
extends CharacterBody2D

## Emitted when the player presses Fire.
signal fired
## Emitted when a dash starts, with the position it started from.
signal dashed(from: Vector2)
## Emitted when the dash animation finishes, with the position the dash started from.
signal dash_finished(from: Vector2)
## Emitted when the player takes damage and starts the "hurt" animation / invulnerability.
signal hurt

@export var DASH_INPUTS_NEEDED := 2
@export var DASH_SPEED := 1000
@export var SPEED = 300.0
@export var MAX_HEALTH := 100.0
## Groups the player can pass through during the dash's blank frames
## (DASH_MOVE_START_FRAME..DASH_MOVE_END_FRAME). Anything not in one of these groups stays solid.
@export var PHASE_THROUGH_GROUPS: Array[StringName] = [&"enemy"]
## Upgrades the player owns. Any set here in the editor are applied on spawn (handy for testing).
@export var upgrades: Array[Upgrade] = []

@export_group("Size")
## Sprite size at 0 health, as a fraction of full size: Billy shrinks as he takes damage.
@export_range(0.1, 1.0) var MIN_HEALTH_SIZE := 0.6
## Seconds to grow or shrink to the new size after taking damage or healing.
@export var SIZE_TWEEN_SECONDS := 0.15
@export_group("")

# Stats changed by upgrades (see scripts/gd/upgrades/). Read by Bazooka.gd.
var explosion_radius_multiplier := 1.0
var rockets_per_shot := 1
var rocket_spread_degrees := 0.0
var rocket_size_multiplier := 1.0
var rocket_damage_multiplier := 1.0
var dash_leaves_explosion := false
## Health lost per second (Bleed, from the Boss Pawn). Dealt once every BLEED_TICK_SECONDS
## with the hurt sound (no hurt animation). Dashing blocks the damage, but the Bleed timer and
## tick timer keep running. While it's above 0,
## getting hurt gives no i-frames (see has_hurt_iframes()).
var bleed_damage_per_second := 0.0
## Shots per second relative to the base rate. The base cooldown is the length of the
## "shoot" animation, and the animation plays this much faster, so the two always match.
var fire_rate_multiplier := 1.0
## Overall size (Bulking Bonanza). Scales the sprite, hitbox and other children; change it
## with set_size_multiplier(). Bigger also means easier to hit.
var size_multiplier := 1.0
## Editor [position, scale] of each child scaled by size_multiplier (not the sprite).
var _base_child_transforms := {}
## The sprite's editor scale, before health and size_multiplier are applied.
var _base_sprite_scale := Vector2.ONE
var _size_tween: Tween

@onready var player_sprite: AnimatedSprite2D = $PlayerSprite
## Little "∞" above the player, shown while invulnerable (dashing or hurt).
@onready var invulnerable_icon: CanvasItem = $InvulnerableIcon
## Billy's hitbox; melee enemies measure their weapon against it (distance_to_hitbox()).
@onready var hitbox: CollisionShape2D = $CollisionShape2D

var health: float

const JUMP_VELOCITY = -400.0
const DASH_ANIMATION_LENGTH_IN_SECONDS = 0.5
const DASH_FRAME_COUNT = 11
const DASH_MOVE_START_FRAME = 4  # zero-indexed, first "empty" frame
const DASH_MOVE_END_FRAME = 6    # zero-indexed, last "empty" frame (inclusive)
## Seconds between bleed damage ticks.
const BLEED_TICK_SECONDS := 0.5

enum STATE {
	IDLE,
	MOVING,
	DASHING,
	FIRING,
	DEAD
}

var current_state : STATE = STATE.IDLE
var bazooka_state : STATE = STATE.IDLE
var isLookingRight : bool = true
var _seen_dash_inputs := 0
var _fire_cooldown_left := 0.0
var _dash_dir := Vector2.ZERO
var _dash_time_left := 0.0
var _dash_start := Vector2.ZERO
## Seconds left in the "hurt" animation; the player is invulnerable while this is above 0.
var _hurt_time_left := 0.0
## True while dashing or hurt: health is INF and the real value is kept in _health_before_dash.
var _invulnerable := false
var _health_before_dash := 0.0
## Bodies given a collision exception while phasing; cleared when phasing ends.
var _phased_bodies: Array[PhysicsBody2D] = []
## Upgrade id -> seconds left, for timed upgrades (Upgrade.duration > 0).
var _upgrade_time_left := {}
var _bleed_tick_left := BLEED_TICK_SECONDS

func _ready() -> void:
	health = MAX_HEALTH
	add_to_group("player")
	_capture_base_size()  # Before upgrades, which may change the size.
	for upgrade: Upgrade in upgrades:
		if upgrade != null:
			upgrade.apply(self)
	# Deferred so UI nodes that load after the player still get the starting value.
	_emit_health_changed.call_deferred()

func _capture_base_size() -> void:
	_base_sprite_scale = player_sprite.scale
	for child: Node in get_children():
		# Shadows holds the aim shadow, which marks the target, not part of Billy.
		# The sprite is sized separately (it also shrinks with health).
		if child == player_sprite or child.name == &"Shadows":
			continue
		if child is Node2D or child is Control:
			_base_child_transforms[child] = [child.get("position"), child.get("scale")]

## Makes Billy bigger or smaller: sprite, hitbox, the ∞ icon, and the bazooka's orbit
## (Bazooka.gd multiplies its orbit radius by size_multiplier).
func set_size_multiplier(value: float) -> void:
	size_multiplier = value
	for key: Variant in _base_child_transforms:
		if not is_instance_valid(key):
			continue
		var child := key as CanvasItem
		var base: Array = _base_child_transforms[child]
		child.set("position", base[0] * value)
		child.set("scale", base[1] * value)
	_update_sprite_size(true)

## Health without the temporary INF used while invulnerable.
func get_real_health() -> float:
	return _health_before_dash if _invulnerable else health

## Size relative to the editor size: size_multiplier times the health-based shrink.
func get_current_size() -> float:
	var ratio: float = clampf(get_real_health() / MAX_HEALTH, 0.0, 1.0) if MAX_HEALTH > 0.0 else 1.0
	return size_multiplier * lerpf(MIN_HEALTH_SIZE, 1.0, ratio)

## Movement speed multiplier from the current size (smaller = faster). Applies to walking and dashing.
func get_speed_scale() -> float:
	return SizeSpeed.speed_scale(get_current_size())

## Scales the sprite to get_current_size() (tweened unless instant).
func _update_sprite_size(instant := false) -> void:
	var target := _base_sprite_scale * get_current_size()
	if _size_tween != null:
		_size_tween.kill()
	if instant or SIZE_TWEEN_SECONDS <= 0.0 or not is_inside_tree():
		player_sprite.scale = target
		return
	_size_tween = create_tween()
	_size_tween.tween_property(player_sprite, "scale", target, SIZE_TWEEN_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Number of times the player has taken the given upgrade.
func upgrade_count(upgrade: Upgrade) -> int:
	var count := 0
	for owned: Upgrade in upgrades:
		if owned != null and owned.id == upgrade.id:
			count += 1
	return count

func can_take_upgrade(upgrade: Upgrade) -> bool:
	return upgrade.max_stacks <= 0 or upgrade_count(upgrade) < upgrade.max_stacks

## Gives the player an upgrade and applies it. Returns false if it's already at max stacks.
## A timed upgrade (duration > 0) restarts its timer when taken again, even at max stacks.
func add_upgrade(upgrade: Upgrade) -> bool:
	if upgrade == null:
		return false
	if upgrade.duration > 0.0 and upgrade_count(upgrade) > 0:
		_upgrade_time_left[upgrade.id] = upgrade.duration
	if not can_take_upgrade(upgrade):
		return upgrade.duration > 0.0 and upgrade_count(upgrade) > 0
	if upgrade.instant:
		upgrade.apply(self)
		return true
	if upgrade.duration > 0.0:
		_upgrade_time_left[upgrade.id] = upgrade.duration
	upgrades.append(upgrade)
	upgrade.apply(self)
	# Enemies already alive get it now; ones spawned later apply it in BaseEnemy._ready().
	if upgrade.affects_enemies:
		for node: Node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as BaseEnemy
			if enemy != null and enemy.current_state != BaseEnemy.STATE.DEAD:
				upgrade.apply_to_enemy(enemy)
	GSharedBus.upgrade_acquired.emit(upgrade)
	return true

## Seconds until a timed upgrade wears off (0 if the player doesn't have it or it's permanent).
func get_upgrade_time_left(upgrade: Upgrade) -> float:
	return _upgrade_time_left.get(upgrade.id, 0.0)

## Counts down timed upgrades and removes every stack of one when its time runs out.
func _tick_timed_upgrades(delta: float) -> void:
	for id: StringName in _upgrade_time_left.keys():
		_upgrade_time_left[id] -= delta
		if _upgrade_time_left[id] > 0.0:
			continue
		_upgrade_time_left.erase(id)
		var removed: Upgrade = null
		for i in range(upgrades.size() - 1, -1, -1):
			var owned := upgrades[i]
			if owned != null and owned.id == id:
				upgrades.remove_at(i)
				owned.remove(self)
				removed = owned
		if removed != null:
			GSharedBus.upgrade_removed.emit(removed)

## Deals bleed_damage_per_second in ticks of BLEED_TICK_SECONDS.
func _tick_bleed(delta: float) -> void:
	if bleed_damage_per_second <= 0.0:
		_bleed_tick_left = BLEED_TICK_SECONDS
		return
	_bleed_tick_left -= delta
	if _bleed_tick_left <= 0.0:
		_bleed_tick_left += BLEED_TICK_SECONDS
		take_damage(bleed_damage_per_second * BLEED_TICK_SECONDS, false)

## Loses health (with the hurt sound) unless dead or invulnerable (e.g. dashing). With hurts
## (the default) it also plays the hurt animation, which gives i-frames unless bleeding;
## damage over time (bleed) passes false.
func take_damage(amount: float, hurts := true) -> void:
	if current_state == STATE.DEAD or _invulnerable:
		return
	health = maxf(health - amount, 0.0)
	_emit_health_changed()
	GGameManager.play_sfx(GGameManager.Sfx.PLAYER_HURT)
	if health <= 0.0:
		_die()
		return
	if not hurts:
		return
	# Invulnerable for the length of the "hurt" animation (unless bleeding).
	_hurt_time_left = _get_animation_length(&"hurt")
	if _hurt_time_left > 0.0:
		_update_invulnerability()
		hurt.emit()

func heal(amount: float) -> void:
	if current_state == STATE.DEAD:
		return
	if _invulnerable:
		# Heal the real health, not the temporary INF.
		_health_before_dash = minf(_health_before_dash + amount, MAX_HEALTH)
	else:
		health = minf(health + amount, MAX_HEALTH)
	_emit_health_changed()

func _emit_health_changed() -> void:
	# Sends the real health (not the temporary INF) plus whether the player is invulnerable.
	GSharedBus.player_health_changed.emit(get_real_health(), MAX_HEALTH, _invulnerable)
	# Every health change comes through here, so this keeps Billy's size in step with it.
	_update_sprite_size()

## Seconds between shots: the "shoot" animation's length divided by fire_rate_multiplier.
## player_animated_sprite.gd plays the animation at fire_rate_multiplier speed to match.
func get_fire_cooldown() -> float:
	return _get_animation_length(&"shoot") / maxf(fire_rate_multiplier, 0.001)

## Length in seconds of one of the player's animations at normal speed (0 if it doesn't exist).
func _get_animation_length(anim: StringName) -> float:
	var frames := player_sprite.sprite_frames
	if frames == null or not frames.has_animation(anim):
		return 0.0
	var speed := frames.get_animation_speed(anim)
	if speed <= 0.0:
		return 0.0
	var total_duration := 0.0
	for i in frames.get_frame_count(anim):
		total_duration += frames.get_frame_duration(anim, i)
	return total_duration / speed

## Center of Billy's hitbox (CollisionShape2D) in global coordinates.
func get_hitbox_center() -> Vector2:
	return hitbox.global_position

## Distance from a global point to the edge of Billy's hitbox (0 or less when inside).
## Follows the hitbox's size, so a bulked-up Billy is easier to reach. Melee enemies use
## this to tell whether their weapon touches him.
func distance_to_hitbox(point: Vector2) -> float:
	var xform := hitbox.global_transform
	var local := xform.affine_inverse() * point
	var scale_factor := xform.get_scale().x  # Billy is always scaled evenly.
	var shape := hitbox.shape
	var dist: float
	if shape is CapsuleShape2D:
		var capsule := shape as CapsuleShape2D
		var half_segment := maxf(capsule.height * 0.5 - capsule.radius, 0.0)
		var closest := Vector2(0.0, clampf(local.y, -half_segment, half_segment))
		dist = local.distance_to(closest) - capsule.radius
	elif shape is CircleShape2D:
		dist = local.length() - (shape as CircleShape2D).radius
	elif shape is RectangleShape2D:
		var half := (shape as RectangleShape2D).size * 0.5
		var outside := (local.abs() - half).max(Vector2.ZERO)
		dist = outside.length() if outside != Vector2.ZERO else maxf(absf(local.x) - half.x, absf(local.y) - half.y)
	else:
		dist = local.length()
	return dist * scale_factor

## True while the "hurt" animation is playing after taking damage.
func is_hurt() -> bool:
	return _hurt_time_left > 0.0

## True while dashing or hurt (health is INF). Arrows pass through the player while this is true.
func is_invulnerable() -> bool:
	return _invulnerable

## False while bleeding: getting hurt still plays the hurt animation but gives no i-frames.
func has_hurt_iframes() -> bool:
	return bleed_damage_per_second <= 0.0

## Invulnerable while dashing, or hurt and not bleeding.
func _update_invulnerability() -> void:
	_set_invulnerable(current_state == STATE.DASHING or (is_hurt() and has_hurt_iframes()))

## Invulnerability: health is set to INF, then restored when it ends.
func _set_invulnerable(on: bool) -> void:
	if on == _invulnerable:
		return
	if on:
		_health_before_dash = health
		health = INF
	else:
		health = _health_before_dash
	_invulnerable = on
	invulnerable_icon.visible = on
	_emit_health_changed()

## Turns collision with every body in PHASE_THROUGH_GROUPS off (on = true) or back on.
func _set_phasing(on: bool) -> void:
	var phasing := not _phased_bodies.is_empty()
	if on == phasing:
		return
	if on:
		for group: StringName in PHASE_THROUGH_GROUPS:
			for node: Node in get_tree().get_nodes_in_group(group):
				if node is PhysicsBody2D and node != self and not _phased_bodies.has(node):
					add_collision_exception_with(node)
					_phased_bodies.append(node)
	else:
		for body: PhysicsBody2D in _phased_bodies:
			if is_instance_valid(body):
				remove_collision_exception_with(body)
		_phased_bodies.clear()

func _die() -> void:
	current_state = STATE.DEAD
	bazooka_state = STATE.IDLE
	velocity = Vector2.ZERO
	GSharedBus.player_died.emit()

func _process(delta: float) -> void:
	if current_state == STATE.DEAD:
		return
	_fire_cooldown_left = maxf(_fire_cooldown_left - delta, 0.0)
	if Input.is_action_just_pressed("Fire") and _fire_cooldown_left <= 0.0:
		_fire_cooldown_left = get_fire_cooldown()
		bazooka_state = STATE.FIRING
		GGameManager.play_sfx(GGameManager.Sfx.PLAYER_SHOOT)
		fired.emit()
	

func _physics_process(delta: float) -> void:
	if current_state == STATE.DEAD:
		return
	_tick_timed_upgrades(delta)
	# Bleed starting or wearing off turns hurt i-frames off or back on.
	_update_invulnerability()
	_tick_bleed(delta)
	if current_state == STATE.DEAD:
		return  # Bled out.
	if _hurt_time_left > 0.0:
		_hurt_time_left = maxf(_hurt_time_left - delta, 0.0)
		if _hurt_time_left <= 0.0:
			_update_invulnerability()
	if Input.is_action_just_pressed("Dash"):
		_seen_dash_inputs += 1

	# Start a dash
	if current_state != STATE.DASHING and _seen_dash_inputs >= DASH_INPUTS_NEEDED:
		_seen_dash_inputs = 0
		var dir := velocity.normalized()  # or your input direction vector
		if dir != Vector2.ZERO:
			_dash_dir = dir
			_dash_time_left = DASH_ANIMATION_LENGTH_IN_SECONDS
			current_state = STATE.DASHING
			_dash_start = global_position
			_update_invulnerability()
			GGameManager.play_sfx(GGameManager.Sfx.PLAYER_DASH)
			dashed.emit(_dash_start)

	if current_state == STATE.DASHING:
		var elapsed := DASH_ANIMATION_LENGTH_IN_SECONDS - _dash_time_left
		var frame_duration := DASH_ANIMATION_LENGTH_IN_SECONDS / DASH_FRAME_COUNT
		var move_start := DASH_MOVE_START_FRAME * frame_duration
		var move_end := (DASH_MOVE_END_FRAME + 1) * frame_duration
		var in_blank_frames := elapsed >= move_start and elapsed < move_end
		_set_phasing(in_blank_frames)
		if in_blank_frames:
			velocity = _dash_dir * DASH_SPEED
		else:
			velocity = Vector2.ZERO
		_dash_time_left -= delta
		if _dash_time_left <= 0.0:
			current_state = STATE.IDLE
			_set_phasing(false)
			_update_invulnerability()  # Stays on if the player is still hurt.
			dash_finished.emit(_dash_start)
		
	else:
		
		# Get the input direction and handle the movement/deceleration.
		# As good practice, you should replace UI actions with custom gameplay actions.
		var hor_dir := Input.get_axis("Left", "Right")
		var ver_dir := Input.get_axis("Up", "Down")
		
		if hor_dir:
			velocity.x = hor_dir * SPEED
			isLookingRight = true if hor_dir > 0 else false
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)
		
		if ver_dir:
			velocity.y = ver_dir * SPEED
		else:
			velocity.y = move_toward(velocity.y, 0, SPEED)
		
		if hor_dir or ver_dir:
			current_state = STATE.MOVING
		else: 
			current_state = STATE.IDLE
	
	# Smaller Billy moves (and dashes) faster, bigger Billy slower. Scaled only for the move.
	var speed_scale := get_speed_scale()
	velocity *= speed_scale
	move_and_slide()
	velocity /= speed_scale
