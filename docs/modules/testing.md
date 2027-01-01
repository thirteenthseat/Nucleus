# Tests and captures of a game

`addons/nucleus/modules/testing` runs the tests of a game and takes its pictures. It is a
development tool: no runtime part of Nucleus uses it, and a game may leave it out of its export.

## Tests

A file called `*_test.gd` or `test_*.gd` that extends `NucleusTestCase`:

```gdscript
extends NucleusTestCase


func test_a_jump_leaves_the_floor() -> void:
	var player := open("res://game/player/player.tscn") as CharacterBody2D
	press(&"jump")
	check(await until(func() -> bool: return player.velocity.y < 0.0), "It goes up")
```

```bash
godot --headless --path . res://addons/nucleus/modules/testing/test_runner.tscn -- \
  --folder=res://tests --suites=jump_test --only=floor --seconds=30 --timings
```

Every option is optional and the exit code is 0 only if everything passed. A test also fails when:

- it checks nothing, does not compile, or a script stops with an error;
- it does not end within `--seconds`;
- it leaves nodes in the tree. Nodes added with `add()` and `open()` are freed alone.

Each test gets a new case, no saves, and the preferences as they were; pause, time scale and held
actions are put back. To run two suites at the same time, start the runner twice with `--suites`.

## Pictures

Extend `NucleusCaptureRunner`, write a `shot_*` method for each picture and put it in a scene:

```gdscript
extends NucleusCaptureRunner


func shot_menu() -> void:
	add_child(load("res://game/menu/menu.tscn").instantiate())
```

```bash
godot --path . --resolution 1280x720 res://tests/captures.tscn -- shot_menu --lang=es
```

It writes a PNG for each shot and `sheet.png` with all of them. It needs a window: headless draws
nothing, so there it ends with an error. `after()` is the place to remove what the shot added.

## Progress of the player

Both use `NucleusSave.begin_rehearsal()` and `NucleusSettings.begin_rehearsal()`. An Autoload of
the game that loads its progress when it starts reads the real one, because that happens before;
whatever it saves later goes to the temporary folder. Files that the game writes without
`NucleusSave` are not protected.
