extends SceneTree
# Run from the repository root with OpenCitadel as --path. Pass the absolute
# path of this folder after --. Only the PNG files in its png/ folder are written.
const Bag = preload("res://scripts/ui/bag_icons.gd")
const Forest = preload("forest_icons.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Pass the icon folder after --")
		quit(2)
		return
	var destination := args[0].path_join("png")
	if DirAccess.make_dir_recursive_absolute(destination) != OK:
		quit(1)
		return
	var palette := Bag.PALETTE.duplicate()
	palette.merge(Forest.EXTRA_PALETTE)
	for key in palette:
		palette[key] = Color(palette[key])
	var seen := []
	for id in Forest.INDEX:
		var rows: Array = Forest.SPRITES[id]
		var width := 0
		for row: String in rows:
			width = maxi(width, row.length())
			for symbol in row:
				if symbol != "." and not palette.has(symbol):
					printerr(id, " unknown color ", symbol)
					quit(1)
					return
		if maxi(width, rows.size()) > Bag.SIZE - 2 or Bag.SPRITES.has(id):
			printerr(id, " too large or ID in use")
			quit(1)
			return
		var icon := Image.create(Bag.SIZE, Bag.SIZE, false, Image.FORMAT_RGBA8)
		var center := Vector2i((Bag.SIZE - width) >> 1, (Bag.SIZE - rows.size()) >> 1)
		Bag._paint(icon, rows, center, palette)
		if icon.get_data() in seen or icon.is_invisible() or icon.detect_alpha() != Image.ALPHA_BIT:
			printerr(id, " duplicate, empty or invalid transparency")
			quit(1)
			return
		seen.append(icon.get_data())
		if icon.save_png(destination.path_join(id + ".png")) != OK:
			quit(1)
			return
	print(seen.size(), " unique icons exported")
	quit()
