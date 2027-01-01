class_name Arena
extends Node2D
## Stay alive: a point for each second. Each enemy that arrives takes one of three lives.

signal scored(points: int)
signal ended(points: int)

const SECONDS_BETWEEN: Array[float] = [1.2, 0.6]

var points: int = 0
var player: CharacterBody2D
var life := NucleusValuePool.new()
var dash := NucleusGameplayAction.new()

var _second: float = 0.0
var _next: float = 0.0


func _ready() -> void:
	player = _body(Color.CYAN)
	player.position = Vector2(576.0, 324.0)
	life.maximum_value = 3.0
	life.initial_value = 3.0
	life.depleted.connect(_end, CONNECT_DEFERRED)
	var receiver := NucleusDamageReceiver.new()
	receiver.target_pool = life
	var hurtbox := NucleusHurtbox2D.new()
	hurtbox.receiver = receiver
	hurtbox.add_child(_circle())
	var input := NucleusMotionInput.new()
	var motor: NucleusCharacterMotor2D = _motor(player, 260.0)
	motor.motion_input = input
	var effect := Dash.new()
	effect.motor = motor
	dash.cooldown = NucleusCooldown.new()
	dash.add_child(dash.cooldown)
	dash.add_child(effect)
	dash.parts_root = dash
	var button := NucleusGameplayActionInput.new()
	button.gameplay_action = dash
	button.motion_input = input
	button.input_action = &"dash"
	for part: Node in [life, receiver, hurtbox, input, motor, dash, button]:
		player.add_child(part)
	add_child(player)


func _physics_process(delta: float) -> void:
	_second += delta
	if _second >= 1.0:
		_second -= 1.0
		points += 1
		scored.emit(points)
	_next -= delta
	if _next <= 0.0:
		_next = SECONDS_BETWEEN[NucleusSettings.get_int(&"game/difficulty", 0)]
		spawn(player.position + Vector2.from_angle(randf() * TAU) * 500.0)


func spawn(at: Vector2) -> CharacterBody2D:
	var enemy: CharacterBody2D = _body(Color.TOMATO)
	enemy.position = at
	var chase := Chase.new()
	chase.prey = player
	var motor: NucleusCharacterMotor2D = _motor(enemy, 140.0)
	motor.motion_source = chase
	var hitbox := NucleusHitbox2D.new()
	hitbox.amount = 1.0
	hitbox.add_child(_circle())
	hitbox.area_entered.connect(func(_it: Area2D) -> void: enemy.queue_free())
	for part: Node in [chase, motor, hitbox]:
		enemy.add_child(part)
	add_child(enemy)
	return enemy


func _motor(body: CharacterBody2D, speed: float) -> NucleusCharacterMotor2D:
	var motor := NucleusCharacterMotor2D.new()
	motor.body = body
	motor.speed = speed
	return motor


func _body(color: Color) -> CharacterBody2D:
	var body := CharacterBody2D.new()
	body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	body.collision_layer = 0
	body.collision_mask = 0
	var art := Polygon2D.new()
	art.polygon = PackedVector2Array([Vector2(0, -12), Vector2(12, 10), Vector2(-12, 10)])
	art.color = color
	body.add_child(art)
	return body


func _circle() -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = 12.0
	return shape


func _end() -> void:
	ended.emit(points)
