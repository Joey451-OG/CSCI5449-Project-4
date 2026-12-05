extends CanvasLayer
## Shows upgrade cards when GSharedBus.upgrade_choices_offered fires and passes the
## player's pick to GGameManager. Runs while the game is paused (process_mode = Always).

@onready var title: Label = %Title
@onready var cards: HBoxContainer = %Cards


func _ready() -> void:
	hide()
	GSharedBus.upgrade_choices_offered.connect(_on_upgrade_choices_offered)


func _on_upgrade_choices_offered(wave_number: int, choices: Array[Upgrade]) -> void:
	title.text = "Wave %d cleared! Choose an upgrade" % wave_number
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	for upgrade in choices:
		cards.add_child(_make_card(upgrade))
	show()
	if cards.get_child_count() > 0:
		(cards.get_child(0) as Button).grab_focus.call_deferred()


func _make_card(upgrade: Upgrade) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(280, 200)
	card.pressed.connect(_on_card_pressed.bind(upgrade))

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	if upgrade.icon != null:
		var icon := TextureRect.new()
		icon.texture = upgrade.icon
		icon.custom_minimum_size = Vector2(64, 64)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)

	var name_label := Label.new()
	name_label.text = upgrade.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 26)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = upgrade.description
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(248, 0)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(desc_label)

	return card


func _on_card_pressed(upgrade: Upgrade) -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UPGRADE_SELECTED)
	hide()
	GGameManager.choose_upgrade(upgrade)
