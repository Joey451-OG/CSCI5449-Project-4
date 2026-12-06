@tool
class_name PawnEnemy
extends BaseEnemy

@export var ATTACK_FRAME := 2

@export_group("Boss")
## Given to the player by each Boss Pawn hit (restarts its timer if they already have it).
@export var BOSS_BLEED: Upgrade = preload("res://resources/upgrades/bleed.tres")

## True once this pass through ATTACK_FRAME has hit, so a hit lands once per swing
## (bleeding players have no i-frames to stop repeat hits).
var _swing_has_hit := false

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
			_play_anim("Attack")
			_perform_attack()
		STATE.DEAD:
			if sprite != null:
				sprite.stop()

func _perform_attack() -> void:
	if sprite.frame != ATTACK_FRAME:
		_swing_has_hit = false
		return
	if _player != null and not _swing_has_hit:
		_swing_has_hit = true
		# A hit that lands (not into i-frames or a dash) makes a Boss Pawn's target bleed.
		var lands := not _player.is_invulnerable() and _player.current_state != Player.STATE.DEAD
		_player.take_damage(ATTACK_DAMAGE)
		if is_boss and lands and BOSS_BLEED != null and _player.current_state != Player.STATE.DEAD:
			_player.add_upgrade(BOSS_BLEED)
