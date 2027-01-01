class_name Duel
extends Node
## Two sides and no character: each turn plays one of three cards against the other side.

signal changed
signal ended(won: bool)

const CARDS: Array[int] = [2, 3, 5]
const SECONDS: Array[float] = [0.6, 0.1]

var you := NucleusTurnParticipant.new()
var rival := NucleusTurnParticipant.new()
var lives: Dictionary[NucleusTurnParticipant, NucleusValuePool] = {}
var turns := NucleusTurnSession.new()


func _ready() -> void:
	add_child(turns)
	for side: NucleusTurnParticipant in [you, rival]:
		side.participant_id = &"you" if side == you else &"rival"
		lives[side] = NucleusValuePool.new()
		lives[side].maximum_value = 20.0
		lives[side].initial_value = 20.0
		side.add_child(lives[side])
		turns.add_child(side)
	turns.turn_started.connect(_on_turn_started)
	turns.start_session([you, rival] as Array[NucleusTurnParticipant])


func is_yours() -> bool:
	return turns.get_current_participant() == you


func play(side: NucleusTurnParticipant, card: int) -> void:
	if turns.get_current_participant() != side:
		return
	var other: NucleusTurnParticipant = rival if side == you else you
	lives[other].decrease(CARDS[card])
	if lives[other].is_depleted():
		turns.end_session(&"won")
		ended.emit(side == you)
		return
	turns.complete_turn(side)
	changed.emit()


func _on_turn_started(side: NucleusTurnParticipant, _round: int) -> void:
	changed.emit()
	if side != rival:
		return
	var seconds: float = SECONDS[NucleusSettings.get_int(&"game/rival_speed", 0)]
	await get_tree().create_timer(seconds, false).timeout
	if is_inside_tree():
		play(rival, randi() % CARDS.size())
