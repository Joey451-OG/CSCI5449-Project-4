@tool
class_name Explosion
extends AnimatedSprite2D
## One-shot explosion. Damages every enemy in range once, plays its animation, then frees itself.
## The damage range is tied to the sprite's size: half the frame width times the node's scale,
## so scaling the Explosion node in the editor (or at spawn) grows the blast to match its art.
## Use Explosion.spawn() to create one.

const SCENE_PATH := "res://scenes/Explosion.tscn"

@export var DAMAGE := 50.0

## Multiplier applied to DAMAGE (set by spawn()).
var damage_scale := 1.0
## Enemies already damaged by another explosion of the same shot (shared between them, keyed
## by the enemy). Enemies in it are skipped, and enemies this explosion hits are added.
var hit_group: Dictionary = {}


## Spawns an explosion at world_position under parent_node, scaled by radius_scale
## (on top of the scale set in Explosion.tscn), and deals its damage immediately.
## Explosions given the same hit_group damage each enemy only once between them
## (e.g. the rockets of one Buckshot Bazooka shot).
static func spawn(parent_node: Node, world_position: Vector2, radius_scale := 1.0, damage_mult := 1.0, hit_group := {}) -> Explosion:
	var explosion: Explosion = (load(SCENE_PATH) as PackedScene).instantiate()
	explosion.scale *= radius_scale
	explosion.damage_scale = damage_mult
	explosion.hit_group = hit_group
	parent_node.add_child(explosion)
	explosion.global_position = world_position
	explosion.detonate()
	return explosion


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	animation_finished.connect(queue_free)
	play()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	# Drawn in local space, so it scales with the node just like the damage range.
	draw_arc(Vector2.ZERO, _base_radius(), 0.0, TAU, 64, Color(1.0, 0.5, 0.0, 0.8), 2.0 / maxf(absf(scale.x), 0.001))


## Damage range in world units.
func get_radius() -> float:
	var s := global_scale if is_inside_tree() else scale
	return _base_radius() * maxf(absf(s.x), absf(s.y))


## Damages every enemy within get_radius() of this explosion that isn't in hit_group yet.
func detonate() -> void:
	var radius := get_radius()
	var damage := DAMAGE * damage_scale
	GGameManager.play_sfx(GGameManager.Sfx.EXPLOSION)
	for enemy: Node in get_tree().get_nodes_in_group("enemy"):
		if hit_group.has(enemy):
			continue
		if enemy is BaseEnemy and global_position.distance_to((enemy as BaseEnemy).global_position) <= radius:
			hit_group[enemy] = true
			(enemy as BaseEnemy).take_damage(damage)


## Unscaled radius: half the width of the current animation frame.
func _base_radius() -> float:
	if sprite_frames == null or not sprite_frames.has_animation(animation):
		return 0.0
	var tex := sprite_frames.get_frame_texture(animation, frame)
	return tex.get_width() / 2.0 if tex else 0.0
