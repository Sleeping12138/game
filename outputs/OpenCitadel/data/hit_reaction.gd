extends RefCounted
## Simulation seconds. The single reaction record in run.d.combat survives a
## reload, including a hidden hit history after the short animation finishes.
const WINDOW := 2.0
const LIGHT := .30
const HEAVY := .40
const STUMBLE_END := .16
const FALL_END := .46
const RISE_START := FALL_END + .80
const DOWN := RISE_START + .50
const PROTECTION := 1.0
const WEAPON_DROP_CHANCE := 0.80
const LENGTH := {"light":LIGHT, "heavy":HEAVY, "down":DOWN}
const EPS := .000001

static func age(state: Dictionary) -> float:
	return state.reaction.age if state.has("reaction") else 0.

static func kind(state: Dictionary) -> String:
	if not state.has("reaction"): return ""
	var r: Dictionary = state.reaction
	return r.kind if r.age + EPS < LENGTH[r.kind] else ""

static func locked(state: Dictionary) -> bool:
	return kind(state) == "down"

static func immune(state: Dictionary) -> bool:
	# The down record expires one second after control has returned.
	return state.has("reaction") and state.reaction.kind == "down"

static func protected_time(state: Dictionary) -> float:
	if not immune(state) or locked(state): return 0.
	return minf(PROTECTION, DOWN + PROTECTION - age(state))

static func advance(state: Dictionary, dt: float) -> void:
	if not state.has("reaction"): return
	var r: Dictionary = state.reaction
	r.age += dt
	if r.kind == "down":
		if r.age + EPS >= DOWN + PROTECTION: state.erase("reaction")
	elif r.age > WINDOW + EPS:
		state.erase("reaction")

## Called only for a damaging, nonfatal hit. The second hit stores its distance
## from the first. The next hit tests the span of all three, then slides the
## pair forward if the oldest hit has fallen outside the two-second window.
static func receive(state: Dictionary, force_down: bool) -> bool:
	var gap := age(state)
	if force_down or (state.has("reaction") and state.reaction.get("gap", INF) + gap <= WINDOW + EPS):
		state.reaction = {"kind":"down", "age":0.}
		return true
	if state.has("reaction"):
		state.reaction = {"kind":"heavy", "age":0., "gap":gap}
	else:
		state.reaction = {"kind":"light", "age":0.}
	return false
