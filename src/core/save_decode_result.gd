class_name SaveDecodeResult
extends RefCounted
## What [method SaveCodec.decode] found in a save file's text.

enum Status {
	OK,       ## [member data] holds the loaded save.
	CORRUPT,  ## Not valid JSON, or not a JSON object.
	TOO_NEW,  ## Written by a newer build; must not be loaded or overwritten.
	MISSING,  ## No save file (only [SaveStore] reports this).
}

var status: Status = Status.OK
## The loaded save when [member status] is OK, otherwise null.
var data: SaveData = null
## The version number the file declared (0 if it declared none).
var file_version: int = 0


static func ok(p_data: SaveData, p_file_version: int) -> SaveDecodeResult:
	var r := SaveDecodeResult.new()
	r.data = p_data
	r.file_version = p_file_version
	return r


static func failed(p_status: Status, p_file_version: int = 0) -> SaveDecodeResult:
	var r := SaveDecodeResult.new()
	r.status = p_status
	r.file_version = p_file_version
	return r


func is_ok() -> bool:
	return status == Status.OK
