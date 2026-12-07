class_name BlastBoltUpgrade
extends Upgrade
## Bolting leaves an explosion where the bolt started.


func apply(player: Player) -> void:
	player.bolt_leaves_explosion = true
