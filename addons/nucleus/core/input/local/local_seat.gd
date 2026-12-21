class_name NucleusLocalSeat
extends Resource
## One local player's place: which device drives it. Travels from the lobby to the game. Extend
## it with what the player chose (character, team). `changed` tells that the device changed.

## [enum NucleusInputTypes.Source] KEYBOARD_MOUSE or GAMEPAD.
@export var source: int = NucleusInputTypes.Source.KEYBOARD_MOUSE
## Gamepad device id; -1 for the keyboard. A pad may come back under another id.
@export var device_id: int = -1:
	set(value):
		if value != device_id:
			device_id = value
			emit_changed()
## Lobby place that fixes the player's colour and label. -1 = position among the seats.
@export var slot: int = -1


## Lobby place of the seat found at `index`.
static func slot_of(seat: NucleusLocalSeat, index: int) -> int:
	return seat.slot if seat != null and seat.slot >= 0 else index
