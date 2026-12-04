extends Node

## Every upgrade in the game.
var ALL_UPGRADES: Array[Upgrade] = [
	preload("res://resources/upgrades/bigger_booms.tres"),
	preload("res://resources/upgrades/buckshot_bazooka.tres"),
	preload("res://resources/upgrades/blast_bolt.tres"),
	preload("res://resources/upgrades/bigger_bolt.tres"),
	preload("res://resources/upgrades/bulking_bonanza.tres"),
]

## How many upgrades to offer after each cleared wave.
const UPGRADE_CHOICES := 3
const HEAL_ON_UPGRADE := 50

var _spawner: EnemySpawner = null


func _ready() -> void:
	# Autoloads are ready before the main scene, so wait a frame for it to load.
	await get_tree().process_frame
	start_waves()


## Hooks up the current scene's spawner and spawns the first wave.
## Each cleared wave then offers upgrades; choosing one spawns the next wave.
func start_waves() -> void:
	_spawner = get_current_spawner()
	if _spawner == null:
		push_warning("GameManager: no EnemySpawner in the current scene.")
		return
	if not _spawner.wave_cleared.is_connected(_on_wave_cleared):
		_spawner.wave_cleared.connect(_on_wave_cleared)
	_spawner.spawn_wave()


## Returns the EnemySpawner in the current scene, or null if it has none.
func get_current_spawner() -> EnemySpawner:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for node: Node in get_tree().get_nodes_in_group(EnemySpawner.GROUP):
		if scene == node or scene.is_ancestor_of(node):
			return node as EnemySpawner
	return null


## Reloads the current scene and starts the waves over (used by the Game Over screen).
## Upgrades live on the Player node, so they reset with the scene.
func restart_game() -> void:
	get_tree().paused = false
	_spawner = null
	get_tree().reload_current_scene()
	await get_tree().scene_changed
	start_waves()


## Spawns one wave from the current scene's EnemySpawner. Returns the spawned enemies.
func spawn_wave() -> Array[BaseEnemy]:
	var spawner := get_current_spawner()
	if spawner == null:
		push_warning("GameManager: no EnemySpawner in the current scene.")
		return []
	return spawner.spawn_wave()


func get_player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


## Upgrades the player can still take (not already at max stacks).
func get_available_upgrades() -> Array[Upgrade]:
	var player := get_player()
	if player == null:
		return []
	var available: Array[Upgrade] = []
	for upgrade: Upgrade in ALL_UPGRADES:
		if player.can_take_upgrade(upgrade):
			available.append(upgrade)
	return available


## Gives the player an upgrade. Returns false if there's no player or it's at max stacks.
func give_upgrade(upgrade: Upgrade) -> bool:
	var player := get_player()
	return player != null and player.add_upgrade(upgrade)


## Called by the upgrade menu when the player picks an upgrade.
func choose_upgrade(upgrade: Upgrade) -> void:
	give_upgrade(upgrade)
	get_tree().paused = false
	if is_instance_valid(_spawner):
		_spawner.spawn_wave()


func _on_wave_cleared(wave_number: int) -> void:
	# Deferred: enemies also leave the tree when the scene is being freed, so check
	# afterwards that the spawner is still around before pausing the game.
	_offer_upgrades.call_deferred(wave_number)


func _offer_upgrades(wave_number: int) -> void:
	if not is_instance_valid(_spawner) or not _spawner.is_inside_tree():
		return
	var player := get_player()
	if player == null or player.current_state == Player.STATE.DEAD:
		return
	player.heal(HEAL_ON_UPGRADE)
	var choices := get_available_upgrades()
	choices.shuffle()
	choices = choices.slice(0, UPGRADE_CHOICES)
	if choices.is_empty():
		_spawner.spawn_wave()
		return
	get_tree().paused = true
	GSharedBus.upgrade_choices_offered.emit(wave_number, choices)
