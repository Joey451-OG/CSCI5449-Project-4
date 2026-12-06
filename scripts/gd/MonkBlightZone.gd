class_name MonkBlightZone
extends AnimatedSprite2D
## Damaging zone left by a Boss Monk's spell (MonkEnemy). Stays where it was cast, looping the
## red Heal_Effect animation for `duration` seconds. Every `tick_seconds` (starting at once) it
## damages whoever is inside `radius` at that moment: the player and any enemy except the
## monk that cast it, so an enemy that walks in after the player leaves gets hurt.
## Pauses with the game.

var radius := 120.0
var damage_per_tick := 8.0
var tick_seconds := 0.75
var duration := 3.0
## The monk that cast it; it isn't hurt by its own zone.
var source: Node = null

var _time_left := 0.0
var _tick_left := 0.0


func _ready() -> void:
	_time_left = duration
	# Keep looping for the whole duration, even if the animation isn't set to loop.
	animation_finished.connect(func() -> void: play(animation))


func _physics_process(delta: float) -> void:
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += tick_seconds
		_deal_damage()
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()


func _deal_damage() -> void:
	var player := GGameManager.get_player()
	if player != null and global_position.distance_to(player.global_position) <= radius:
		player.take_damage(damage_per_tick)
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as BaseEnemy
		if enemy == null or enemy == source or enemy.current_state == BaseEnemy.STATE.DEAD:
			continue
		if global_position.distance_to(enemy.global_position) <= radius:
			enemy.take_damage(damage_per_tick)
