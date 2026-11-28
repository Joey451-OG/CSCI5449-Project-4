class_name BiggerBoomsUpgrade
extends Upgrade
## Increases the explosion radius of every rocket (and Blast Bolt).

## Fractional increase per stack (0.3 = +30%).
@export var RADIUS_BONUS := 0.3


func apply(player: Player) -> void:
	player.explosion_radius_multiplier *= 1.0 + RADIUS_BONUS
