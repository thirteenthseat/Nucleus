# Menus, key prompts, pixel scale and local play

Added in `0.41.0-dev.1`. Small pieces for games with several full screens, one or
more devices and optional pixel art. Each one works alone; none is an Autoload and
none brings a look: the game owns layout, art, text and rules.

| Need | Owner |
| --- | --- |
| Full screens by depth, with back and focus | `NucleusUIScreenStack` + `NucleusUIScreen` |
| A screen that is one column: title, choices, settings | `NucleusUIListScreen` |
| Stop the game and show a screen | `NucleusUIPause` |
| Sibling tabs that replace each other | existing `NucleusUIPageController` |
| One row that picks a value, one step per push of the stick | `NucleusUIOptionStepper` |
| One row that shows, changes and follows a preference | `NucleusUISettingStepper` |
| Help text with the keys of the device in use | `NucleusUIInputPromptLine` |
| One glyph on one `TextureRect` or `Label` | existing `NucleusInputGlyphBinding` |
| Whole pixel scales that fill the window | `NucleusPixelPerfectScaler` |
| "Press to join" | `NucleusLocalLobby` |
| Devices during a local game, freeze and reconnection | `NucleusLocalSeatGuard` |

Try them together in `examples/ui/local_menu_lab.tscn`.

`NucleusUIOptionStepper` goes round at both ends unless `wraps` is off. A percentage of
`NucleusUISettingStepper` always stops, so that the maximum volume is never next to silence.

## Screens

`NucleusUIScreen` keeps a `NucleusUIFocusScope` (its own, or one authored as a direct
child) and emits `back_requested` for `back_action` or `back_button`. It never
navigates. `NucleusUIScreenStack` shows the top screen, goes back when that one asks,
recovers the focus of the screen below and frees what it pops. The first screen stays:
when it asks to go back the stack emits `exit_requested`, to ask about leaving.

```gdscript
var settings := stack.push_scene(SETTINGS_SCREEN) as SettingsScreen
settings.back_action = &""   # optional: this screen decides on its own
```

`push()` accepts a screen without a parent. Listen to `screen_changed` for sounds or
transitions; do not delay the stack for them.

### A screen without a layout of its own

```gdscript
var options := NucleusUIListScreen.new("OPTIONS")
options.add_setting(&"audio/music_volume")
options.add_setting(&"game/difficulty")
options.add_back("BACK")
stack.push(options)
```

`add_choice("PLAY", play)` adds a button and returns it; `column` takes anything else. It centres,
scrolls with the focus when it does not fit, and the theme gives the look. `shade` darkens what is
behind, for a pause over the game.

### Pause

`NucleusUIPause` is a node with a `screen`, usually a stack whose first screen has Resume, Options
and Leave. Its `action` (`pause`) stops and goes on; going back from the first screen goes on too.

```gdscript
pause.screen = pause_stack
pause.enabled = false          # until the game begins
```

It writes `get_tree().paused` and puts back what there was. It does not open while something else
has the game stopped, and it always lets go when it leaves the tree. What must move during the pause
needs `process_mode = PROCESS_MODE_ALWAYS`; the screen already has it.

## Option rows

```gdscript
row.set_options({false: "SETTINGS_NO", true: "SETTINGS_YES"})
row.show_value(NucleusSettings.get_bool(id))       # silent
row.value_chosen.connect(func(on: bool) -> void: NucleusSettings.set_value(id, on))
```

Left, right, accept and a click on either side all work. Override `_draw_arrow()` for
other art.

`NucleusUISettingRow` is the whole line, already connected to `NucleusSettings`: the name, and a
slider with its number or a stepper.

```gdscript
var row := NucleusUISettingRow.new()
row.setting_id = &"game/shake"                     # or row.setting = definition
row.words = {true: "MENU_YES", false: "MENU_NO"}   # other text for some values
menu.add_child(row)
```

A number with limits gets a slider; `choices` or `slider_for_numbers = false` give a stepper. How
a number reads belongs to its definition: `display_scale`, `display_decimals` and
`display_suffix` ("80 %" by default, "90°" with 1, 0 and "°"). `control` is the slider or the
stepper, with the description of the setting as its tooltip.

## Key prompts

```gdscript
line.say("%s Accept   %s Back", [&"ui_accept", &"ui_cancel"])
line.follow_seat(seat)      # this player's device instead of the last one used
```

Each `%s` becomes the binding of the next action. The line refreshes on device, pad
family, rebinding, theme and language changes. Glyphs come from a
`NucleusInputGlyphProfile`; without a texture it draws the name on the theme's button.
Extend `NucleusUIInputGlyph` and override `_make_glyphs()` for drawn art or for groups
such as "the four movement keys". `text()` returns what it reads, for tests.

`NucleusInputGlyphBinding` and `NucleusInputPromptBinding` have a `player` property
with the same purpose: a `NucleusLocalPlayerInput` whose device they follow, through
reconnections, instead of the global one.

## Whole pixel scales

Godot's integer stretch leaves black bands: 640x360 on a 1366x768 screen covers
1280x720. `NucleusPixelPerfectScaler` grows the viewport to window / whole scale
(683x384), so the game shows a little more backdrop.

- Project: stretch mode `viewport`, base size in the project settings, Nearest filter.
- Put one scaler in each main scene. It applies on every resize and keeps the last
  scale when it leaves.
- Keep gameplay and HUD inside the centred base rectangle.
- The player's choice is the setting `display/pixel_scaling`. Add
  `core/settings/optional/display/display_pixel_scaling.tres` to the
  [game catalog](settings_and_input.md#game-owned-catalog). Without it, `mode` decides.

## Local lobby

`NucleusLocalLobby` is a model without nodes. The screen passes it device events and
draws it:

```gdscript
func _input(event: InputEvent) -> void:
	var source: int = NucleusLocalLobby.source_of(event)
	if source == NucleusInputTypes.Source.ANY or not event.is_action_pressed(&"ui_accept"):
		return
	get_viewport().set_input_as_handled()
	var device: int = NucleusLocalLobby.device_of(event)
	var seat: int = lobby.seat_for(source, device)
	if seat == -1:
		lobby.join(source, device)
	else:
		lobby.confirm(seat)
```

What each player chooses goes in a subclass, with the `_seat_joined`, `_seat_left`,
`_can_start` and `_make_seat` hooks. `build_seats()` returns `NucleusLocalSeat`
resources (or your subclass) to carry into the game. `NucleusStickSteps` turns stick
pushes into single steps per device.

## Devices during the game

```gdscript
guard.needs_device = func(index: int) -> bool: return players[index].is_alive()
guard.seat_bound.connect(func(index: int, input: NucleusLocalPlayerInput) -> void:
	players[index].motion.bind_local_player_input(input))
guard.freeze_changed.connect(_show_missing_player)
guard.bind(seats)
```

- A needed pad is missing, at the start or later: `get_tree().paused` becomes true.
  The guard restores the value it found, so a manual pause survives, and always
  unfreezes when it leaves the tree.
- The same pad (by GUID) recovers its seat under any id. A pad absent since the start
  takes the first empty seat. The new id is written to the seat, which emits `changed`.
- Call `refresh()` when a player no longer needs a device, `release()` before leaving
  the game. Cancel held actions when it freezes: buttons may change meanwhile.
- `freeze_tree = false` only reports, for games that cannot stop.

## Mouse, pad and focus

Four nodes, each on its own. Add the ones the game needs:

| Node | What it does |
| --- | --- |
| `NucleusPointerVisibility` | Hides the pointer with a pad and shows it when the mouse moves |
| `NucleusGamepadPause` | One player: stops when the pad in use is lost, tells it with `lost` |
| `NucleusUIHoverFocus` | The mouse gives the focus to what it passes over, under its parent |
| `NucleusUIFocusTip` | Shows the `tooltip_text` of what holds the focus, for pad and keyboard |

`NucleusGamepadPause` goes on with any pad that connects or with the first press of another device,
which the game does not hear. It shows nothing: the notice is the game's. For several players use
`NucleusLocalSeatGuard`, never both. A captured mouse is not touched by
`NucleusPointerVisibility`. `NucleusInput.is_pointing` and `pointing_changed` tell whether the
mouse was the last thing used; `active_source` does not separate it from the keyboard.

## Limits

One keyboard is one seat; two players on one keyboard are not covered. Two pads of the
same model share a GUID, so after unplugging both the first to return takes the first
seat. Headless tests emulate disconnections: check physical pads before a release.
