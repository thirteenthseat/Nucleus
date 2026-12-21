class_name NucleusUIInputGlyph
extends RefCounted
## One key or button drawn inside a [NucleusUIInputPromptLine]: a game-owned texture, or its
## name on the theme's button. Extend it to draw any other art.

## Name of the key or button. Also what the line reads as text.
var text: String = ""
var texture: Texture2D
var font: Font
var font_size: int = 16
var ink: Color = Color.WHITE
var cap: StyleBox
## Height the line gives to each glyph.
var room: float = 24.0


func width() -> float:
	if texture != null:
		var size: Vector2 = texture.get_size()
		return ceilf(size.x * room / maxf(size.y, 1.0))
	return maxf(ceilf(_name_width() + room * 0.5), room)


func height() -> float:
	return room


func draw_on(canvas: CanvasItem, at: Vector2, alpha: float = 1.0) -> void:
	var rect := Rect2(at, Vector2(width(), height()))
	if texture != null:
		canvas.draw_texture_rect(texture, rect, false, Color(1.0, 1.0, 1.0, alpha))
		return
	if cap != null:
		canvas.draw_style_box(cap, rect)
	if font == null:
		return
	var rise: float = font.get_ascent(font_size) - font.get_height(font_size) / 2.0
	canvas.draw_string(
		font,
		at + Vector2((rect.size.x - _name_width()) / 2.0, roundf(rect.size.y / 2.0 + rise)),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(ink, ink.a * alpha),
	)


func _name_width() -> float:
	if font == null:
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
