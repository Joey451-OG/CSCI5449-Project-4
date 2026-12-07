class_name SpeedUpgrade
extends Upgrade

@export var SPEED_BUFF_PERCENTAGE := 0.2

func apply(_player: Player) -> void:
	_player.SPEED *= 1 + SPEED_BUFF_PERCENTAGE
