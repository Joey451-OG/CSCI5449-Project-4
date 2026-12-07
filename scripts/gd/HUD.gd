extends CanvasLayer
## On-screen HUD. Listens to GSharedBus so it doesn't need a reference to the player.

@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthLabel
@onready var countdown_label: Label = %CountdownLabel
## Top-left row of the player's upgrades (icon + stack count), rebuilt on each upgrade.
@onready var upgrade_icons: HBoxContainer = %UpgradeIcons
## Bottom-right "Highest Wave" counter, shown once the run reaches endless mode.
@onready var highest_wave_label: Label = %HighestWaveLabel

## Width and height of each upgrade icon, in pixels.
const UPGRADE_ICON_SIZE := 56.0
## Background of the placeholder shown for an upgrade that has no icon.
const MISSING_ICON_COLOR := Color(0.25, 0.2, 0.2, 0.85)
## Health bar (and highest wave counter) transparency while the player or an enemy is
## behind it (0.3 = 30% transparent).
const HEALTH_BAR_COVERED_TRANSPARENCY := 0.7
## Seconds to fade the health bar between opaque and covered.
const HEALTH_BAR_FADE_SECONDS := 0.15

var _countdown_tween: Tween
## Upgrade ids already warned about for having no icon (warn once each).
var _warned_missing_icon := {}
## Frame texture -> its visible (non-transparent) pixel rect, so padding in the sprite
## sheets doesn't count as being behind the health bar.
var _used_rect_cache := {}
## Count labels of timed upgrades (Upgrade.duration > 0) -> their upgrade, updated every
## frame with the seconds left.
var _timer_labels := {}


func _ready() -> void:
	GSharedBus.player_health_changed.connect(_on_player_health_changed)
	GSharedBus.wave_countdown_tick.connect(_on_wave_countdown_tick)
	GSharedBus.upgrade_acquired.connect(_on_upgrade_acquired)
	GSharedBus.upgrade_removed.connect(_on_upgrade_acquired)
	GSharedBus.wave_started.connect(_on_wave_started)
	countdown_label.visible = false
	highest_wave_label.visible = false
	# Deferred so the player (and any upgrades set on it in the editor) is ready first.
	_refresh_upgrade_icons.call_deferred()


func _process(delta: float) -> void:
	_fade_when_covered(health_bar, delta)
	if highest_wave_label.visible:
		_fade_when_covered(highest_wave_label, delta)
	_update_upgrade_timers()


## Shows the seconds (and tenths) left on each timed upgrade's icon.
func _update_upgrade_timers() -> void:
	if _timer_labels.is_empty():
		return
	var player := GGameManager.get_player()
	if player == null:
		return
	for label: Label in _timer_labels:
		if is_instance_valid(label):
			label.text = "%.1f" % player.get_upgrade_time_left(_timer_labels[label])


## Shows the number, then fades it to black and full transparency at the same time
## (the same fade enemies use when they die).
func _on_wave_countdown_tick(number: int, seconds: float) -> void:
	if _countdown_tween != null:
		_countdown_tween.kill()
	countdown_label.text = str(number)
	countdown_label.modulate = Color.WHITE
	countdown_label.visible = true
	_countdown_tween = create_tween()
	_countdown_tween.tween_property(countdown_label, "modulate", Color(0.0, 0.0, 0.0, 0.0), seconds)
	_countdown_tween.tween_callback(countdown_label.hide)


func _on_player_health_changed(health: float, max_health: float, invulnerable: bool) -> void:
	# The bar always shows the real health; only the label changes during i-frames.
	health_bar.max_value = max_health
	health_bar.value = health
	if invulnerable:
		health_label.text = "∞"
	else:
		health_label.text = "%d / %d" % [ceili(health), ceili(max_health)]


## Once endless mode starts, shows the best endless wave ever reached (it goes up live
## when this run beats it).
func _on_wave_started(wave_number: int) -> void:
	if not GGameManager.is_endless_wave(wave_number):
		return
	highest_wave_label.text = "Highest Wave: %d" % GGameManager.highest_wave
	highest_wave_label.visible = true


## Fades the control (the health bar or highest wave counter) to
## HEALTH_BAR_COVERED_TRANSPARENCY while the player or any enemy is drawn behind it,
## and back to opaque once nothing is.
func _fade_when_covered(control: Control, delta: float) -> void:
	var target := 1.0 - HEALTH_BAR_COVERED_TRANSPARENCY if _is_covered(control.get_global_rect()) else 1.0
	var step := delta * HEALTH_BAR_COVERED_TRANSPARENCY / maxf(HEALTH_BAR_FADE_SECONDS, 0.001)
	control.modulate.a = move_toward(control.modulate.a, target, step)


func _is_covered(rect: Rect2) -> bool:
	var player := GGameManager.get_player()
	if player != null and _sprite_screen_rect(player.player_sprite).intersects(rect):
		return true
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as BaseEnemy
		if enemy != null and _sprite_screen_rect(enemy.sprite).intersects(rect):
			return true
	return false


## Screen-space bounds of the sprite's visible pixels in its current frame
## (an empty rect if there is nothing to draw).
func _sprite_screen_rect(sprite: AnimatedSprite2D) -> Rect2:
	if sprite == null or not sprite.is_visible_in_tree() or sprite.sprite_frames == null \
			or not sprite.sprite_frames.has_animation(sprite.animation):
		return Rect2()
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null:
		return Rect2()
	var used := _get_used_rect(texture)
	if used.size == Vector2.ZERO:
		return Rect2()
	var size := texture.get_size()
	if sprite.flip_h:
		used.position.x = size.x - used.end.x
	if sprite.flip_v:
		used.position.y = size.y - used.end.y
	used.position += sprite.offset - (size / 2.0 if sprite.centered else Vector2.ZERO)
	# Canvas transform includes the camera, giving the same screen coordinates the HUD uses.
	return sprite.get_global_transform_with_canvas() * used


func _get_used_rect(texture: Texture2D) -> Rect2:
	if _used_rect_cache.has(texture):
		return _used_rect_cache[texture]
	var image := texture.get_image()
	var rect := Rect2(image.get_used_rect()) if image != null else Rect2(Vector2.ZERO, texture.get_size())
	_used_rect_cache[texture] = rect
	return rect


func _on_upgrade_acquired(_upgrade: Upgrade) -> void:
	_refresh_upgrade_icons()


## Rebuilds the upgrade row from the player's upgrades: one icon per upgrade (by id),
## in the order first taken, each with its stack count.
func _refresh_upgrade_icons() -> void:
	_timer_labels.clear()
	for child in upgrade_icons.get_children():
		upgrade_icons.remove_child(child)
		child.queue_free()
	var player := GGameManager.get_player()
	if player == null:
		return
	var order: Array[StringName] = []
	var first: Dictionary = {}  # id -> first Upgrade with that id
	var counts: Dictionary = {}  # id -> stacks
	for upgrade: Upgrade in player.upgrades:
		if upgrade == null:
			continue
		if not counts.has(upgrade.id):
			order.append(upgrade.id)
			first[upgrade.id] = upgrade
		counts[upgrade.id] = counts.get(upgrade.id, 0) + 1
	for id in order:
		upgrade_icons.add_child(_make_upgrade_icon(first[id], counts[id]))


## One upgrade's icon with its stack count ("x2", "MAX" at max_stacks, or the seconds left
## for a timed upgrade) in the bottom-right corner. An upgrade
## with no icon gets a placeholder (its first letter) and a one-time warning.
func _make_upgrade_icon(upgrade: Upgrade, count: int) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(UPGRADE_ICON_SIZE, UPGRADE_ICON_SIZE)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if upgrade.icon != null:
		var icon := TextureRect.new()
		icon.texture = upgrade.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
	else:
		if not _warned_missing_icon.has(upgrade.id):
			_warned_missing_icon[upgrade.id] = true
			push_warning("HUD: upgrade '%s' (%s) has no icon; showing a placeholder." \
				% [upgrade.display_name, upgrade.resource_path])
		var bg := ColorRect.new()
		bg.color = MISSING_ICON_COLOR
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(bg)
		var letter := Label.new()
		letter.text = upgrade.display_name.left(1).to_upper() if not upgrade.display_name.is_empty() else "?"
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.add_theme_font_size_override("font_size", 28)
		letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(letter)

	var count_label := Label.new()
	var maxed := upgrade.max_stacks > 0 and count >= upgrade.max_stacks
	count_label.text = "MAX" if maxed else "x%d" % count
	if upgrade.duration > 0.0:
		_timer_labels[count_label] = upgrade
		count_label.text = "%.1f" % upgrade.duration
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	count_label.add_theme_constant_override("outline_size", 6)
	count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(count_label)
	return box
