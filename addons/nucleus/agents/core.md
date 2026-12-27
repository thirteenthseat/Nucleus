# Core examples

Minimal compositions. Each script compiles as it is; names, scenes and numbers belong to the game.

## Save and load

`NucleusSaveSession` gathers what each system wants to keep. Any object with two methods takes part.
Pass plain data: numbers, strings, arrays and dictionaries, never nodes.

```text
World
├── NucleusSaveSession        slot_id = "slot_1"
└── Player
```

```gdscript
extends Node

@export var session: NucleusSaveSession
@export var player: Node2D


func _ready() -> void:
	session.register_participant(&"player", _capture, _restore)


func save_game() -> void:
	var result: NucleusSaveResult = session.save_manual()
	if not result.succeeded():
		push_error(error_string(result.error))


func continue_game() -> bool:
	return session.load_latest().succeeded()


func _capture() -> Dictionary:
	return {"x": player.position.x, "y": player.position.y}


func _restore(data: Dictionary) -> void:
	player.position = Vector2(data.get("x", 0.0), data.get("y", 0.0))
```

Autosaves are on by default, every two minutes and on quitting. Inventory, pools, cooldowns and dialogue
memory already have `capture_state` and `restore_state`.

## Settings and an options menu

`NucleusSettings` keeps, saves and announces every preference. One row per preference:

```text
Options (VBoxContainer)
├── NucleusUISettingStepper   setting = addons/nucleus/core/settings/defaults/audio_music_volume.tres
└── NucleusUISettingStepper   setting = addons/nucleus/core/settings/defaults/accessibility_reduced_motion.tres
```

For a native slider, add `NucleusRangeSettingBinding` with `setting` and `target`.

```gdscript
extends Node


func _ready() -> void:
	NucleusSettings.setting_changed.connect(_on_setting_changed)
	var volume: float = NucleusSettings.get_float(NucleusSettingIds.AUDIO_MUSIC_VOLUME, 1.0)
	print(volume)


func mute(muted: bool) -> void:
	NucleusSettings.set_value(NucleusSettingIds.AUDIO_MUTED, muted)


func _on_setting_changed(setting_id: StringName, value: Variant, _previous: Variant) -> void:
	if setting_id == &"game/difficulty":
		print(value)
```

The game's own preferences go in a `NucleusSettingsCatalog` resource, named in `project.godot` as
`nucleus/settings/game_catalog`. Nucleus applies the values only with permission, in `project.godot`:
`nucleus/integration/manage_audio=true`, `manage_display` (window and graphics) and `manage_language`,
or all of them with `manage_project_preferences`. The defaults are master 90 %, music 80 %, effects 90 %.

## Sound and music

```gdscript
extends Node

@export var hit: AudioStream
@export var theme: AudioStream
## A NucleusMusicService node of the scene.
@export var music: NucleusMusicService


func _ready() -> void:
	music.play(theme, 1.5)


func play_hit() -> void:
	NucleusAudio.play_one_shot(hit, NucleusAudioBuses.SFX, 1.0, randf_range(0.95, 1.05))
```

The pool of voices is shared, so no `AudioStreamPlayer` per sound. For a sound with a place in the
world, use Godot's `AudioStreamPlayer2D` or `AudioStreamPlayer3D`.

## Change scene

```gdscript
extends Node

@export_file("*.tscn") var next_level: String


func go_on() -> void:
	if NucleusSceneFlow.is_busy():
		return
	var fade := NucleusSceneTransitionProfile.fade(Color.BLACK, 0.4)
	var error: Error = NucleusSceneFlow.change_scene(next_level, true, false, fade)
	if error != OK:
		push_error(error_string(error))


func restart() -> void:
	NucleusSceneFlow.reload_current_scene(NucleusSceneTransitionProfile.fade())
```

It loads in the background; `load_progress` feeds a loading bar.

## Input, gamepads and rebinding

Read actions with Godot's `Input` and `_unhandled_input`. `NucleusInput` adds what Godot lacks: the
device in use, rebinding that is saved, and vibration.

```gdscript
extends Node


func _ready() -> void:
	NucleusInput.input_source_changed.connect(_on_source_changed)


func rebind_jump(event: InputEvent) -> void:
	if NucleusInput.find_conflicts(event, &"jump").is_empty():
		NucleusInput.add_binding(&"jump", event)


func hint() -> String:
	return NucleusInput.get_binding_text(&"jump")


func _on_source_changed(_source: int, _previous: int) -> void:
	print(hint())
```

A rebinding button is `NucleusInputRebindButtonBinding`; a line with the right keys, `NucleusUIInputPromptLine`.
