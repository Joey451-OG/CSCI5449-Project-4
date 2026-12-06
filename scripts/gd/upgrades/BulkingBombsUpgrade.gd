class_name BulkingBombs
extends Upgrade

@export var BOMB_DAMAGE_PERCENTAGE := 0.1

func apply(player: Player) -> void:
	player.rocket_damage_multiplier *= 1 + BOMB_DAMAGE_PERCENTAGE

func apply_to_enemy(_enemy: BaseEnemy) -> void:
	_enemy.ATTACK_DAMAGE *= 1 + BOMB_DAMAGE_PERCENTAGE
