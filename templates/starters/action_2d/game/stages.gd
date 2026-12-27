class_name Stages
extends RefCounted
## The two scenes of the game and the one way to go from one to the other.

const TITLE := "res://game/title/title.tscn"
const ARENA := "res://game/arena/arena.tscn"
const FADE_SECONDS: float = 0.15


static func go(path: String) -> void:
	if NucleusSceneFlow.is_busy():
		return
	var fade := NucleusSceneTransitionProfile.fade(Color.BLACK, FADE_SECONDS)
	var error: Error = NucleusSceneFlow.change_scene(path, true, false, fade)
	if error != OK:
		push_error("Cannot open %s: %s" % [path, error_string(error)])
