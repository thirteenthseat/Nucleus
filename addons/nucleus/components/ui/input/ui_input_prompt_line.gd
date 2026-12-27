class_name NucleusUIInputPromptLine
extends Control
## A line of help with drawn keys: "%s Accept   %s Back". Give it a text or translation key and
## the action each %s stands for. It follows the device in use, its family, rebinding and the
## language alone. Glyph art comes from `profile`, or from [method _make_glyphs] in a subclass.

## Translation key or literal. Each %s is replaced by the glyph of the next action.
@export var template: String = "":
	set(value):
		template = value
		refresh()
@export var actions: Array[StringName] = []:
	set(value):
		actions = value
		refresh()
## Optional textures; an action without one shows its name on the theme's button.
@export var profile: NucleusInputGlyphProfile:
	set(value):
		profile = value
		refresh()
## Theme type that gives font and colour.
@export var style: StringName = &"Label":
	set(value):
		style = value
		_adopt_style()
## Breaks lines at the control's width instead of growing.
@export var wraps: bool = false:
	set(value):
		wraps = value
		refresh()
## Height of each line, glyphs included.
@export_range(8.0, 128.0, 1.0, "or_greater") var line_height: float = 26.0:
	set(value):
		line_height = value
		refresh()
@export var alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER:
	set(value):
		alignment = value
		queue_redraw()
@export_range(0.0, 32.0, 1.0, "or_greater") var word_space: float = 4.0
## Space between a glyph and what follows it.
@export_range(0.0, 32.0, 1.0, "or_greater") var glyph_gap: float = 1.0

## Device each action is shown for; ANY follows the one in use. One entry serves all.
var sources: Array[int] = [NucleusInputTypes.Source.ANY]
## Pad whose family names the buttons; -1 is the one in use.
var device_id: int = -1

var _seat: NucleusLocalSeat
## Lines of words; a word is an array of String and NucleusUIInputGlyph parts.
var _read_aloud: String = ""
var _lines: Array[Array] = []


func _ready() -> void:
	_adopt_style()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	NucleusInput.input_source_changed.connect(refresh.unbind(2))
	NucleusInput.active_gamepad_changed.connect(refresh.unbind(2))
	NucleusInput.action_binding_changed.connect(refresh.unbind(1))
	resized.connect(_on_resized)
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED or what == NOTIFICATION_THEME_CHANGED:
		refresh()


## Changes the text and its keys together.
func say(new_template: String, keys: Array[StringName] = []) -> void:
	actions = keys
	template = new_template


## Shows the keys of this seat's own device. Null goes back to the device in use.
func follow_seat(seat: NucleusLocalSeat) -> void:
	if _seat != null:
		_seat.changed.disconnect(_sync_seat)
	_seat = seat
	if _seat != null:
		_seat.changed.connect(_sync_seat)
	_sync_seat()


## What it reads, with key names in brackets. Useful for tests and screen readers.
func text() -> String:
	var lines := PackedStringArray()
	for line: Array in _lines:
		var words := PackedStringArray()
		for word: Array in line:
			var said: String = ""
			for part: Variant in word:
				if part is NucleusUIInputGlyph:
					said += "[%s]" % (part as NucleusUIInputGlyph).text
				else:
					said += str(part)
			words.append(said)
		lines.append(" ".join(words))
	return "\n".join(lines)


func refresh() -> void:
	if not is_node_ready():
		return
	_lines.clear()
	var next: int = 0
	for paragraph: String in tr(template).split("\n"):
		var line: Array = []
		var used: float = 0.0
		for raw: String in paragraph.split(" ", false):
			var word: Array = []
			var pieces: PackedStringArray = raw.split("%s")
			for index: int in pieces.size():
				if index > 0:
					word.append_array(_glyphs(next))
					next += 1
				if not pieces[index].is_empty():
					word.append(pieces[index])
			var wide: float = _word_width(word)
			if wraps and not line.is_empty() and used + word_space + wide > size.x:
				_lines.append(line)
				line = []
				used = 0.0
			used += wide + (word_space if not line.is_empty() else 0.0)
			line.append(word)
		_lines.append(line)
	# It is drawn, so a screen reader sees no text unless it is told. A name of the game stays.
	if accessibility_name.is_empty() or accessibility_name == _read_aloud:
		_read_aloud = text()
		accessibility_name = _read_aloud
	update_minimum_size()
	queue_redraw()


## Glyphs that stand for one action. Override to draw other art or to give several at once.
func _make_glyphs(action: StringName, source: int, family: int) -> Array[NucleusUIInputGlyph]:
	var events: Array[InputEvent] = NucleusInput.get_action_events(action, source)
	if events.is_empty():
		return []
	var glyph := NucleusUIInputGlyph.new()
	glyph.text = NucleusInputLabels.event_to_text(events[0], family)
	glyph.texture = profile.resolve_event(events[0], family) if profile != null else null
	glyph.font = get_theme_font(&"font", style)
	glyph.font_size = get_theme_font_size(&"font_size", style)
	glyph.ink = get_theme_color(&"font_color", &"Button")
	glyph.cap = get_theme_stylebox(&"normal", &"Button")
	glyph.room = line_height - 2.0
	return [glyph]


func _get_minimum_size() -> Vector2:
	var widest: float = 0.0
	if not wraps:
		for line: Array in _lines:
			widest = maxf(widest, _line_width(line))
	return Vector2(widest, _lines.size() * line_height)


func _draw() -> void:
	var font: Font = get_theme_font(&"font", style)
	var font_size: int = get_theme_font_size(&"font_size", style)
	var ink: Color = get_theme_color(&"font_color", style)
	var y: float = floorf((size.y - _lines.size() * line_height) / 2.0)
	var rise: float = font.get_ascent(font_size) - font.get_height(font_size) / 2.0
	for line: Array in _lines:
		var x: float = 0.0
		if alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x = floorf((size.x - _line_width(line)) / 2.0)
		elif alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x = size.x - _line_width(line)
		for word: Array in line:
			for part: Variant in word:
				if part is NucleusUIInputGlyph:
					var glyph := part as NucleusUIInputGlyph
					var inset: float = floorf((line_height - glyph.height()) / 2.0)
					glyph.draw_on(self, Vector2(x, y + inset))
				else:
					draw_string(font, Vector2(x, roundf(y + line_height / 2.0 + rise)), str(part),
						HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
				x += _part_width(part)
			x += word_space
		y += line_height


func _glyphs(index: int) -> Array[NucleusUIInputGlyph]:
	if index >= actions.size():
		return []
	var source: int = sources[mini(index, sources.size() - 1)]
	if source == NucleusInputTypes.Source.ANY:
		source = NucleusInput.active_source
	var family: int = NucleusInput.active_gamepad_family
	if device_id >= 0:
		family = NucleusGamepad.detect_family(device_id)
	return _make_glyphs(actions[index], source, family)


func _line_width(line: Array) -> float:
	var total: float = maxf(line.size() - 1, 0) * word_space
	for word: Array in line:
		total += _word_width(word)
	return total


func _word_width(word: Array) -> float:
	var total: float = 0.0
	for part: Variant in word:
		total += _part_width(part)
	return total


func _part_width(part: Variant) -> float:
	if part is NucleusUIInputGlyph:
		return (part as NucleusUIInputGlyph).width() + glyph_gap
	var font: Font = get_theme_font(&"font", style)
	var font_size: int = get_theme_font_size(&"font_size", style)
	return ceilf(font.get_string_size(str(part), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)


## A variation only finds the font it inherits when the control wears it. Label is a base type,
## not a variation: the theme ignores it here.
func _adopt_style() -> void:
	theme_type_variation = &"" if style == &"Label" else style


func _sync_seat() -> void:
	sources = [_seat.source if _seat != null else NucleusInputTypes.Source.ANY]
	device_id = _seat.device_id if _seat != null else -1
	refresh()


func _on_resized() -> void:
	if wraps:
		refresh()
	else:
		queue_redraw()
