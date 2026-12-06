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

## Radius of the spear-tip hitbox, in sprite pixels (scales with the sprite).
@export var SPEAR_TIP_RADIUS := 10.0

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
			sprite.flip_h = _attack_flip
			_play_anim(_attack_anim)
		STATE.DEAD:
			if sprite != null:
				sprite.stop()

## Only the spear tip hurts: the player must be standing where it lands.
func _get_weapon_hitbox(anim: StringName, frame: int) -> Vector3:
	if not SPEAR_TIPS.has(anim):
		return Vector3.ZERO
	var tips: Array = SPEAR_TIPS[anim]
	var tip: Vector2 = tips[clampi(frame, 0, tips.size() - 1)]
	return Vector3(tip.x, tip.y, SPEAR_TIP_RADIUS)

## Picks one of the 8 thrust directions (5 animations, mirrored for the left side).
func _choose_attack(dir: Vector2) -> Array:
	var flip := dir.x < 0.0
	var d := dir.normalized()
	if flip:
		d.x = -d.x
	var abs_x := absf(d.x)
	var abs_y := absf(d.y)
	var anim: StringName
	if abs_y < abs_x * 0.4:
		anim = &"A_or"
	elif abs_y > abs_x * 2.4:
		anim = &"A_u" if d.y < 0.0 else &"A_d"
	elif d.y < 0.0:
		anim = &"A_ur"
	else:
		anim = &"A_dr"
	return [anim, flip]
