class_name BlastBoltUpgrade
extends Upgrade
## Dashing leaves an explosion where the dash started.


func apply(player: Player) -> void:
	player.dash_leaves_explosion = true
