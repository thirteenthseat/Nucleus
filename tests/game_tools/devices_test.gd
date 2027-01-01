extends NucleusTestCase
## The mouse, the pad, and what each one has to see.


func after() -> void:
	_observe_mouse()


func test_the_service_knows_who_points() -> void:
	_observe_pad()
	check(not NucleusInput.is_pointing, "A pad does not point")
	var told: Array = []
	var listen := func(points: bool) -> void: told.append(points)
	NucleusInput.pointing_changed.connect(listen)
	_observe_mouse()
	check(NucleusInput.is_pointing, "The mouse does")
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	NucleusInput.observe(key)
	check(not NucleusInput.is_pointing, "The keyboard has the same source, but does not")
	NucleusInput.pointing_changed.disconnect(listen)
	equal(told, [true, false], "It tells each change once")


func test_the_pointer_hides_with_a_pad() -> void:
	var pointer := NucleusPointerVisibility.new()
	add(pointer)
	_observe_pad()
	await frames(2)
	check(pointer.is_hiding(), "With a pad nobody needs it")
	_observe_mouse()
	await frames(2)
	check(not pointer.is_hiding(), "It is back with the mouse")
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	NucleusInput.observe(key)
	await frames(2)
	check(not pointer.is_hiding(), "The keyboard keeps it")
	pointer.hide_with_keyboard = true
	await frames(2)
	check(pointer.is_hiding(), "Unless the game asks")


func test_losing_the_pad_stops_the_game() -> void:
	var guard := NucleusGamepadPause.new()
	add(guard)
	var told: Array[String] = []
	guard.lost.connect(func(_id: int, pad: String) -> void: told.append(pad))
	guard.recovered.connect(func() -> void: told.append("back"))
	_observe_mouse()
	NucleusInput.gamepad_disconnected.emit(NucleusInput.active_gamepad_id, "Pad")
	check(not tree.paused and told.is_empty(), "One that is not used does not matter")
	_observe_pad()
	NucleusInput.gamepad_disconnected.emit(NucleusInput.active_gamepad_id + 1, "Other")
	check(not tree.paused, "Nor another one")
	NucleusInput.gamepad_disconnected.emit(NucleusInput.active_gamepad_id, "Pad")
	check(tree.paused and guard.is_waiting(), "Without the one in use, it stops")
	NucleusInput.gamepad_connected.emit(0, "Pad")
	check(not tree.paused, "With it again, it goes on")
	equal(told, ["Pad", "back"] as Array[String], "The game can show a notice")


func test_any_key_goes_on_without_reaching_the_game() -> void:
	var guard := NucleusGamepadPause.new()
	var button := Button.new()
	add(button)
	add(guard)
	button.grab_focus()
	var presses: Array = []
	button.pressed.connect(func() -> void: presses.append(1))
	_lose_pad()
	_key(KEY_ENTER)
	check(not tree.paused, "A key goes on")
	check(presses.is_empty(), "And presses nothing")
	_key(KEY_ENTER)
	equal(presses.size(), 1, "The next one does")


func test_a_pause_of_the_game_survives() -> void:
	var guard := NucleusGamepadPause.new()
	add(guard)
	tree.paused = true
	_lose_pad()
	guard.release()
	check(tree.paused, "It was paused before")
	tree.paused = false
	_lose_pad()
	guard.free()
	check(not tree.paused, "Leaving does not freeze the game")
	var silent := NucleusGamepadPause.new()
	silent.pause_tree = false
	add(silent)
	_lose_pad()
	check(silent.is_waiting() and not tree.paused, "It can only tell")


func test_the_mouse_takes_the_focus() -> void:
	var menu := VBoxContainer.new()
	menu.add_child(NucleusUIHoverFocus.new())
	var first: Button = _button("One")
	menu.add_child(first)
	add(menu)
	var second: Button = _button("Two")
	menu.add_child(second)
	var off: Button = _button("Three")
	off.disabled = true
	menu.add_child(off)
	var outside: Button = _button("Four")
	outside.position = Vector2(300.0, 0.0)
	add(outside)
	first.grab_focus()
	await frames(2)
	await _hover(second)
	check(second.has_focus(), "Also what was added later")
	first.grab_focus()
	await frames(3)
	check(first.has_focus(), "A still mouse does not take it back")
	await _hover(off)
	check(first.has_focus(), "What is disabled does not take it")
	await _hover(outside)
	check(first.has_focus(), "Nor what is outside")


func test_the_focus_has_tooltips() -> void:
	var tip := NucleusUIFocusTip.new()
	# Real time: a slow frame must not use it up.
	tip.delay = 1.0
	var button: Button = _button("One")
	button.tooltip_text = "What it is for"
	var plain: Button = _button("Two")
	for node: Node in [button, plain, tip]:
		add(node)
	_observe_pad()
	button.grab_focus()
	await frames(2)
	check(not tip.visible, "It waits")
	check(await until(func() -> bool: return tip.visible and tip.modulate.a == 1.0), "It speaks")
	check(not tip.get_global_rect().intersects(button.get_global_rect()), "Without covering it")
	check(tree.root.get_visible_rect().encloses(tip.get_global_rect()), "Inside the screen")
	_observe_mouse()
	await frames(2)
	check(not tip.visible, "The mouse has its own")
	_observe_pad()
	tip.delay = 0.0
	plain.grab_focus()
	await frames(5)
	check(not tip.visible, "Nothing to say, nothing shown")


func test_the_place_of_a_tip() -> void:
	var screen := Rect2(0.0, 0.0, 400.0, 300.0)
	var box := Vector2(100.0, 50.0)
	var cases: Dictionary = {
		"below": [Rect2(150.0, 20.0, 40.0, 20.0), Vector2(120.0, 48.0)],
		"above": [Rect2(150.0, 260.0, 40.0, 20.0), Vector2(120.0, 202.0)],
		"right": [Rect2(0.0, 0.0, 100.0, 300.0), Vector2(108.0, 125.0)],
		"left": [Rect2(300.0, 0.0, 100.0, 300.0), Vector2(192.0, 125.0)],
	}
	for side: String in cases:
		equal(
			NucleusUIFocusTip.place_beside(cases[side][0], box, screen, 8.0), cases[side][1],
			"It goes %s" % side,
		)
	equal(
		NucleusUIFocusTip.place_beside(screen, Vector2(900.0, 50.0), screen, 8.0).x, 0.0,
		"Too big, it shows its beginning",
	)


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(120.0, 40.0)
	return button


func _lose_pad() -> void:
	_observe_pad()
	NucleusInput.gamepad_disconnected.emit(NucleusInput.active_gamepad_id, "Pad")


func _observe_pad() -> void:
	var event := InputEventJoypadButton.new()
	event.pressed = true
	NucleusInput.observe(event)


func _observe_mouse() -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(9.0, 0.0)
	NucleusInput.observe(event)


func _key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		tree.root.push_input(event)


func _hover(control: Control) -> void:
	# Without a window nobody tells that the mouse came in.
	tree.root.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	var event := InputEventMouseMotion.new()
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	event.relative = Vector2(5.0, 5.0)
	tree.root.push_input(event, true)
	await frames(1)
	equal(tree.root.gui_get_hovered_control(), control, "The mouse is over %s" % control)
	await frames(3)
