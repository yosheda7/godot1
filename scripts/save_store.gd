extends RefCounted
# Safe file writing and player settings. No gameplay logic here.

const SETTINGS_PATH := "user://hollow_tide_settings.cfg"

# Write to a temp file, keep the last good save as .bak, then swap.
static func write_json(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		return false
	if FileAccess.file_exists(path):
		var old := JSON.new()
		if old.parse(FileAccess.get_file_as_string(path)) == OK and valid_progress(old.data):
			if DirAccess.copy_absolute(path, path + ".bak") != OK:
				return false
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

static func valid_progress(data: Variant) -> bool:
	if not data is Dictionary or not data.has("version") or not data.has("memories"):
		return false
	if data.version != 1 and data.version != 2:
		return false
	var memories: Variant = data.memories
	if not memories is Array or memories.size() != 3:
		return false
	for memory in memories:
		if not memory is bool:
			return false
	return (not data.has("secret_revealed") or data.secret_revealed is bool) and (not data.has("bell_broken") or data.bell_broken is bool)

static func load_shake(path: String = SETTINGS_PATH) -> float:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return 1.0
	var value: Variant = config.get_value("video", "shake", 1.0)
	return clampf(value, 0.0, 1.0) if value is float else 1.0

static func save_shake(value: float, path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	config.set_value("video", "shake", value)
	config.save(path)
