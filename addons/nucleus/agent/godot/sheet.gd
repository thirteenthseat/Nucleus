extends SceneTree
## Joins the pictures of --folder= in sheet.png, and names those with a single colour.

const FOLDER_ARGUMENT := "--folder="
const SHEET := "sheet.png"
const COLUMNS: int = 3
const CELL_WIDTH: int = 640
const GAP: int = 8
const BACKGROUND := Color(0.12, 0.12, 0.14)


func _initialize() -> void:
	var folder: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(FOLDER_ARGUMENT):
			folder = argument.trim_prefix(FOLDER_ARGUMENT)
	var pictures: Array[Image] = []
	for name: String in DirAccess.get_files_at(folder):
		if name.get_extension() != "png" or name == SHEET:
			continue
		var picture := Image.load_from_file(folder.path_join(name))
		if picture == null or picture.is_empty():
			print("BLANK " + name)
			continue
		if _is_plain(picture):
			print("BLANK " + name)
		pictures.append(picture)
	if not pictures.is_empty():
		_join(pictures).save_png(folder.path_join(SHEET))
	quit()


func _join(pictures: Array[Image]) -> Image:
	var cell := Vector2i(CELL_WIDTH, 1)
	for picture: Image in pictures:
		picture.convert(Image.FORMAT_RGB8)
		var height: int = maxi(1, roundi(float(picture.get_height()) * CELL_WIDTH / picture.get_width()))
		picture.resize(CELL_WIDTH, height, Image.INTERPOLATE_LANCZOS)
		cell.y = maxi(cell.y, height)
	var columns: int = mini(COLUMNS, pictures.size())
	var rows: int = ceili(float(pictures.size()) / columns)
	var sheet := Image.create_empty(
		columns * (cell.x + GAP) - GAP, rows * (cell.y + GAP) - GAP, false, Image.FORMAT_RGB8
	)
	sheet.fill(BACKGROUND)
	for index: int in pictures.size():
		@warning_ignore("integer_division")
		var place := Vector2i(index % columns, index / columns) * (cell + Vector2i(GAP, GAP))
		sheet.blit_rect(pictures[index], Rect2i(Vector2i.ZERO, pictures[index].get_size()), place)
	return sheet


func _is_plain(picture: Image) -> bool:
	var small := picture.duplicate() as Image
	small.convert(Image.FORMAT_RGB8)
	# Averages: one odd pixel does not make a picture.
	small.resize(32, 18, Image.INTERPOLATE_TRILINEAR)
	var data: PackedByteArray = small.get_data()
	for index: int in data.size():
		if absi(data[index] - data[index % 3]) > 2:
			return false
	return true
