extends RefCounted
## 小型二进制存档库。只存 Variant 数据，拒绝反序列化对象。
## 临时文件写完校验后才轮转上一个有效文件，异常退出时取最高修订号。
const MAGIC = 0x4d334352
const FORMAT = 1
const MAX_BYTES = 64 * 1024 * 1024

var folder: String

# Only the v7 terrain plan is immutable. Keep its compressed bytes in every
# revision, so either backup is self-contained even after a power loss.
var _terrain_layout:Dictionary
var _terrain_blob:Dictionary
const MAP_CODEC:=FileAccess.COMPRESSION_FASTLZ

func _record_bytes(slot:String,record:Dictionary) -> PackedByteArray:
	var layout=record.get("layout")
	if slot!="run" or not layout is Dictionary or not layout.has("terrain") or layout.get("version")!=7:
		return var_to_bytes(record)
	if not is_same(_terrain_layout,layout):
		var raw:=var_to_bytes(layout)
		if raw.is_empty() or raw.size()>MAX_BYTES:return PackedByteArray()
		var encoded:=raw.compress(MAP_CODEC)
		if encoded.is_empty():return var_to_bytes(record)
		_terrain_layout=layout
		_terrain_blob={"packed_v7":encoded,"length":raw.size()}
	var snapshot:=record.duplicate()
	snapshot.layout=_terrain_blob
	return var_to_bytes(snapshot)

func _init(root: String) -> void:
	folder = root
	DirAccess.make_dir_recursive_absolute(folder)

func _path(slot: String, suffix: String = "") -> String:
	return folder.path_join(slot + ".sav" + suffix)

func _hash(data: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish()

func _payload(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() < 41 or f.get_length() > MAX_BYTES:
		return PackedByteArray()
	if f.get_32() != MAGIC or f.get_32() != FORMAT:
		return PackedByteArray()
	var expected := f.get_buffer(32)
	var data := f.get_buffer(f.get_length() - 40)
	f.close()
	if _hash(data) != expected:
		return PackedByteArray()
	return data

func _decode(data: PackedByteArray) -> Dictionary:
	if data.is_empty():
		return {}
	var decoded = bytes_to_var(data)
	if decoded is Dictionary and decoded.get("revision") is int:
		var blob=decoded.get("layout")
		if blob is Dictionary and blob.has("packed_v7"):
			if not blob.packed_v7 is PackedByteArray or not blob.get("length") is int:return {}
			if blob.length<1 or blob.length>MAX_BYTES or blob.packed_v7.is_empty():return {}
			var raw:PackedByteArray=blob.packed_v7.decompress(blob.length,MAP_CODEC)
			if raw.size()!=blob.length:return {}
			var plan=bytes_to_var(raw)
			if not plan is Dictionary or plan.get("version")!=7 or not plan.has("terrain"):return {}
			decoded.layout=plan
		return decoded
	return {}

func latest(slot: String) -> Dictionary:
	var current := _decode(_payload(_path(slot)))
	var pending := _decode(_payload(_path(slot, ".tmp")))
	if pending.get("revision", -1) > current.get("revision", -1):
		return pending
	# 备份始终早于当前文件。仅当主文件和临时文件都不可用时才反序列化。
	if current.is_empty():
		return _decode(_payload(_path(slot, ".bak")))
	return current

func write(slot: String, record: Dictionary) -> bool:
	var current := _path(slot)
	var temp := _path(slot, ".tmp")
	var backup := _path(slot, ".bak")
	var data := _record_bytes(slot,record)
	if data.is_empty() or data.size() + 40 > MAX_BYTES:
		return false
	# 从中断的事务恢复时，先保证即将被覆盖的临时文件已落入正式槽。
	var old := _payload(current)
	var staged := _payload(temp)
	if not staged.is_empty() and _decode(staged).get("revision", -1) > _decode(old).get("revision", -1):
		if DirAccess.rename_absolute(temp, current) != OK:
			return false
		old = staged
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if not f:
		return false
	f.store_32(MAGIC)
	f.store_32(FORMAT)
	f.store_buffer(_hash(data))
	f.store_buffer(data)
	f.flush()
	var success := f.get_error() == OK
	f.close()
	# 关闭后重新读取文件并校验头、摘要及全部字节，避免每次拾取都反序列化整层。
	if not success or _payload(temp) != data:
		return false
	# 损坏的主槽不能覆盖完好的备份。
	if not old.is_empty() and DirAccess.rename_absolute(current, backup) != OK:
		return false
	return DirAccess.rename_absolute(temp, current) == OK

func clear(slot: String) -> void:
	if slot=="run":
		_terrain_layout={}
		_terrain_blob={}
	for suffix in ["", ".tmp", ".bak"]:
		var path := _path(slot, suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
