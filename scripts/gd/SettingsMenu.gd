extends CanvasLayer
## "Bindings" settings screen: lists every keybinding, then resolution (16:9 only),
## fullscreen, and Music / SFX volume. Changes apply and save at once (GSettings).
## Call open(); it emits `closed` when Back (or Pause) is pressed.
## If the menu would be taller than the screen, the middle (%Scroll) is held to the height
## it has without the keybindings and gets a scroll bar; the title and Back stay in view.
## Runs while the game is paused (process_mode = Always).

signal closed

## Input actions listed at the top, in order, with the name shown for each.
const BINDINGS := [
	["Up", "Move Up"],
	["Left", "Move Left"],
	["Down", "Move Down"],
	["Right", "Move Right"],
	["Fire", "Fire"],
	["Bolt", "Bolt"],
	["Pause", "Pause / Back"],
]

## Gap kept between the menu and the top / bottom of the screen when checking if it fits.
const SCREEN_MARGIN := 24.0

@onready var panel: Control = $Center/Panel
@onready var scroll: ScrollContainer = %Scroll
@onready var content: VBoxContainer = %Content
@onready var bindings_grid: GridContainer = %BindingsGrid
@onready var resolution_option: OptionButton = %ResolutionOption
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var music_slider: HSlider = %MusicSlider
@onready var music_value: Label = %MusicValue
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value: Label = %SfxValue
@onready var back_button: Button = %BackButton

var _resolutions: Array[Vector2i] = []


func _ready() -> void:
	hide()
	_build_bindings()
	resolution_option.item_selected.connect(_on_resolution_selected)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	music_slider.value_changed.connect(_on_volume_changed.bind(GSettings.MUSIC_BUS, music_value))
	sfx_slider.value_changed.connect(_on_volume_changed.bind(GSettings.SFX_BUS, sfx_value))
	# Play a sound when the SFX slider is let go, so its new level can be heard.
	sfx_slider.drag_ended.connect(func(_changed: bool) -> void: GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK))
	back_button.pressed.connect(close)
	get_viewport().size_changed.connect(_fit_to_screen.call_deferred)


func open() -> void:
	_refresh()
	show()
	scroll.scroll_vertical = 0
	# Deferred so the sizes of the newly shown controls are up to date.
	_fit_to_screen.call_deferred()
	back_button.grab_focus.call_deferred()


func close() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("Pause"):
		get_viewport().set_input_as_handled()
		close()


## Shows everything when it fits on screen. Otherwise holds the scroll area to the height the
## menu has without the keybindings (less, if even that doesn't fit) and lets it scroll.
func _fit_to_screen() -> void:
	if not visible:
		return
	var full := content.get_combined_minimum_size().y
	# Content height without the keybindings grid and the gap after it.
	var without_bindings := full - bindings_grid.get_combined_minimum_size().y \
		- content.get_theme_constant("separation")
	var overhead := panel.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	var available := get_viewport().get_visible_rect().size.y - SCREEN_MARGIN * 2.0
	var height := full
	if overhead + full > available:
		height = minf(without_bindings, maxf(available - overhead, 0.0))
	scroll.custom_minimum_size.y = height


## Fills the controls from GSettings without triggering their change handlers.
func _refresh() -> void:
	_resolutions = GSettings.get_available_resolutions()
	var current := GSettings.get_resolution()
	if not _resolutions.has(current) and GSettings.resolution != Vector2i.ZERO:
		_resolutions.append(current)  # A saved size that no longer fits: still show it.
	resolution_option.clear()
	var selected := -1
	for i in _resolutions.size():
		var res := _resolutions[i]
		resolution_option.add_item("%d × %d" % [res.x, res.y], i)
		if res == current:
			selected = i
	resolution_option.select(selected)  # -1 (nothing) if the window is a custom size.
	resolution_option.disabled = GSettings.fullscreen
	resolution_option.tooltip_text = "Fullscreen uses your screen's resolution." if GSettings.fullscreen else ""
	fullscreen_check.set_pressed_no_signal(GSettings.fullscreen)
	music_slider.set_value_no_signal(GSettings.get_volume(GSettings.MUSIC_BUS) * 100.0)
	sfx_slider.set_value_no_signal(GSettings.get_volume(GSettings.SFX_BUS) * 100.0)
	_show_percent(music_value, music_slider.value)
	_show_percent(sfx_value, sfx_slider.value)


func _build_bindings() -> void:
	for child in bindings_grid.get_children():
		child.queue_free()
	for entry: Array in BINDINGS:
		var action: StringName = entry[0]
		if not InputMap.has_action(action):
			continue
		var name_label := Label.new()
		name_label.text = entry[1]
		name_label.add_theme_font_size_override("font_size", 22)
		bindings_grid.add_child(name_label)
		var keys_label := Label.new()
		keys_label.text = _describe_action(action)
		keys_label.add_theme_font_size_override("font_size", 22)
		keys_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
		bindings_grid.add_child(keys_label)


## The keys and buttons bound to an action, e.g. "W / Up".
func _describe_action(action: StringName) -> String:
	var names: PackedStringArray = []
	for event in InputMap.action_get_events(action):
		names.append(_describe_event(event))
	return " / ".join(names) if not names.is_empty() else "Unbound"


func _describe_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.physical_keycode != KEY_NONE:
			if DisplayServer.get_name() == "headless":
				return key.as_text_physical_keycode()
			# Show the key printed at that spot on this keyboard's layout.
			var keycode := DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
			return OS.get_keycode_string(keycode)
		return OS.get_keycode_string(key.keycode)
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "Left Click"
			MOUSE_BUTTON_RIGHT:
				return "Right Click"
			MOUSE_BUTTON_MIDDLE:
				return "Middle Click"
	return event.as_text()


func _on_resolution_selected(index: int) -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	GSettings.set_resolution(_resolutions[index])


func _on_fullscreen_toggled(on: bool) -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	GSettings.set_fullscreen(on)
	_refresh()


func _on_volume_changed(value: float, bus: StringName, value_label: Label) -> void:
	GSettings.set_volume(bus, value / 100.0)
	_show_percent(value_label, value)


func _show_percent(label: Label, value: float) -> void:
	label.text = "%d%%" % roundi(value)
