extends Node
## What a kill and a hit look like: points that float up and a camera shake. Decides nothing.

@export var arena: Arena
@export var points: NucleusFloatingTextPresenter2D
@export var shake: NucleusCameraFeedback2D
@export var hurt: NucleusCameraImpulseProfile2D


func _ready() -> void:
	points.reduced_motion = NucleusMotionPolicy.is_reduced_motion_enabled()
	arena.player.receiver.hit_received.connect(_on_player_hit)
	arena.enemies_root.child_entered_tree.connect(_on_enemy_added)


func _on_enemy_added(node: Node) -> void:
	var enemy := node as Enemy
	if enemy != null:
		enemy.combatant.defeated.connect(_on_enemy_defeated.bind(enemy))


func _on_enemy_defeated(_id: StringName, _kind: StringName, enemy: Enemy) -> void:
	points.show_text("+%d" % enemy.definition.points, enemy.global_position)


func _on_player_hit(_hit: NucleusHitPayload, damage: float) -> void:
	if damage > 0.0:
		shake.play_impulse(hurt)
