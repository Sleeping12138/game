extends RefCounted
## One library per streamed mine. Other floors never load its textures or meshes.
const ROOT := "res://scripts/combat/abyss/v2/"
const RELIEF = preload("relief.gdshader")
const MAPS := {
	&"pigment": "Albedo.png", &"carving": "Normal.png",
	&"pack_orm": "ORM.png", &"veins": "Emission.png",
}
# Longest unscaled rest span in metres, before the campaign's visual multiplier.
const SPANS := {
	1:2.267, 2:2.07, 3:1.918, 4:1.726, 5:1.44, 6:2.97, 7:1.8, 8:1.887,
	9:2.0, 10:2.52, 11:1.53, 12:2.182, 13:1.99, 14:1.8, 15:1.62,
	16:3.96, 17:4.768, 19:4.05, 20:4.012, 21:4.155, 22:4.573, 23:6.48,
}
const LIMITS := [236.,103.,48.]
const HYSTERESIS := .085
const RIG_TIER := 2
const CACHE_LIMIT := 16

var enabled := use_upgraded_art()
var _atlas := {}
var _rigs := {}
var _tiers := {}

static func use_upgraded_art()->bool:
	return not OS.get_cmdline_user_args().has("--abyss-v1")

static func choose_lod(projected:float, previous:int) -> int:
	var result := clampi(previous,0,3)
	while result>0 and projected>LIMITS[result-1]*(1.+HYSTERESIS): result-=1
	while result<3 and projected<LIMITS[result]*(1.-HYSTERESIS): result+=1
	return result

func bind_material(target:ShaderMaterial):
	if _atlas.is_empty():
		for key in MAPS:
			_atlas[key]=load(ROOT+MAPS[key])
	target.shader=RELIEF
	for key in _atlas:
		target.set_shader_parameter(key,_atlas[key])

func load_rig(slug:String) -> Node3D:
	if not enabled:return null
	if not _rigs.has(slug):
		var path:=ROOT+slug+"_LOD2.glb"
		if not ResourceLoader.exists(path):return null
		var scene:=load(path) as PackedScene
		if not scene:return null
		_rigs[slug]=scene
	return _rigs[slug].instantiate()

func parts(slug:String, tier:int) -> Dictionary:
	var key:=slug+"_LOD"+str(tier)
	if _tiers.has(key):
		var cached:Dictionary=_tiers[key]
		_tiers.erase(key)
		_tiers[key]=cached
		return cached
	var path:=ROOT+key+".glb"
	if not ResourceLoader.exists(path):return {}
	var scene:=load(path) as PackedScene
	if not scene:return {}
	var root:=scene.instantiate()
	var result:={}
	for part in root.find_children("*","MeshInstance3D",true,false):
		result[String(part.name)]=[part.mesh,part.skin]
	root.free()
	# Keep only recently used variants. Live actors keep their own mesh references.
	if _tiers.size()>=CACHE_LIMIT:_tiers.erase(_tiers.keys().front())
	_tiers[key]=result
	return result

