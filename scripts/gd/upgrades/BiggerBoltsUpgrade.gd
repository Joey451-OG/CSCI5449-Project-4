class_name BiggerBoltsUpgrade
extends Upgrade
# Increases the magnitude of the bolt

@export var MAGNITUDE_BONUS := 0.5

func apply(_player: Player) -> void:
	_player.BOLT_SPEED *= 1.0 + MAGNITUDE_BONUS
