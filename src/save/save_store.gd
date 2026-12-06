class_name SaveStore
extends RefCounted
## The only code that touches the save file on disk. Slice 2 plan section 3,
## rule 4, and section 4.8.[br]
## Writes are atomic: the new save goes to [code]save_slot_1.json.tmp[/code]
## first and is then renamed over [code]save_slot_1.json[/code], so a failed
## write never damages the existing save. Tests pass a temporary directory
## to [method _init] and never touch [code]user://[/code].

const FILE_NAME: String = "save_slot_1.json"
const TEMP_SUFFIX: String = ".tmp"
const CORRUPT_FILE_NAME: String = "save_slot_1.corrupt.json"

var dir: String


func _init(p_dir: String = "user://") -> void:
	dir = p_dir


func path() -> String:
	return dir.path_join(FILE_NAME)


func temp_path() -> String:
	return path() + TEMP_SUFFIX


func corrupt_path() -> String:
	return dir.path_join(CORRUPT_FILE_NAME)


func exists() -> bool:
	return FileAccess.file_exists(path())


## Reads the save. MISSING if there is none; CORRUPT if it is not a JSON
## object (the file is then renamed to [code]save_slot_1.corrupt.json[/code]
## so it is kept for inspection and the slot is free); TOO_NEW if a newer
## build wrote it (the file is left exactly as it is).
func read() -> SaveDecodeResult:
	if not exists():
		return SaveDecodeResult.failed(SaveDecodeResult.Status.MISSING)
	var f: FileAccess = FileAccess.open(path(), FileAccess.READ)
	var result: SaveDecodeResult
	if f == null:
		result = SaveDecodeResult.failed(SaveDecodeResult.Status.CORRUPT)
	else:
		var text: String = f.get_as_text()
		f.close()
		result = SaveCodec.decode(text)
	if result.status == SaveDecodeResult.Status.CORRUPT:
		_quarantine()
	return result


## Writes [param data] atomically. Returns OK, or an error with the old save
## (if any) untouched.
func write(data: SaveData) -> Error:
	var err: Error = DirAccess.make_dir_recursive_absolute(dir)
	if err != OK and not DirAccess.dir_exists_absolute(dir):
		return err
	var f: FileAccess = FileAccess.open(temp_path(), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error() if FileAccess.get_open_error() != OK else FAILED
	var stored: bool = f.store_string(SaveCodec.encode(data))
	f.flush()
	var write_err: Error = f.get_error()
	f.close()
	if not stored or write_err != OK:
		DirAccess.remove_absolute(temp_path())
		return write_err if write_err != OK else FAILED
	err = DirAccess.rename_absolute(temp_path(), path())
	if err != OK:
		DirAccess.remove_absolute(temp_path())
	return err


## Deletes the save (New Game). Returns true if no save is left.
func delete() -> bool:
	if FileAccess.file_exists(temp_path()):
		DirAccess.remove_absolute(temp_path())
	if exists():
		DirAccess.remove_absolute(path())
	return not exists()


func _quarantine() -> void:
	if FileAccess.file_exists(corrupt_path()):
		DirAccess.remove_absolute(corrupt_path())
	DirAccess.rename_absolute(path(), corrupt_path())
