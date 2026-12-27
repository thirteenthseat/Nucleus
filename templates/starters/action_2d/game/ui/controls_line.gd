class_name ControlsLine
extends NucleusUIInputPromptLine
## Prompt line that knows "move" and "aim": four keys on a keyboard, one stick on a pad.

const GROUPS: Dictionary[StringName, Array] = {
	&"move": [&"move_forward", &"move_left", &"move_back", &"move_right"],
	&"aim": [&"look_up", &"look_left", &"look_down", &"look_right"],
}
const STICKS: Dictionary[StringName, String] = {&"move": "Left stick", &"aim": "Right stick"}


func _make_glyphs(action: StringName, source: int, family: int) -> Array[NucleusUIInputGlyph]:
	if not GROUPS.has(action):
		return super(action, source, family)
	var glyphs: Array[NucleusUIInputGlyph] = []
	for part: StringName in GROUPS[action]:
		glyphs.append_array(super._make_glyphs(part, source, family))
	if source == NucleusInputTypes.Source.GAMEPAD and not glyphs.is_empty():
		glyphs.resize(1)
		glyphs[0].text = tr(STICKS[action])
	return glyphs
