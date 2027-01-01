@abstract
class_name NucleusCaptureRunner
extends Node
## Takes pictures of a game, always the same ones. Extend it, write a method `shot_*` for each
## picture and put the script in a scene:
##
## godot --path . --resolution 1280x720 res://tests/captures.tscn -- [shot ...] [--lang=es]
##
## Without names it takes them all. Each shot leaves the game as it wants to be seen; the picture is
## taken alone, and a sheet with all of them. The progress of the player is not touched.
## It needs a window: headless draws nothing.

@export_dir var folder: String = "res://captures"
## Frames before each picture, for the layout and the animations to settle.
@export_range(0, 600, 1, "or_greater") var settle_frames: int = 12
## Width of each picture in the sheet.
@export_range(64, 1920, 1) var sheet_cell_width: int = 480

var _taken: Dictionary[String, Image] = {}
var _options: Dictionary[String, String] = {}
var _failures: int = 0


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_run.call_deferred()


## Runs before each shot. It may await.
func before() -> void:
	pass


## Runs after each shot. It may await.
func after() -> void:
	pass


## The value of `--name=value`, or `fallback`.
func option(wanted: String, fallback: String = "") -> String:
	return _options.get(wanted, fallback)


## Takes a picture now. A shot only needs it for pictures besides its own.
func save(picture: String, settle: int = settle_frames) -> void:
	await frames(settle)
	var image: Image = await NucleusWindow.capture_viewport_after_draw(get_viewport())
	var path: String = folder.path_join(picture.validate_filename() + ".png")
	var error: Error = NucleusWindow.save_screenshot_image(image, path)
	if error != OK:
		_failures += 1
		printerr("%s: %s" % [picture, error_string(error)])
		return
	_taken[picture] = image
	print("ok %s" % path)


func frames(count: int = 1) -> void:
	for index: int in count:
		await get_tree().process_frame


## Seconds of the game.
func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Waits for `condition`, a Callable that returns true. False if it took more real `seconds`.
func until(condition: Callable, seconds: float = 20.0) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > limit:
			_failures += 1
			printerr("It waited for something that did not happen.")
			return false
		await get_tree().process_frame
	return true


## Every picture in one, in the order they were taken.
static func build_sheet(pictures: Array[Image], cell_width: int) -> Image:
	if pictures.is_empty():
		return null
	var columns: int = ceili(sqrt(pictures.size()))
	var cells: Array[Image] = []
	var cell_height: int = 1
	for picture: Image in pictures:
		var cell: Image = picture.duplicate() as Image
		var height: int = maxi(1, roundi(float(cell_width) * cell.get_height() / cell.get_width()))
		cell.convert(Image.FORMAT_RGB8)
		cell.resize(cell_width, height, Image.INTERPOLATE_LANCZOS)
		cells.append(cell)
		cell_height = maxi(cell_height, height)
	var rows: int = ceili(float(cells.size()) / columns)
	var sheet: Image = Image.create_empty(
		columns * cell_width, rows * cell_height, false, Image.FORMAT_RGB8
	)
	for index: int in cells.size():
		@warning_ignore("integer_division")
		var place := Vector2i(index % columns * cell_width, index / columns * cell_height)
		sheet.blit_rect(cells[index], Rect2i(Vector2i.ZERO, cells[index].get_size()), place)
	return sheet


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_stop("Pictures need a window: run it without --headless.")
		return
	var all: Array[String] = []
	for method: Dictionary in get_method_list():
		if String(method["name"]).begins_with("shot_") and method["name"] not in all:
			all.append(method["name"])
	var wanted: Array[String] = []
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--"):
			_options[argument.trim_prefix("--").get_slice("=", 0)] = argument.get_slice("=", 1)
		elif "shot_" + argument.trim_prefix("shot_") in all:
			wanted.append("shot_" + argument.trim_prefix("shot_"))
		else:
			_stop("There is no shot called %s." % argument)
			return
	if NucleusSave.begin_rehearsal() not in [OK, ERR_ALREADY_IN_USE]:
		_stop("The progress of the player cannot be protected.")
		return
	NucleusSettings.begin_rehearsal()
	_keep_out_of_the_project()
	if _options.has("lang"):
		TranslationServer.set_locale(_options["lang"])
	for shot: String in wanted if not wanted.is_empty() else all:
		var picture: String = shot.trim_prefix("shot_")
		await call(&"before")
		await call(StringName(shot))
		if not _taken.has(picture):
			await save(picture)
		await call(&"after")
	if _taken.size() > 1:
		var sheet: Image = build_sheet(_taken.values(), sheet_cell_width)
		NucleusWindow.save_screenshot_image(sheet, folder.path_join("sheet.png"))
	NucleusSettings.end_rehearsal()
	NucleusSave.end_rehearsal()
	print("Captures: %d pictures, %d failures." % [_taken.size(), _failures])
	get_tree().quit(0 if _failures == 0 and not _taken.is_empty() else 1)


## Without this file the editor would import every picture.
func _keep_out_of_the_project() -> void:
	var path: String = folder.path_join(".gdignore")
	if not folder.begins_with("res://") or FileAccess.file_exists(path):
		return
	if DirAccess.make_dir_recursive_absolute(folder) == OK:
		FileAccess.open(path, FileAccess.WRITE)


func _stop(reason: String) -> void:
	printerr(reason)
	get_tree().quit(2)
