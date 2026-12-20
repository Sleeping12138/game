extends RefCounted
## Stored only with the existing display settings. Map and save formats stay independent.
enum { LOW, MEDIUM, HIGH }
const LABELS := ["低", "中", "高"]

static func read(settings: Dictionary) -> int:
	var fallback := MEDIUM if OS.has_feature("mobile") else HIGH
	return clampi(int(settings.get("environment_quality", fallback)), LOW, HIGH)
