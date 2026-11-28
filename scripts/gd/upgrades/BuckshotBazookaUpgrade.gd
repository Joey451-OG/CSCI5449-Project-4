class_name BuckshotBazookaUpgrade
extends Upgrade
## Each shot fires several smaller rockets in a spread instead of one.

@export var ROCKET_COUNT := 3
## Angle between neighbouring rockets in the spread.
@export var SPREAD_DEGREES := 20.0
## Scale applied to each rocket's sprite and explosion radius.
@export var ROCKET_SIZE := 0.6
## Scale applied to each rocket's damage.
@export var ROCKET_DAMAGE := 0.6


func apply(player: Player) -> void:
	player.rockets_per_shot = ROCKET_COUNT
	player.rocket_spread_degrees = SPREAD_DEGREES
	player.rocket_size_multiplier *= ROCKET_SIZE
	player.rocket_damage_multiplier *= ROCKET_DAMAGE
