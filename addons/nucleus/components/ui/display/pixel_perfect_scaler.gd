class_name NucleusPixelPerfectScaler
extends Node
## Scales a pixel-art game by whole numbers and still fills the window. Godot's integer stretch
## leaves black bands around the largest whole scale; this grows the viewport to window / scale
## on every resize, so the game shows more backdrop instead.
##
## The project keeps the `viewport` stretch mode and its base size. Keep gameplay and HUD inside
## the centred base rectangle: the extra area depends on each player's window. Exactly one
## scaler may be in the tree. It leaves the last scale applied when it exits, so changing
## between scenes that carry one never resizes twice.

enum Mode {
	## Whole scales only; pixels stay square and equal.
	PIXEL_PERFECT,
	## Fills the window with a fractional scale; some pixels look larger than others.
	FILL,
}

## Id of the ready-made definition in `core/settings/optional/display/`.
const SETTING_ID: StringName = &"display/pixel_scaling"

## Used while the settings catalog has no `setting_id`.
@export var mode: Mode = Mode.PIXEL_PERFECT:
	set(value):
		mode = value
		if is_node_ready():
			apply()
## Player preference that decides the mode. Empty uses only `mode`.
@export var setting_id: StringName = SETTING_ID
## Zero uses the project's viewport size.
@export var base_size: Vector2i = Vector2i.ZERO

var _window: Window


## Viewport size a whole scale fills: window / largest whole scale that fits `base`.
static func filled_size(window_size: Vector2i, base: Vector2i) -> Vector2i:
	if base.x < 1 or base.y < 1:
		return base
	var whole: int = mini(window_size.x / base.x, window_size.y / base.y)
	return base if whole < 1 else window_size / whole


static func apply_to(window: Window, to_mode: Mode, base: Vector2i) -> void:
	if window == null or base.x < 1 or base.y < 1:
		return
	if to_mode == Mode.FILL:
		window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		window.content_scale_size = base
	else:
		window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		window.content_scale_size = filled_size(window.size, base)


static func project_base_size() -> Vector2i:
	return Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
		int(ProjectSettings.get_setting("display/window/size/viewport_height", 648)),
	)


func _ready() -> void:
	apply()


func _enter_tree() -> void:
	_window = get_window()
	_window.size_changed.connect(apply)
	NucleusSettings.setting_changed.connect(_on_setting_changed)


func _exit_tree() -> void:
	_window.size_changed.disconnect(apply)
	NucleusSettings.setting_changed.disconnect(_on_setting_changed)
	_window = null


func current_mode() -> Mode:
	if setting_id == &"":
		return mode
	var stored: int = NucleusSettings.get_int(setting_id, mode)
	return Mode.FILL if stored == Mode.FILL else Mode.PIXEL_PERFECT


## Headless runs have no window to scale.
func apply() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var base: Vector2i = project_base_size() if base_size == Vector2i.ZERO else base_size
	apply_to(_window, current_mode(), base)


func _on_setting_changed(id: StringName, _value: Variant, _previous: Variant) -> void:
	if id == setting_id:
		apply()
