class_name Arena
extends Node2D
## Referee of one run: brings the waves, resolves shots and contacts, keeps the score and says
## when it ends. Views and menus only listen. Runs after bodies and bullets have moved.

signal wave_started(number: int, total: int)
signal run_ended(won: bool, score: int, is_record: bool)

const BULLET_DAMAGE: float = 1.0
const BULLET_SPEED: float = 760.0
const BULLET_SECONDS: float = 1.5
const PLAYER_HIT_PUSH: float = 420.0
## Between one enemy of a wave and the next.
const ARRIVAL_STAGGER: float = 0.35
const SPAWN_MARGIN: float = 40.0

@export var bounds := Rect2(40.0, 80.0, 1200.0, 600.0)
@export var enemy_scene: PackedScene
@export var player: Player
@export var bullets: NucleusBulletField2D
@export var director: NucleusEncounterDirector
@export var enemies_root: Node2D
## 0 takes a different one each run.
@export var run_seed: int = 0

var score := RunScore.new()
var best: BestScore
var enemies: Array[Enemy] = []
var roster: Array[EnemyDefinition] = EnemyDefinition.all()

var _rng := RandomNumberGenerator.new()
var _crowd := NucleusSpatialPointIndex2D.new()
var _spawns := NucleusSpawnPlacement2D.new()
var _serial: int = 0


func _ready() -> void:
	if best == null:
		best = BestScore.new()
	if run_seed != 0:
		_rng.seed = run_seed
	else:
		_rng.randomize()
	_spawns.minimum_radius = 260.0
	_spawns.maximum_radius = 720.0
	_spawns.separation_radius = 60.0
	_spawns.maximum_attempts = 64
	bullets.simulation_bounds = bounds
	player.hearts.depleted.connect(_on_player_down)
	director.wave_requested.connect(_on_wave_requested)
	director.encounter_ended.connect(_on_encounter_ended)
	# Deferred, so whoever holds the arena can connect first.
	_start.call_deferred()


func _physics_process(delta: float) -> void:
	if not director.running:
		return
	_advance_enemies(delta)
	_fire(delta)
	_resolve_shots()
	if director.running:
		_resolve_contacts()


## Leaving the run early still counts what was earned.
func abandon() -> void:
	if director.running:
		director.finish_encounter(&"retreat")


func wave_count() -> int:
	return director.definition.waves.size()


func _start() -> void:
	var error: Error = director.start_encounter()
	if error != OK:
		push_error("The waves cannot start: " + error_string(error))


func _advance_enemies(delta: float) -> void:
	for enemy: Enemy in enemies:
		enemy.arrival.advance(delta)
		_crowd.upsert(enemy.crowd.actor_id, enemy.global_position)


func _fire(delta: float) -> void:
	player.fire_cooldown.advance(delta)
	player.update_aim()
	if player.wants_to_fire() and player.fire_cooldown.try_start():
		bullets.spawn(player.muzzle(), player.aim * BULLET_SPEED, BULLET_SECONDS)


func _resolve_shots() -> void:
	# A copy: the last kill of a wave brings the next one.
	for enemy: Enemy in enemies.duplicate():
		if not enemy.has_arrived():
			continue
		for id: int in bullets.query_swept_circle(
			enemy.global_position, enemy.definition.radius
		):
			_remove_bullet(id)
			enemy.receiver.receive_hit(NucleusHitPayload.new(BULLET_DAMAGE, player))
			if enemy.health.is_depleted():
				break


func _resolve_contacts() -> void:
	for enemy: Enemy in enemies:
		if not enemy.touches(player.global_position, Player.RADIUS):
			continue
		if player.receiver.receive_hit(enemy.hit_payload()) > 0.0:
			var away: Vector2 = player.global_position.direction_to(enemy.global_position)
			enemy.motor.request_velocity_impulse(away * PLAYER_HIT_PUSH)
		if not director.running:
			return


func _remove_bullet(id: int) -> void:
	for index: int in bullets.active_count():
		if bullets.bullet_id_at(index) == id:
			bullets.remove_at(index)
			return


func _on_wave_requested(index: int, participants: Dictionary) -> void:
	var order: int = 0
	for id: StringName in participants:
		for copy: int in int(participants[id]):
			_spawn(_definition(id), order * ARRIVAL_STAGGER)
			order += 1
	wave_started.emit(index + 1, wave_count())


func _spawn(kind: EnemyDefinition, delay: float) -> void:
	_serial += 1
	var enemy := enemy_scene.instantiate() as Enemy
	enemy.setup(kind, _serial, player)
	enemy.crowd.spatial_index = _crowd
	enemy.position = _spawn_point(kind.radius)
	enemies_root.add_child(enemy)
	enemy.arrive_after(delay)
	enemy.combatant.defeated.connect(_on_enemy_defeated.bind(enemy))
	enemies.append(enemy)
	_crowd.upsert(_serial, enemy.position)
	director.register_instance(enemy.combatant.instance_id, kind.id)


func _spawn_point(radius: float) -> Vector2:
	var inside: Rect2 = bounds.grow(-SPAWN_MARGIN - radius)
	var found: Dictionary = _spawns.find_position(
		player.global_position, _rng, [], inside.has_point, _crowd
	)
	if found["found"]:
		return found["position"]
	# Nowhere far and free at once: the corner opposite the player is always far.
	var side: Vector2 = (inside.get_center() - player.global_position).sign()
	return inside.get_center() + side * inside.size / 2.0


func _definition(id: StringName) -> EnemyDefinition:
	for kind: EnemyDefinition in roster:
		if kind.id == id:
			return kind
	push_error("No enemy called '%s' in the roster." % id)
	return roster[0]


func _on_enemy_defeated(instance_id: StringName, _kind: StringName, enemy: Enemy) -> void:
	enemies.erase(enemy)
	_crowd.remove(enemy.crowd.actor_id)
	enemy.queue_free()
	score.add_kill(enemy.definition.points)
	director.mark_instance_defeated(instance_id)


func _on_player_down() -> void:
	director.finish_encounter(&"defeat")


func _on_encounter_ended(_id: StringName, outcome: StringName) -> void:
	var won: bool = outcome == &"victory"
	if won:
		score.add_victory(player.hearts_left())
	player.stop()
	bullets.clear_bullets()
	for enemy: Enemy in enemies:
		enemy.stop()
	run_ended.emit(won, score.total, best.submit(score.total))
