class_name BulkingBonanzaUpgrade
extends Upgrade
## Raises Billy's max health, but every enemy's max health goes up too.

## Fractional increase to the player's max health per stack (0.3 = +30%).
@export var PLAYER_HEALTH_BONUS := 0.3
## Fractional increase to each enemy's max health per stack (0.2 = +20%).
@export var ENEMY_HEALTH_BONUS := 0.2


func apply(player: Player) -> void:
	var gained := player.MAX_HEALTH * PLAYER_HEALTH_BONUS
	player.MAX_HEALTH += gained
	# Heal by the amount gained so the new max isn't empty (heal() also updates the HUD).
	player.heal(gained)


func apply_to_enemy(enemy: BaseEnemy) -> void:
	var scale := 1.0 + ENEMY_HEALTH_BONUS
	enemy.MAX_HEALTH *= scale
	enemy.health *= scale
	enemy._update_health_bar()
