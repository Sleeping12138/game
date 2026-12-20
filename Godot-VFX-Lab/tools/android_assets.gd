extends SceneTree
## Build only in the exporter's temporary staging directory.
const ICON := """<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="0 0 432 432">
<rect width="432" height="432" fill="#10272b"/>
<path fill="#173c3e" d="M0 0h432L0 432z"/>
<path fill="#d29343" d="M216 62L362 216L216 370L70 216Z"/>
<path fill="#10272b" d="M216 72L352 216L216 360L80 216Z"/>
<path fill="#e16d38" d="M213 101L244 194L324 216L241 242L213 332L188 241L104 216L188 191Z"/>
<path fill="#ffe0a1" d="M213 101L220 206L324 216L241 242L213 332L205 227L104 216L188 191Z"/>
<path fill="#fff7dc" d="M213 163L228 202L268 216L228 230L213 270L199 230L156 216L199 202Z"/>
<path fill="#6ce4b9" d="M293 121L302 141L323 150L302 159L293 180L283 159L262 150L283 141Z"/>
</svg>"""

const MONOCHROME := """<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="0 0 432 432">
<path fill="white" d="M203 93L235 186L314 217L231 244L203 332L178 243L94 217L178 190Z"/>
<path fill="white" d="M285 105L297 132L324 144L297 156L285 184L272 156L245 144L272 132Z"/>
</svg>"""

func _initialize():
	var dir := OS.get_environment("VFX_STAGING")
	if dir.is_empty() or not FileAccess.file_exists(dir + "/project.godot"):
		quit(1)
		return
	var image := Image.new()
	if image.load_svg_from_string(ICON) != OK or image.save_png(dir + "/lab_icon.png") != OK:
		quit(1)
		return
	if image.load_svg_from_string(MONOCHROME) != OK or image.save_png(dir + "/mono_icon.png") != OK:
		quit(1)
		return
	var output := FileAccess.open(dir + "/assets/licenses/Godot.txt", FileAccess.WRITE)
	output.store_line(Engine.get_license_text())
	for entry in Engine.get_copyright_info():
		output.store_line("\n" + entry.name)
		for group in entry.parts:
			for line in group.copyright:
				output.store_line(str(line))
			output.store_line(group.license)
	var licenses := Engine.get_license_info()
	for key in licenses:
		output.store_line("\n" + key)
		output.store_line(licenses[key])
	output.close()
	quit()
