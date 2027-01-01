# UI examples

Minimal compositions. Each script compiles as it is. Layout, theme and art belong to the game.

## Text letter by letter

```text
RichTextLabel
└── NucleusUITypewriter      characters_per_second = 40
```

```gdscript
extends RichTextLabel

@export var typewriter: NucleusUITypewriter


func say(line: String) -> void:
	text = line
	typewriter.restart()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept") and typewriter.is_revealing():
		typewriter.skip()
```

It pauses at punctuation and shows everything at once with reduced motion. For whole conversations,
see dialogue in [modules.md](modules.md).

## Menu screens and focus

```text
main_menu.tscn                     root: NucleusUIScreen, initial_focus = PlayButton
options.tscn                       root: NucleusUIScreen, initial_focus = the first row; back_button = BackButton
Menu
└── NucleusUIScreenStack           empty: it owns the screens that are pushed
```

```gdscript
extends Control

@export var stack: NucleusUIScreenStack
@export var main_menu: PackedScene
@export var options: PackedScene


func _ready() -> void:
	stack.push_scene(main_menu)


## Call it from the button of the main menu.
func open_options() -> void:
	stack.push_scene(options)
```

The cancel action goes back and the focus returns where it was. For a panel that is not a full screen,
`NucleusUIFocusScope`; for a question on top, `NucleusUIModalHost` and `NucleusUIDialog`.

## Menu, options and pause from code

```gdscript
extends Node

@export var layer: CanvasLayer

var _pauses := NucleusUIScreenStack.new()
var _pause := NucleusUIPause.new()


func _ready() -> void:
	layer.add_child(_pauses)
	var first := NucleusUIListScreen.new("PAUSE")
	first.add_choice("RESUME", _pause.resume)
	first.add_choice("OPTIONS", _open_options)
	_pauses.push(first)
	_pause.screen = _pauses
	add_child(_pause)


func _open_options() -> void:
	var options := NucleusUIListScreen.new("OPTIONS")
	options.add_setting(&"audio/music_volume")
	options.add_back("BACK")
	_pauses.push(options)
```

It needs a `pause` action in the InputMap. `shade` darkens the game behind. Turn `enabled` off where there is nothing to stop.
