# Examples of optional modules

Minimal compositions. Each script compiles as it is; content and rules belong to the game.

## Conversations

Write a text file, such as `res://story/matilde.talk`:

```text
== greeting
Matilde: Good evening. Going up?
? Yes, to the fifth. -> up
? Who are you? [if not met_matilde] -> who
== who
Matilde: I have been here longer than the lift.
! met_matilde
-> greeting
== up
@ door close
-> end
```

```text
Conversation
├── NucleusDialoguePlayer
├── NucleusDialogueView      player, panel, text_label, name_label, choices_container
└── the controls of the game
```

```gdscript
extends Node

@export var player: NucleusDialoguePlayer
## The .talk file.
@export var greeting: NucleusDialogue


func _ready() -> void:
	player.event_reached.connect(_on_event_reached)


func talk() -> void:
	player.values = {"player": "Ana"}
	if player.start(greeting) != OK:
		push_error("\n".join(greeting.errors))


func _on_event_reached(event: StringName, arguments: String) -> void:
	print(event, arguments)
```

`[if fact]`, `! fact` and `! not fact` use `player.memory`, which can be shared and saved.

## Inventory

Each kind of object is a `NucleusItemDefinition` resource; all of them go in a `NucleusItemCatalog`.

```gdscript
extends Node

## A NucleusInventory node with its catalog and max_slots.
@export var inventory: NucleusInventory


func _ready() -> void:
	inventory.changed.connect(_redraw)


func pick_up(item_id: StringName, amount: int) -> int:
	# What does not fit stays on the floor.
	return amount - inventory.add_item_by_id(item_id, amount)


func use_key() -> bool:
	return inventory.remove_item(&"key") == 1


func _redraw() -> void:
	for stack: NucleusItemStack in inventory.get_stacks():
		print(stack.definition.display_name, " x", stack.amount)
```

`capture_state` and `restore_state` save it. Putting things on: `NucleusEquipment`.

## Random loot

A `NucleusLootTable` resource holds `NucleusLootEntry` resources with their `weight` and `payload`,
such as an item definition.

```gdscript
extends Node

## A NucleusLootRoller node with its table.
@export var roller: NucleusLootRoller
@export var inventory: NucleusInventory


func open_chest() -> void:
	for result: NucleusLootResult in roller.generate():
		var item := result.payload as NucleusItemDefinition
		if item != null:
			inventory.add_item(item, result.amount)
```

To draw without repeats, `NucleusShuffleBag` is enough.

## Tests of the game

A file called `*_test.gd`. The saves and the preferences of the player are not touched.

```gdscript
extends NucleusTestCase


func test_the_progress_comes_back() -> void:
	NucleusSave.save_manual("slot_1", {"level": 2})
	equal(NucleusSave.load_data("slot_1"), {"level": 2}, "The same level")


func test_a_button_answers() -> void:
	var button := Button.new()
	add(button)
	button.grab_focus()
	var presses: Array = []
	button.pressed.connect(func() -> void: presses.append(1))
	press(&"ui_accept")
	check(await until(func() -> bool: return presses.size() == 1), "It hears the action")
```

```bash
godot --headless --path . res://addons/nucleus/modules/testing/test_runner.tscn -- --folder=res://tests
```

For pictures, `NucleusCaptureRunner`: a `shot_*` method for each one, in a scene with a window.
