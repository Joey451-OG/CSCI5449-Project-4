extends Node
## Player settings (autoload GSettings): window resolution, fullscreen, and Music / SFX volume.
## Loaded from and saved to SETTINGS_PATH, and applied on startup. Change them through the
## setters here (the settings menu does) so they're applied and saved together.

const SETTINGS_PATH := "user://settings.cfg"

## Window sizes offered in the settings menu. All 16:9.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(960, 540),
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

## Buses with a volume slider. Volume is a fraction (0..1) of the bus's volume in
## default_bus_layout.tres, so 100% is the mix as designed and 0% is muted.
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

## Window size used in windowed mode. Vector2i.ZERO = never chosen (keep the project's size).
var resolution := Vector2i.ZERO
var fullscreen := false
## Bus name -> volume fraction (0..1).
var volumes := {MUSIC_BUS: 1.0, SFX_BUS: 1.0}

## Bus name -> its volume_db from the bus layout, captured before any setting changes it.
var _default_bus_db := {}


func _ready() -> void:
	for bus: StringName in volumes:
		var index := AudioServer.get_bus_index(bus)
		_default_bus_db[bus] = AudioServer.get_bus_volume_db(index) if index != -1 else 0.0
	_load()
	_apply_volumes()
	# Deferred: the window isn't ready to resize during autoload _ready().
	_apply_window.call_deferred()


## The 16:9 sizes that fit on the current screen (always at least the smallest one).
func get_available_resolutions() -> Array[Vector2i]:
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var result: Array[Vector2i] = []
	for res in RESOLUTIONS:
		if res.x <= screen.x and res.y <= screen.y:
			result.append(res)
	if result.is_empty():
		result.append(RESOLUTIONS[0])
	return result


## The window size windowed mode uses: the chosen resolution, or the current window size.
func get_resolution() -> Vector2i:
	return resolution if resolution != Vector2i.ZERO else get_window().size


func set_resolution(value: Vector2i) -> void:
	resolution = value
	_apply_window()
	_save()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_window()
	_save()


func get_volume(bus: StringName) -> float:
	return volumes.get(bus, 1.0)


func set_volume(bus: StringName, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save()


func _apply_window() -> void:
	var window := get_window()
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
		return
	if window.mode != Window.MODE_WINDOWED:
		window.mode = Window.MODE_WINDOWED
	if resolution != Vector2i.ZERO:
		window.size = resolution
		# Keep the window centered on its screen.
		var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
		window.position = usable.position + (usable.size - window.size) / 2


func _apply_volumes() -> void:
	for bus: StringName in volumes:
		var index := AudioServer.get_bus_index(bus)
		if index == -1:
			continue
		var fraction: float = volumes[bus]
		AudioServer.set_bus_mute(index, fraction <= 0.0)
		if fraction > 0.0:
			AudioServer.set_bus_volume_db(index, _default_bus_db[bus] + linear_to_db(fraction))


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return  # First run: keep the defaults.
	resolution = config.get_value("display", "resolution", resolution)
	fullscreen = config.get_value("display", "fullscreen", fullscreen)
	for bus: StringName in volumes:
		volumes[bus] = clampf(float(config.get_value("audio", String(bus), volumes[bus])), 0.0, 1.0)


func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "resolution", resolution)
	config.set_value("display", "fullscreen", fullscreen)
	for bus: StringName in volumes:
		config.set_value("audio", String(bus), volumes[bus])
	var err := config.save(SETTINGS_PATH)
	if err != OK:
		push_warning("GSettings: couldn't save %s (error %d)." % [SETTINGS_PATH, err])
