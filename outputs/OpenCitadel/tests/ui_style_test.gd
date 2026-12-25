extends SceneTree
## godot --headless --path outputs/OpenCitadel -s tests/ui_style_test.gd
const Style = preload("res://scripts/ui/ui_style.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func readable(ink: Color, bg: Color):
	var a := bg.blend(ink).srgb_to_linear().get_luminance()
	var b := bg.srgb_to_linear().get_luminance()
	var ratio := (maxf(a, b) + .05) / (minf(a, b) + .05)
	check(ratio >= 4.5, "%s on %s contrast %.2f" % [ink, bg, ratio])

func _initialize():
	for scene: Color in [Color.BLACK, Color.WHITE]:
		var panel := scene.blend(Style.PANEL)
		for ink: Color in [Style.TEXT, Style.SUBTLE, Style.NUMBER, Style.ACCENT, Style.UNAVAILABLE]:
			readable(ink, panel)
		for fill: Color in [Style.HEADER, Style.SELECTED, Style.PRIMARY, Style.SECONDARY]:
			readable(Style.TEXT, panel.blend(fill))
		readable(Style.SUBTLE, panel.blend(Style.DISABLED))
		readable(Style.NUMBER, panel.blend(Style.PRIMARY))

	for primary in [false, true]:
		check(Style.action_fill(primary, false) == Style.DISABLED, "disabled fill")
		for focused in [false, true]:
			check(Style.action_edge(primary, false, focused) == Style.DIVIDER, "disabled edge")
		check(Style.action_edge(primary, true, true) == Style.FOCUS, "focus edge")
		check(Style.action_edge(primary, true, false) == (Style.ACCENT if primary else Style.LINE), "enabled edge")
		check(Style.action_fill(primary, true) == (Style.PRIMARY if primary else Style.SECONDARY), "enabled fill")

	check(Style.TOUCH_MIN >= 48, "touch target minimum")
	for visual: Rect2 in [
		Rect2(73, 87, 32, 32), Rect2(73, 87, 81, 23), Rect2(73, 87, 25, 61),
		Rect2(73, 87, 180, 60), Rect2(2.25, 9.5, 48, 48), Rect2(51.5, 87.25, 22.5, 33),
	]:
		var size := visual.size
		var hit := Style.hit_rect(visual, true)
		check(Style.hit_rect(visual, false) == visual, "mouse bounds")
		check(hit.size == size.max(Vector2.ONE * Style.TOUCH_MIN), "touch size " + str(size))
		check(hit.get_center().is_equal_approx(visual.get_center()) and hit.encloses(visual), "touch center " + str(size))
		if size.x >= Style.TOUCH_MIN and size.y >= Style.TOUCH_MIN:
			check(hit == visual, "preserve large target " + str(visual))
	print("UI style checks=", checks, " failures=", failures)
	quit(int(failures > 0))
