extends RefCounted
## Base of every suite in tests/unit: collects checks and failures into one result.

var _checks: int = 0
var _failures := PackedStringArray()


## Override it, call the tests and end with `return finish()`. It may await frames.
func run() -> Dictionary:
	return finish()


func expect_true(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_failures.append(message)


func expect_false(value: bool, message: String) -> void:
	expect_true(not value, message)


func expect_equal(actual: Variant, expected: Variant, message: String) -> void:
	_checks += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		_failures.append("%s (expected=%s actual=%s)" % [message, str(expected), str(actual)])


func expect_float(
	actual: float, expected: float, message: String, tolerance: float = 0.0001,
) -> void:
	_checks += 1
	if not is_finite(actual) or absf(actual - expected) > tolerance:
		_failures.append("%s (expected=%s actual=%s)" % [message, str(expected), str(actual)])


## Lets deferred calls (focus, page changes) run. Use it with await.
func next_frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


## Adds a parentless node to the tree so its lifecycle callbacks run.
func attach_test_node(node: Node) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if node == null or tree == null or node.get_parent() != null:
		return false
	tree.root.add_child(node)
	return node.is_inside_tree()


func free_test_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.free()


func finish() -> Dictionary:
	return {"checks": _checks, "failures": _failures}
