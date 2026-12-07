@tool
class_name PawnEnemy
extends BaseEnemy

## The Attack frame whose axe swipe can hit.
@export var ATTACK_FRAME := 2
## The axe swipe on ATTACK_FRAME, as Vector3(x, y, radius) in sprite pixels from the frame's
## center, facing right. Measured from Pawn_Interact Axe.png (the swipe in front of the pawn
## spans about x 15..57, y 8..35); update it if the sprite frames change.
@export var AXE_HITBOX := Vector3(36, 22, 22)

@export_group("Boss")
## Given to the player by each Boss Pawn hit (restarts its timer if they already have it).
@export var BOSS_BLEED: Upgrade = preload("res://resources/upgrades/bleed.tres")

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
			sprite.flip_h = _attack_flip
			_play_anim("Attack")
		STATE.DEAD:
			if sprite != null:
				sprite.stop()

func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and current_state == STATE.ATTACKING:
		# Attack loops while the player stays in reach. Each swing can hit once (bleeding
		# players have no i-frames to stop repeat hits), and turns to face the player first.
		if sprite.animation == &"Attack" and sprite.frame != ATTACK_FRAME:
			_attack_has_hit = false
			if sprite.frame == 0 and _player != null:
				_attack_flip = _player.get_hitbox_center().x < global_position.x
	super(delta)

func _get_weapon_hitbox(anim: StringName, frame: int) -> Vector3:
	if anim == &"Attack" and frame == ATTACK_FRAME:
		return AXE_HITBOX
	return Vector3.ZERO

## A Boss Pawn hit that lands (not into i-frames or a bolt) makes the player bleed.
func _on_weapon_hit(player: Player) -> void:
	var lands := not player.is_invulnerable()
	player.take_damage(ATTACK_DAMAGE)
	if is_boss and lands and BOSS_BLEED != null and player.current_state != Player.STATE.DEAD:
		player.add_upgrade(BOSS_BLEED)
