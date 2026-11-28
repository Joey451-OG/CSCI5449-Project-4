@tool
class_name EnemySpawner
extends Node2D

## Emitted after spawn_wave() places its enemies. Carries the wave number and the spawned enemies.
signal wave_spawned(wave_number: int, enemies: Array[BaseEnemy])
## Emitted when every enemy from this spawner's waves has died or been freed.
signal wave_cleared(wave_number: int)

@export_group("Wave Composition")
@export var PAWN_COUNT := 3
@export var LANCER_COUNT := 0
@export var ARCHER_COUNT := 1
@export var MONK_COUNT := 0

@export_group("Spawn Area")
## Enemies spawn at random points inside this radius around the spawner.
@export var SPAWN_RADIUS := 300.0:
	set(value):
		SPAWN_RADIUS = value
		queue_redraw()
## Spawn points closer than this to the player are rerolled.
@export var MIN_DISTANCE_FROM_PLAYER := 200.0
## Node the enemies are added to. Leave empty to use the spawner's parent,
## so enemies don't move with the spawner.
@export var spawn_container: Node

@export_group("Enemy Scenes")
@export var pawn_scene: PackedScene = preload("res://scenes/PawnEnemy.tscn")
@export var lancer_scene: PackedScene = preload("res://scenes/LancerEnemy.tscn")
@export var archer_scene: PackedScene = preload("res://scenes/ArcherEnemy.tscn")
@export var monk_scene: PackedScene = preload("res://scenes/MonkEnemy.tscn")

## Group every spawner joins so managers can find it without knowing the scene layout.
const GROUP := &"enemy_spawner"
const _MAX_POSITION_ATTEMPTS := 10

var wave_number := 0
var _alive: Array[BaseEnemy] = []

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_arc(Vector2.ZERO, SPAWN_RADIUS, 0.0, TAU, 64, Color.YELLOW, 2.0)

## Spawns one wave using the exported counts. Returns the spawned enemies.
func spawn_wave() -> Array[BaseEnemy]:
	return spawn_custom_wave(PAWN_COUNT, LANCER_COUNT, ARCHER_COUNT, MONK_COUNT)

## Spawns one wave with explicit counts, ignoring the exported ones.
func spawn_custom_wave(pawns: int, lancers: int, archers: int, monks: int) -> Array[BaseEnemy]:
	wave_number += 1
	var spawned: Array[BaseEnemy] = []
	_spawn_type(pawn_scene, pawns, spawned)
	_spawn_type(lancer_scene, lancers, spawned)
	_spawn_type(archer_scene, archers, spawned)
	_spawn_type(monk_scene, monks, spawned)
	wave_spawned.emit(wave_number, spawned)
	return spawned

## Number of enemies from this spawner that are still alive.
func get_alive_count() -> int:
	return _alive.size()

func _spawn_type(scene: PackedScene, count: int, out: Array[BaseEnemy]) -> void:
	if scene == null or count <= 0:
		return
	var container := spawn_container if spawn_container != null else get_parent()
	for i in count:
		var enemy := scene.instantiate() as BaseEnemy
		if enemy == null:
			push_warning("EnemySpawner: %s does not have a BaseEnemy root." % scene.resource_path)
			continue
		# The enemy isn't in the tree yet, so convert to the container's local space by hand.
		var spawn_pos := _pick_spawn_position()
		enemy.position = (container as Node2D).to_local(spawn_pos) if container is Node2D else spawn_pos
		enemy.tree_exited.connect(_on_enemy_exited.bind(enemy), CONNECT_ONE_SHOT)
		_alive.append(enemy)
		out.append(enemy)
		# Deferred so this is safe to call while the parent is still setting up (e.g. from _ready).
		container.add_child.call_deferred(enemy)

func _pick_spawn_position() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var pos := global_position
	for attempt in _MAX_POSITION_ATTEMPTS:
		# sqrt gives an even distribution across the circle instead of clustering at the center.
		var offset := Vector2.from_angle(randf() * TAU) * SPAWN_RADIUS * sqrt(randf())
		pos = global_position + offset
		if player == null or pos.distance_to(player.global_position) >= MIN_DISTANCE_FROM_PLAYER:
			break
	return pos

func _on_enemy_exited(enemy: BaseEnemy) -> void:
	_alive.erase(enemy)
	if _alive.is_empty():
		wave_cleared.emit(wave_number)
