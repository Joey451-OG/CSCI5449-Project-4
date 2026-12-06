class_name HealUpgrade
extends Upgrade
## Restores a flat amount of health. Offered on every upgrade screen (GGameManager.HEAL_UPGRADE),
## below the regular choices, and taking it uses up that screen's pick.

@export var HEAL_AMOUNT := 50.0


func apply(player: Player) -> void:
	player.heal(HEAL_AMOUNT)
