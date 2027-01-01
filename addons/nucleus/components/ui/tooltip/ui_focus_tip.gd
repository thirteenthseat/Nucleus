class_name NucleusUIFocusTip
extends PanelContainer
## The tooltip of whatever holds the focus, for pad and keyboard: Godot only shows them to the
## mouse. One in the scene reads the `tooltip_text` of every control and keeps quiet while the
## mouse is used.

## Real seconds that the focus rests before it speaks.
@export_range(0.0, 10.0, 0.05) var delay: float = 0.5
@export_range(32.0, 2000.0, 1.0, "or_greater") var max_width: float = 320.0
## Space to the control and to the edges of the screen.
@export_range(0.0, 128.0, 1.0) var gap: float = 8.0

var _label := Label.new()
var _of: Control
var _said: String = ""
var _since: int = 0
## The text takes its lines a frame later than it is written.
var _is_placed: bool = false


func _init() -> void:
	theme_type_variation = &"TooltipPanel"
	_label.theme_type_variation = &"TooltipLabel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 100


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_label)
	hide()


func _process(_delta: float) -> void:
	var now: Control = get_viewport().gui_get_focus_owner()
	var text: String = now.tooltip_text if now != null else ""
	if now != _of or text != _said or NucleusInput.is_pointing:
		_of = now
		_said = text
		_since = Time.get_ticks_msec()
		hide()
		return
	if text.is_empty() or Time.get_ticks_msec() - _since < delay * 1000.0:
		return
	if not visible:
		_label.text = text
		_fit_label()
		modulate.a = 0.0
		_is_placed = false
		show()
		return
	reset_size()
	var bounds: Rect2 = get_viewport().get_visible_rect().grow(-gap)
	position = place_beside(now.get_global_rect(), size, bounds, gap)
	if not _is_placed:
		_is_placed = true
		modulate.a = 1.0


## The place for a box of `box` next to `spot` without covering it or leaving `bounds`: below,
## above, right or left, the first one that fits. If none does, as close as `bounds` allows.
static func place_beside(spot: Rect2, box: Vector2, bounds: Rect2, space: float) -> Vector2:
	var centered: Vector2 = spot.get_center() - box / 2.0
	var places: Array[Vector2] = [
		Vector2(centered.x, spot.end.y + space),
		Vector2(centered.x, spot.position.y - box.y - space),
		Vector2(spot.end.x + space, centered.y),
		Vector2(spot.position.x - box.x - space, centered.y),
	]
	# A box that is too big shows its beginning.
	for index: int in places.size():
		places[index] = places[index].min(bounds.end - box).max(bounds.position).round()
		if not Rect2(places[index], box).intersects(spot):
			return places[index]
	return places[0]


## As wide as its text, or `max_width` with more lines.
func _fit_label() -> void:
	var wide: float = _label.get_theme_font(&"font").get_multiline_string_size(
		_label.atr(_label.text), HORIZONTAL_ALIGNMENT_LEFT, -1,
		_label.get_theme_font_size(&"font_size"),
	).x
	_label.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART if wide > max_width else TextServer.AUTOWRAP_OFF
	)
	_label.custom_minimum_size.x = minf(ceilf(wide), max_width)
