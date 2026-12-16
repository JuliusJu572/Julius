extends RefCounted

const Medals = preload("res://game/medals.gd")

var path := "user://flight.json"
var _using_backup := false
var data = {
	"medals":0, "room_stars":{}, "album":[],
	"best":0.0, "best_by":[0,0,0,0,0,0,0,0], "pilot":0, "unlocked":3, "coins":0,
	"plays":0,"seconds":0.0,"kills":0,"chain":0,"recent":[],
	"max_level":1,"cleared":0,"mastery":[0,0,0,0,0,0,0,0],
	"music":true,"sound":true,"vibrate":true,"relative":true,"sensitivity":1.4,
	"offset":52,"motion":true,"catalog_version":Medals.TOTAL_ITEMS,"items":0,"guided":false,"tint":0
}
var volatile_mode = false

func _numbers(values: Array) -> bool:
	for value in values:
		if not (value is int or value is float) or not is_finite(value):
			return false
	return true


func _normalise() -> void:
	data.pilot = clampi(data.pilot, 0, 7)
	data.max_level = clampi(data.max_level, 1, 255)
	data.cleared = clampi(data.cleared, 0, 255)
	data.sensitivity = clampf(data.sensitivity, .65, 1.95)
	data.offset = clampi(data.offset, 4, 100)
	for key in ["mastery", "best_by"]:
		if data[key].size() != 8 or not _numbers(data[key]):
			data[key] = [0, 0, 0, 0, 0, 0, 0, 0]
	if not _numbers(data.recent):
		data.recent = []
	Medals.normalise(data)


func load_disk():
	if volatile_mode: return
	for file in [path, path + ".bak"]:
		if not FileAccess.file_exists(file): continue
		var reader := JSON.new()
		if reader.parse(FileAccess.get_file_as_string(file)) != OK: continue
		var parsed = reader.data
		if not parsed is Dictionary or parsed.is_empty(): continue
		for key in data:
			if not parsed.has(key): continue
			if key=="items":
				var mask=parsed[key]
				if mask is String and mask.is_valid_int():mask=int(mask)
				if (mask is int or mask is float) and mask>=0 and mask==int(mask):
					data.items=int(mask) & Medals.COMPLETE_CATALOG
			elif data[key] is int and (parsed[key] is float or parsed[key] is int):
				data[key] = int(parsed[key])
			elif typeof(data[key]) == typeof(parsed[key]):
				data[key] = parsed[key]
		# Only the first 54-item catalog lacked a version field. A pilot
		# may have finished collecting before the old end-of-run settlement.
		var previous: int = data.catalog_version if parsed.has("catalog_version") else 54
		if previous == 60 or (previous > 0 and previous <= 54):
			var required := (1 << (60 if previous == 60 else 54)) - 1
			if (int(data.items) & required) == required:
				data.medals=int(data.medals)|(1<<25)
		data.catalog_version=Medals.TOTAL_ITEMS
		_normalise()
		_using_backup = file != path
		break


func save():
	if volatile_mode: return
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		push_error("Could not open temporary save")
		return
	# JSON.parse reads numbers as doubles. Bit 60 and bit 0 must coexist.
	var checkpoint:Dictionary=data.duplicate()
	if int(checkpoint.items)>=(1<<53):checkpoint.items=str(checkpoint.items)
	var stored := file.store_string(JSON.stringify(checkpoint, "", true, true))
	file.close()
	if not stored:
		push_error("Could not write temporary save")
		return
	var dir = DirAccess.open("user://")
	# Never rotate a corrupt primary over the known-good backup.
	if not _using_backup and dir.file_exists(path):
		if dir.rename(path, path + ".bak") != OK:
			push_error("Could not back up current save")
			return
	if dir.rename(path + ".tmp", path) != OK:
		push_error("Save failed")
		return
	_using_backup = false


func reward(arena,won:bool) -> Array:
	var id = arena.pilot
	var seconds = arena.elapsed
	data.coins+=arena.coins + (12 if won else 0)
	data.kills+=arena.kills
	data.plays+=1
	data.seconds+=seconds
	data.chain=maxi(data.chain,arena.chain_best)
	data.mastery[id]+=int(seconds)+arena.kills+(40 if won else 0)
	if arena.level==0:
		data.best=maxf(data.best,seconds)
		data.best_by[id]=maxf(data.best_by[id],seconds)
		data.recent.push_front(seconds)
		data.recent.resize(mini(5,data.recent.size()))
	elif won:
		data.cleared=maxi(data.cleared,arena.level)
		data.max_level=mini(255,data.cleared+1)
	var earned := Medals.record(data, arena, won)
	save()
	return earned
