@tool
class_name MonkEnemy
extends BaseEnemy

@export var HEAL_AMOUNT := 20.0
## Radius of the heal area around the targeted ally.
@export var HEAL_AOE_RADIUS := 120.0

@export_group("Boss")
## A Boss Monk never heals: it walks toward the player until they're within ATTACK_RANGE and
## casts its spell on them whenever the cooldown is ready. The spell leaves a red zone at the
## player's position for BOSS_ZONE_DURATION seconds that hurts the player and every other
## enemy standing in it.
## Zone radius at normal size; grows with the monk's size, like the effect sprite.
@export var BOSS_ZONE_RADIUS := 120.0
@export var BOSS_ZONE_DAMAGE_PER_TICK := 8.0
@export var BOSS_ZONE_TICK_SECONDS := 0.75
@export var BOSS_ZONE_DURATION := 3.0

const HEAL_EFFECT_ANIM := &"Heal_Effect"
const HEAL_ANIM := &"Heal"
## Turns the Boss Monk's Heal animation and effects red.
const BOSS_MATERIAL := preload("res://resources/shaders/red_shift_material.tres")

var _heal_target: BaseEnemy = null
var _follow_target: BaseEnemy = null
## Seconds left of a Boss Monk's spell animation; it stands still casting until it's 0.
var _cast_anim_left := 0.0

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
	if current_state == STATE.MOVING and not is_zero_approx(velocity.x):
		sprite.flip_h = velocity.x < 0.0
	if sprite != null:
		sprite.material = BOSS_MATERIAL if is_boss and current_state == STATE.ATTACKING else null
	match current_state:
		STATE.IDLE:
			_play_idle_anim()
		STATE.MOVING:
			_play_anim("Run")
		STATE.ATTACKING:
			_play_anim("Heal")
		STATE.DEAD:
			if sprite != null:
				sprite.stop()

## Monks act on their allies rather than the player:
## heal a wounded ally in ATTACK_RANGE, otherwise walk toward an ally in DETECT_RANGE
## (picked by _find_follow_target()) until it is within ATTACK_RANGE.
## A Boss Monk only targets the player instead (see _update_boss_state()).
func _update_state() -> void:
	if is_boss:
		_update_boss_state()
		return
	_heal_target = _find_most_wounded_ally()
	if _heal_target != null:
		_follow_target = null
		if _attack_timer <= 0.0:
			_attack_timer = ATTACK_COOLDOWN
			current_state = STATE.ATTACKING
			_perform_attack()
		elif current_state != STATE.ATTACKING:
			current_state = STATE.IDLE
		return
	_follow_target = _find_follow_target()
	if _follow_target != null and global_position.distance_to(_follow_target.global_position) > ATTACK_RANGE:
		current_state = STATE.MOVING
	else:
		current_state = STATE.IDLE

## Boss Monk: finish casting, cast on the player when in range and ready, otherwise walk
## toward them (within DETECT_RANGE) or wander. Never heals allies.
func _update_boss_state() -> void:
	_heal_target = null
	_follow_target = null
	if _cast_anim_left > 0.0:
		_cast_anim_left = maxf(_cast_anim_left - get_physics_process_delta_time(), 0.0)
		if _cast_anim_left > 0.0:
			current_state = STATE.ATTACKING
			return
	if _player == null or _player.current_state == Player.STATE.DEAD:
		current_state = STATE.IDLE
		return
	var dist := global_position.distance_to(_player.global_position)
	if dist <= ATTACK_RANGE:
		if _attack_timer <= 0.0:
			_attack_timer = ATTACK_COOLDOWN
			_cast_on_player()
		else:
			current_state = STATE.IDLE
	elif dist <= DETECT_RANGE:
		current_state = STATE.MOVING
	else:
		current_state = STATE.IDLE

func _apply_movement() -> void:
	if is_boss and current_state == STATE.MOVING and _player != null:
		velocity = (_player.global_position - global_position).normalized() * SPEED
	elif current_state == STATE.MOVING and _follow_target != null:
		velocity = (_follow_target.global_position - global_position).normalized() * SPEED
	else:
		velocity = velocity.move_toward(Vector2.ZERO, SPEED)

## Boss Monk's spell: plays one Heal animation and leaves a MonkBlightZone on the player.
func _cast_on_player() -> void:
	_heal_target = null
	_follow_target = null
	current_state = STATE.ATTACKING
	sprite.flip_h = _player.global_position.x < global_position.x
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(HEAL_ANIM):
		sprite.play(HEAL_ANIM)
		sprite.set_frame_and_progress(0, 0.0)
		_cast_anim_left = _get_animation_seconds(HEAL_ANIM)
	var zone := MonkBlightZone.new()
	zone.radius = BOSS_ZONE_RADIUS * size_multiplier
	zone.damage_per_tick = BOSS_ZONE_DAMAGE_PER_TICK
	zone.tick_seconds = BOSS_ZONE_TICK_SECONDS
	zone.duration = BOSS_ZONE_DURATION
	zone.source = self
	_setup_effect_sprite(zone)
	get_parent().add_child(zone)
	zone.global_position = _player.global_position
	zone.play(HEAL_EFFECT_ANIM)
	GGameManager.play_sfx(GGameManager.Sfx.MONK_HEAL)

## Seconds one cycle of the animation lasts at the sprite's speed.
func _get_animation_seconds(anim: StringName) -> float:
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(anim) * absf(sprite.speed_scale)
	if fps <= 0.0:
		return 0.0
	var total := 0.0
	for i in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / fps

## Gives an effect sprite the monk's frames at full size, drawn above units, and red for a boss.
func _setup_effect_sprite(effect: AnimatedSprite2D) -> void:
	effect.sprite_frames = sprite.sprite_frames
	# Full-size scale, so a wounded (shrunken) Monk's effect isn't smaller.
	effect.scale = _base_sprite_scale * size_multiplier
	effect.z_index = 1
	if is_boss:
		effect.material = BOSS_MATERIAL

func _perform_attack() -> void:
	if not is_instance_valid(_heal_target):
		return
	var center := _heal_target.global_position
	for enemy: Node in get_tree().get_nodes_in_group("enemy"):
		if enemy is BaseEnemy and center.distance_to((enemy as BaseEnemy).global_position) <= HEAL_AOE_RADIUS:
			(enemy as BaseEnemy).heal(HEAL_AMOUNT)
	_spawn_heal_effect(center)
	GGameManager.play_sfx(GGameManager.Sfx.MONK_HEAL)

## Returns the in-range enemy (including this monk) with the lowest health ratio,
## or null if nobody in range is hurt.
func _find_most_wounded_ally() -> BaseEnemy:
	var best: BaseEnemy = null
	var best_ratio := 1.0
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as BaseEnemy
		if enemy == null or enemy.current_state == STATE.DEAD:
			continue
		if global_position.distance_to(enemy.global_position) > ATTACK_RANGE:
			continue
		var ratio := enemy.health / enemy.MAX_HEALTH
		if ratio < best_ratio:
			best_ratio = ratio
			best = enemy
	return best

## Lower = preferred when choosing an ally to follow. Archers come first because they hang
## back from the fight and would otherwise be left without a healer.
func _follow_priority(enemy: BaseEnemy) -> int:
	if enemy is ArcherEnemy:
		return 0
	if enemy is PawnEnemy:
		return 1
	if enemy is LancerEnemy:
		return 2
	if enemy is MonkEnemy:
		return 3
	return 4

## Returns the other living enemy within DETECT_RANGE with the best _follow_priority()
## (archer, pawn, lancer, then monk), or null if there is none. Among allies of the same
## type it keeps the current target, otherwise picks the closest, so it doesn't flip
## between two equally good allies.
func _find_follow_target() -> BaseEnemy:
	var best: BaseEnemy = null
	var best_priority := 0
	var best_dist := 0.0
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as BaseEnemy
		if enemy == null or enemy == self or enemy.current_state == STATE.DEAD:
			continue
		var dist := global_position.distance_to(enemy.global_position)
		if dist > DETECT_RANGE:
			continue
		var priority := _follow_priority(enemy)
		var better := best == null or priority < best_priority
		if not better and priority == best_priority and best != _follow_target:
			better = enemy == _follow_target or dist < best_dist
		if better:
			best = enemy
			best_priority = priority
			best_dist = dist
	return best

func _spawn_heal_effect(at: Vector2) -> void:
	if sprite == null or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(HEAL_EFFECT_ANIM):
		return
	var effect := AnimatedSprite2D.new()
	_setup_effect_sprite(effect)
	# Added to the monk's parent so the effect stays put if the monk moves or dies.
	get_parent().add_child(effect)
	effect.global_position = at
	# Heal_Effect loops, so free the sprite after its first full cycle.
	effect.animation_looped.connect(effect.queue_free)
	effect.animation_finished.connect(effect.queue_free)
	effect.play(HEAL_EFFECT_ANIM)
