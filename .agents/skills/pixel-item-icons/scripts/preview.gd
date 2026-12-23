# Run with Godot --headless --path outputs/OpenCitadel --script <this file> -- <output.png> <IDs or PNG paths...>
extends SceneTree

const Icons = preload("res://scripts/ui/bag_icons.gd")
const CELL := Vector2i(200, 264)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0].get_extension().to_lower() != "png":
		printerr("用法：输出.png 物品ID或PNG路径 [更多物品...]")
		quit(2)
		return
	var output := args[0]
	if FileAccess.file_exists(output):
		printerr("预览文件已存在，请另选路径 ", output)
		quit(2)
		return

	var count := args.size() - 1
	var columns := mini(6, count)
	var rows := ceili(float(count) / columns)
	var sheet := Image.create(columns * CELL.x, rows * CELL.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("171b29"))
	for i in count:
		var source := args[i + 1]
		var icon := _read_icon(source)
		if icon == null:
			quit(1)
			return
		var origin := Vector2i(i % columns, floori(float(i) / columns)) * CELL
		_draw_cell(sheet, origin, icon)
		print(i + 1, "  ", source)

	var error := sheet.save_png(output)
	if error != OK:
		printerr("无法写入 ", output, "  ", error_string(error))
	quit(0 if error == OK else 1)

func _read_icon(source: String) -> Image:
	var icon := Image.new()
	if Icons.SPRITES.has(source) or Icons.Forest.SPRITES.has(source):
		icon = Icons.icon(source).get_image()
	elif source.get_extension().to_lower() == "png" and FileAccess.file_exists(source):
		if icon.load(source) != OK:
			printerr("无法读取 PNG ", source)
			return null
	else:
		printerr("找不到物品 ID 或 PNG ", source)
		return null
	if icon.get_size() != Vector2i(Icons.SIZE, Icons.SIZE):
		printerr("图标应为 ", Icons.SIZE, "×", Icons.SIZE, "，实际为 ", icon.get_size(), "  ", source)
		return null
	icon.convert(Image.FORMAT_RGBA8)
	if icon.is_invisible() or icon.detect_alpha() != Image.ALPHA_BIT:
		printerr("需要可见主体、全透明背景和无半透明的像素边缘 ", source)
		return null
	return icon

func _place(sheet: Image, center: Vector2i, icon: Image, size: int) -> void:
	var scaled := icon.duplicate() as Image
	scaled.resize(size, size, Image.INTERPOLATE_NEAREST)
	sheet.blend_rect(scaled, Rect2i(Vector2i.ZERO, scaled.get_size()), center - scaled.get_size() / 2)

func _slot(sheet: Image, center: Vector2i, icon: Image, size: int, fill: Color) -> void:
	# Mirror bag_panel.gd's recessed bevel, without selection or quality overlays.
	var extent := Vector2i(size, size)
	var rect := Rect2i(center - extent / 2, extent)
	sheet.fill_rect(rect, Color("f6f6f2"))
	sheet.fill_rect(Rect2i(rect.position, extent - Vector2i(3, 3)), Color("454956"))
	sheet.fill_rect(rect.grow(-3), fill)
	_place(sheet, center, icon, 40)

func _draw_cell(sheet: Image, origin: Vector2i, icon: Image) -> void:
	sheet.fill_rect(Rect2i(origin + Vector2i(6, 6), CELL - Vector2i(12, 12)), Color("2c3345"))
	_place(sheet, origin + Vector2i(100, 94), icon, Icons.SIZE * 8)
	_place(sheet, origin + Vector2i(26, 212), icon, Icons.SIZE)
	_slot(sheet, origin + Vector2i(82, 212), icon, 72, Color("828894"))
	_slot(sheet, origin + Vector2i(156, 212), icon, 60, Color("717886"))
