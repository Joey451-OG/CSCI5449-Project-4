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

@export_group("Spawn Preview")
## Marker shown during the countdown where each enemy of the next wave will spawn.
@export var preview_texture: Texture2D = preload("res://sprites/Aim_Shadow.png")
## Material for the marker (red-shifts the shadow).
@export var preview_material: Material = preload("res://resources/shaders/red_shift_material.tres")
## Scale of the marker (a boss's marker is also multiplied by its BOSS_SIZE_MULTIPLIER).
@export var PREVIEW_SCALE := 5.0

## Group every spawner joins so managers can find it without knowing the scene layout.
const GROUP := &"enemy_spawner"
const _MAX_POSITION_ATTEMPTS := 10

var wave_number := 0
var _alive: Array[BaseEnemy] = []
## Group spawn points picked by preview_wave(), used in order by the next spawn_wave().
var _planned_centers: Array[Vector2] = []
var _preview_markers: Array[Node2D] = []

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
## Uses the spawn points from preview_wave() when one ran for it, then removes the preview.
func spawn_wave(composition: Dictionary) -> Array[BaseEnemy]:
	wave_number += 1
	var spawned: Array[BaseEnemy] = []
	for type: int in composition:
		for i in int(composition[type]):
			_spawn_group(type, spawned)
	clear_preview()
	wave_spawned.emit(wave_number, spawned)
	return spawned

## Picks where each enemy of the coming wave will spawn and shows a preview_texture marker
## at each spot (GGameManager calls this when the countdown starts). The next spawn_wave()
## with the same composition spawns them there.
func preview_wave(composition: Dictionary) -> void:
	clear_preview()
	for type: int in composition:
		if _scene_for(type) == null:
			continue
		var marker_scale := PREVIEW_SCALE
		if GGameManager.is_boss_type(type):
			marker_scale *= GGameManager.BOSS_SIZE_MULTIPLIER.get(type, 1.0)
		var group_size: int = GGameManager.BOSS_GROUP_SIZE.get(type, 1)
		for i in int(composition[type]):
			var center := _pick_spawn_position()
			_planned_centers.append(center)
			for j in group_size:
				_add_preview_marker(_group_member_position(center, j, group_size), marker_scale)

## Removes the spawn preview markers and forgets the planned spawn points.
func clear_preview() -> void:
	for marker in _preview_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_preview_markers.clear()
	_planned_centers.clear()

func _add_preview_marker(pos: Vector2, marker_scale: float) -> void:
	if preview_texture == null:
		return
	var marker := Sprite2D.new()
	marker.texture = preview_texture
	marker.material = preview_material
	marker.scale = Vector2.ONE * marker_scale
	# Added where the enemies go, so it draws on the same layer they will.
	var container := spawn_container if spawn_container != null else get_parent()
	marker.position = (container as Node2D).to_local(pos) if container is Node2D else pos
	container.add_child(marker)
	_preview_markers.append(marker)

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
	var center: Vector2 = _planned_centers.pop_front() if not _planned_centers.is_empty() \
		else _pick_spawn_position()
	for i in group_size:
		var enemy := _spawn_enemy(scene, _group_member_position(center, i, group_size), out)
		if enemy != null and boss:
			enemy.make_boss(GGameManager.BOSS_HEALTH_MULTIPLIER[type],
				GGameManager.BOSS_SIZE_MULTIPLIER.get(type, 1.0),
				GGameManager.BOSS_SPEED_MULTIPLIER.get(type, 1.0))

## Where member i of a group of group_size spawns around center (center itself for one).
func _group_member_position(center: Vector2, i: int, group_size: int) -> Vector2:
	if group_size <= 1:
		return center
	return center + Vector2.from_angle(TAU * i / group_size) * GROUP_SPAWN_RADIUS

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
