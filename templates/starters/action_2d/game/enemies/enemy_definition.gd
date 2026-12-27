class_name EnemyDefinition
extends Resource
## Everything that makes one kind of enemy different from another. A new kind is a new file in
## FOLDER, named like its id.

const FOLDER := "res://game/enemies/data/"

@export var id: StringName
@export_range(1, 100) var health: int = 2
@export_range(1.0, 1000.0) var speed: float = 120.0
@export_range(4.0, 100.0) var radius: float = 16.0
@export_range(1, 10) var damage: int = 1
@export_range(0, 10000) var points: int = 10

@export_group("Look")
@export_range(3, 12) var sides: int = 4
@export var color: Color = Color.WHITE


static func all() -> Array[EnemyDefinition]:
	var found: Array[EnemyDefinition] = []
	for file: String in ResourceLoader.list_directory(FOLDER):
		var kind := load(FOLDER + file) as EnemyDefinition
		if kind != null:
			found.append(kind)
	return found
