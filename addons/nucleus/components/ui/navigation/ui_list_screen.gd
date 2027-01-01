class_name NucleusUIListScreen
extends NucleusUIScreen
## A screen that is one column: a title, choices and settings. For main menus, pauses and options
## that need no layout of their own. The theme gives the look, and it scrolls if it does not fit.
##
## [codeblock]
## var options := NucleusUIListScreen.new("OPTIONS")
## options.add_setting(&"audio/music_volume")
## options.add_back("BACK")
## stack.push(options)
## [/codeblock]

## Behind everything, to read over a game that is stopped.
@export var shade: Color = Color.TRANSPARENT:
	set(value):
		shade = value
		queue_redraw()

## Where everything goes. Anything else can be added too.
var column := VBoxContainer.new()

var _title := Label.new()


func _init(title: String = "") -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	center.add_child(column)
	_title.theme_type_variation = &"HeaderMedium"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	set_title(title)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), shade)


func set_title(title: String) -> void:
	_title.text = title
	_title.visible = not title.is_empty()


## A button. Use what it returns to disable it or to give it a tooltip.
func add_choice(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	column.add_child(button)
	return button


## The whole line of a preference, by its id. `text` empty uses the name of the setting.
func add_setting(id: StringName, text: String = "") -> NucleusUISettingRow:
	var row := NucleusUISettingRow.new()
	row.setting_id = id
	row.title = text
	column.add_child(row)
	return row


## Asks to go back, like the cancel action.
func add_back(text: String) -> Button:
	return add_choice(text, back_requested.emit)
