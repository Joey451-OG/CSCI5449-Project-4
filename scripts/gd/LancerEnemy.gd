@tool
class_name LancerEnemy
extends BaseEnemy

## Spear tip position for each frame of each attack animation, in sprite pixels from the
## frame's center, facing right (unflipped). Measured from the Lancer_*_Attack sprite sheets;
## update these if the sprite frames change.
const SPEAR_TIPS := {
	&"A_or": [Vector2(146, 11), Vector2(146, 11), Vector2(110, 8)],
	&"A_u": [Vector2(4, -114), Vector2(4, -114), Vector2(6, -85)],
	&"A_d": [Vector2(-7, 141), Vector2(-7, 141), Vector2(0, 113)],
	&"A_ur": [Vector2(99, -72), Vector2(99, -72), Vector2(80, -53)],
	&"A_dr": [Vector2(82, 113), Vector2(82, 113), Vector2(64, 89)],
}

var _attack_anim := "A_or"
var _flip_attack := false
## Each attack can damage the player at most once.
var _attack_has_hit := false

@onready var spear_tip: Area2D = $SpearTip

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
	match current_state:
		STATE.IDLE:
			_play_idle_anim()
		STATE.MOVING:
			if _player != null:
				sprite.flip_h = _player.global_position.x < global_position.x
			_play_anim("Run")
		STATE.ATTACKING:
			sprite.flip_h = _flip_attack
			_play_anim(_attack_anim)
		STATE.DEAD:
			if sprite != null:
				sprite.stop()

func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint():
		return
	_update_spear_tip()

## Moves the SpearTip hitbox to the spear's tip on the current attack frame and
## damages the player only if the tip overlaps their hitbox.
func _update_spear_tip() -> void:
	if current_state != STATE.ATTACKING or not SPEAR_TIPS.has(sprite.animation):
		return
	var tips: Array = SPEAR_TIPS[sprite.animation]
	var tip: Vector2 = tips[clampi(sprite.frame, 0, tips.size() - 1)]
	if sprite.flip_h:
		tip.x = -tip.x
	spear_tip.position = sprite.position + tip * sprite.scale
	if _attack_has_hit:
		return
	for body: Node2D in spear_tip.get_overlapping_bodies():
		if body is Player:
			(body as Player).take_damage(ATTACK_DAMAGE)
			_attack_has_hit = true
			return

func _perform_attack() -> void:
	if _player == null:
		return
	var dir := (_player.global_position - global_position).normalized()
	_flip_attack = dir.x < 0
	var d := dir
	if _flip_attack:
		d.x = -d.x
	var abs_x := absf(d.x)
	var abs_y := absf(d.y)
	if abs_y < abs_x * 0.4:
		_attack_anim = "A_or"
	elif abs_y > abs_x * 2.4:
		_attack_anim = "A_u" if d.y < 0.0 else "A_d"
	elif d.y < 0.0:
		_attack_anim = "A_ur"
	else:
		_attack_anim = "A_dr"
	# Damage is dealt in _update_spear_tip() if the spear tip reaches the player.
	_attack_has_hit = false
