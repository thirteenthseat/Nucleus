@abstract
class_name NucleusTestCase
extends RefCounted
## Base of the tests of a game. Every method called `test_*` runs alone, in a new instance, and may
## await. [NucleusTestRunner] finds and runs them.

var tree: SceneTree
var checks: int = 0
var problems := PackedStringArray()

var _owned: Array[Node] = []


## Runs before each test. It may await.
func before() -> void:
	pass


## Runs after each test, also when a check failed. It may await.
func after() -> void:
	pass


func check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		problems.append(what)


func equal(found: Variant, wanted: Variant, what: String) -> void:
	check(_is_equal(found, wanted), "%s: expected %s, found %s" % [what, wanted, found])


func near(found: float, wanted: float, what: String, margin: float = 0.001) -> void:
	check(
		absf(found - wanted) <= margin, "%s: expected about %s, found %s" % [what, wanted, found]
	)


## Puts a node in the tree and frees it when the test ends.
func add(node: Node) -> Node:
	tree.root.add_child(node)
	_owned.append(node)
	return node


## Opens a scene as the game would and frees it when the test ends. Null if it cannot be loaded.
func open(path: String) -> Node:
	var scene := load(path) as PackedScene
	check(scene != null, "%s can be opened" % path)
	return add(scene.instantiate()) if scene != null else null


func frames(count: int = 1) -> void:
	for index: int in count:
		await tree.process_frame


## Seconds of the game: `Engine.time_scale` makes them shorter.
func wait(seconds: float) -> void:
	await tree.create_timer(seconds, true, false, false).timeout


## Waits for `condition`, a Callable that returns true. False if it took more than `seconds` of real
## time: check what it returns.
func until(condition: Callable, seconds: float = 5.0) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > limit:
			return false
		await tree.process_frame
	return true


## Presses and releases an action as a device would, for `_input` and the focus.
func press(action: StringName) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


## The runner calls it.
func free_nodes() -> void:
	for node: Variant in _owned:
		if is_instance_valid(node):
			(node as Node).free()
	_owned.clear()


## Comparing a text with a number stops a script: here they are only different.
static func _is_equal(found: Variant, wanted: Variant) -> bool:
	var numbers: Array[int] = [TYPE_INT, TYPE_FLOAT]
	var texts: Array[int] = [TYPE_STRING, TYPE_STRING_NAME]
	var kinds: Array[int] = [typeof(found), typeof(wanted)]
	var comparable: bool = (
		kinds[0] == kinds[1]
		or (kinds[0] in numbers and kinds[1] in numbers)
		or (kinds[0] in texts and kinds[1] in texts)
	)
	return comparable and found == wanted
