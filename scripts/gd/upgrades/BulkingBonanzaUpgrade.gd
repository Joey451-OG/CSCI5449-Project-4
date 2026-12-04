class_name BulkingBonanzaUpgrade
extends Upgrade
## Raises Billy's max health and makes him bigger (so his hitbox grows too),
## but every enemy also gets more max health and grows.

## Fractional increase to the player's max health per stack (0.3 = +30%).
@export var PLAYER_HEALTH_BONUS := 0.3
## Fractional increase to each enemy's max health per stack (0.2 = +20%).
@export var ENEMY_HEALTH_BONUS := 0.2
## Fractional increase to the player's size per stack (0.15 = 15% bigger).
@export var PLAYER_SIZE_BONUS := 0.15
## Fractional increase to each enemy's size per stack (0.1 = 10% bigger).
@export var ENEMY_SIZE_BONUS := 0.1


func apply(player: Player) -> void:
	var gained := player.MAX_HEALTH * PLAYER_HEALTH_BONUS
	player.MAX_HEALTH += gained
	# Heal by the amount gained so the new max isn't empty (heal() also updates the HUD).
	player.heal(gained)
	player.set_size_multiplier(player.size_multiplier * (1.0 + PLAYER_SIZE_BONUS))


func apply_to_enemy(enemy: BaseEnemy) -> void:
	var scale := 1.0 + ENEMY_HEALTH_BONUS
	enemy.MAX_HEALTH *= scale
	enemy.health *= scale
	# Also refreshes the health bar and health-based sprite size.
	enemy.set_size_multiplier(enemy.size_multiplier * (1.0 + ENEMY_SIZE_BONUS))
