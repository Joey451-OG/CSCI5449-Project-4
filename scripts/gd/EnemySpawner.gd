@tool
class_name EnemySpawner
extends Node2D

## Emitted after spawn_wave() places its enemies. Carries the wave number and the spawned enemies.
signal wave_spawned(wave_number: int, enemies: Array[BaseEnemy])
## Emitted when every enemy from this spawner's waves has died or been freed.
signal wave_cleared(wave_number: int)

@export_group("Spawn Area")
## Enemies spawn at random points inside this radius around the spawner.
@export var SPAWN_RADIUS := 300.0:
	set(value):
		SPAWN_RADIUS = value
		queue_redraw()
## Spawn points closer than this to the player are rerolled.
@export var MIN_DISTANCE_FROM_PLAYER := 200.0
## Enemies in a boss group (e.g. BOSS_LANCER) spawn within this radius of each other.
@export var GROUP_SPAWN_RADIUS := 120.0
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

## Spawns one wave: composition maps each GGameManager.Enemy type to a count (see
## GGameManager's Waves section, whose spawn_wave() calls this). Returns the spawned enemies.
func spawn_wave(composition: Dictionary) -> Array[BaseEnemy]:
	wave_number += 1
	var spawned: Array[BaseEnemy] = []
	for type: int in composition:
		for i in int(composition[type]):
			_spawn_group(type, spawned)
	wave_spawned.emit(wave_number, spawned)
	return spawned

## The scene for a GGameManager.Enemy type (a boss uses its normal enemy's scene).
func _scene_for(type: int) -> PackedScene:
	var E := GGameManager.Enemy
	if type == E.PAWN or type == E.BOSS_PAWN:
		return pawn_scene
	if type == E.LANCER or type == E.BOSS_LANCER:
		return lancer_scene
	if type == E.ARCHER or type == E.BOSS_ARCHER:
		return archer_scene
	if type == E.MONK or type == E.BOSS_MONK:
		return monk_scene
	return null

## Spawns one enemy of the type, or for a boss type its whole group (BOSS_GROUP_SIZE)
## clustered around one spawn point.
func _spawn_group(type: int, out: Array[BaseEnemy]) -> void:
	var scene := _scene_for(type)
	if scene == null:
		return
	var boss := GGameManager.is_boss_type(type)
	var group_size: int = GGameManager.BOSS_GROUP_SIZE.get(type, 1)
	var center := _pick_spawn_position()
	for i in group_size:
		var pos := center
		if group_size > 1:
			pos += Vector2.from_angle(TAU * i / group_size) * GROUP_SPAWN_RADIUS
		var enemy := _spawn_enemy(scene, pos, out)
		if enemy != null and boss:
			enemy.make_boss(GGameManager.BOSS_HEALTH_MULTIPLIER[type],
				GGameManager.BOSS_SIZE_MULTIPLIER.get(type, 1.0),
				GGameManager.BOSS_SPEED_MULTIPLIER.get(type, 1.0))

## Number of enemies from this spawner that are still alive.
func get_alive_count() -> int:
	return _alive.size()

## Instances one enemy at spawn_pos (global). It joins the tree deferred, so the caller
## can still set it up (e.g. make_boss()) before its _ready() runs.
func _spawn_enemy(scene: PackedScene, spawn_pos: Vector2, out: Array[BaseEnemy]) -> BaseEnemy:
	var container := spawn_container if spawn_container != null else get_parent()
	var enemy := scene.instantiate() as BaseEnemy
	if enemy == null:
		push_warning("EnemySpawner: %s does not have a BaseEnemy root." % scene.resource_path)
		return null
	# The enemy isn't in the tree yet, so convert to the container's local space by hand.
	enemy.position = (container as Node2D).to_local(spawn_pos) if container is Node2D else spawn_pos
	enemy.tree_exited.connect(_on_enemy_exited.bind(enemy), CONNECT_ONE_SHOT)
	_alive.append(enemy)
	out.append(enemy)
	# Deferred so this is safe to call while the parent is still setting up (e.g. from _ready).
	container.add_child.call_deferred(enemy)
	return enemy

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
