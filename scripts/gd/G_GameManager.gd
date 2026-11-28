extends Node


func _ready() -> void:
	# Autoloads are ready before the main scene, so wait a frame for it to load.
	await get_tree().process_frame
	spawn_wave()


## Returns the EnemySpawner in the current scene, or null if it has none.
func get_current_spawner() -> EnemySpawner:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for node: Node in get_tree().get_nodes_in_group(EnemySpawner.GROUP):
		if scene == node or scene.is_ancestor_of(node):
			return node as EnemySpawner
	return null


## Spawns one wave from the current scene's EnemySpawner. Returns the spawned enemies.
func spawn_wave() -> Array[BaseEnemy]:
	var spawner := get_current_spawner()
	if spawner == null:
		push_warning("GameManager: no EnemySpawner in the current scene.")
		return []
	return spawner.spawn_wave()
