class_name BleedUpgrade
extends Upgrade
## Damage over time, given to the player by the Boss Pawn's hits (not offered in the upgrade
## menu). Wears off after its duration; another hit restarts the timer.

@export var DAMAGE_PER_SECOND := 4.0


func apply(player: Player) -> void:
	player.bleed_damage_per_second += DAMAGE_PER_SECOND


func remove(player: Player) -> void:
	player.bleed_damage_per_second = maxf(player.bleed_damage_per_second - DAMAGE_PER_SECOND, 0.0)
