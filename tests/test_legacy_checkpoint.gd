extends SceneTree
## godot --headless --script tests/test_legacy_checkpoint.gd
## All fixtures live in a fresh OS temporary directory. Never load the game's
## default checkpoint or resolve a gallery path outside this directory.
const Profile := preload("res://game/profile.gd")
const Album := preload("res://game/album.gd")
const Medals := preload("res://game/medals.gd")
const OLD_FULL := (1 << 54) - 1
const SIXTY := (1 << 60) - 1
const FULL := (1 << 61) - 1
const TROPHY := 1 << 25
const SLOTS := [2, 0, 3, 1]
var checks := 0
var errors := 0
var sandbox: DirAccess


class Gallery extends Album:
	var folder: String

	func _init(directory: String):
		folder = directory

	func _path(slot: int) -> String:
		return folder.path_join("fixture-%d.png" % slot)


func check(ok: bool, why: String):
	checks += 1
	if not ok:
		errors += 1
		push_error(why)


func file(name: String) -> String:
	return sandbox.get_current_dir().path_join(name)


func write(name: String, body: String):
	var out := FileAccess.open(file(name), FileAccess.WRITE)
	check(out != null, "open " + name)
	if out:
		check(out.store_string(body), "write " + name)
		out.close()


func read(name: String) -> Profile:
	var p := Profile.new()
	p.path = file(name)
	p.load_disk()
	return p


func gallery_rows() -> Array:
	var rows := []
	var gallery := Gallery.new(sandbox.get_current_dir())
	for slot in SLOTS:
		var sheet := Image.create(8, 12, false, Image.FORMAT_RGBA8)
		sheet.fill(Color8(50 + slot, 80, 170))
		check(sheet.save_png(gallery._path(slot)) == OK, "create PNG %d" % slot)
		var row := {"slot":slot,"pilot":slot,"level":slot*5,"time":15.5+slot,"kills":slot*3}
		# Retain the original ink sheets and newer full impact screenshots.
		if slot % 2: row.impact = true
		rows.append(row)
	return rows


func check_gallery(data: Dictionary):
	var gallery := Gallery.new(sandbox.get_current_dir())
	gallery.load_saved(data)
	check(gallery.cards.size() == 4, "load all four historical cards")
	for i in gallery.cards.size():
		var row: Dictionary = gallery.cards[i]
		var slot: int = row.slot
		check(slot == SLOTS[i] and row.time == 15.5 + slot and row.level == slot*5, "slot order and context")
		check(row.pilot == slot and row.kills == slot*3 and row.get("impact",false) == bool(slot%2), "preserve card format")
		# Album.flip intentionally skips textures with the dummy renderer.
		var frame := Image.load_from_file(gallery._path(slot))
		check(frame != null and frame.get_size() == Vector2i(8,12) and frame.get_pixel(0,0).r8 == 50+slot, "decode historical PNG %d" % slot)
	check(gallery._next_slot() == SLOTS.back(), "oldest slot still rotates first")


func fresh_and_midgame():
	var fresh := read("first.json")
	check(fresh.data.max_level == 1 and fresh.data.items == 0 and fresh.data.catalog_version == 61, "empty installation")
	check(not FileAccess.file_exists(file("first.json")), "load never creates a checkpoint")
	write("start.json", '{"items":0,"max_level":1,"unlocked":3,"pilot":0,"coins":0}')
	var start := read("start.json")
	check(start.data.items == 0 and start.data.medals == 0 and start.data.cleared == 0, "0.6.1 fresh installation")
	# 0.6.1 used a JSON number below bit 53 and a decimal string above it.
	var numeric := (1<<52) | (1<<46) | (1<<18) | 1
	var payload := {"items":numeric,"coins":138,"pilot":3,"unlocked":11,"max_level":38,"cleared":37,
		"best":113.25,"best_by":[0,45.5,0,113.25,0,0,0,0],"mastery":[0,91,0,701,0,0,0,0],
		"medals":1<<10,"room_stars":{"1":7,"19":5,"37":3},"relative":false,"motion":false}
	write("middle.json", JSON.stringify(payload))
	var mid := read("middle.json")
	check(mid.data.items is int and mid.data.items == numeric, "legacy numeric mask with bit 52 and bit 0")
	check(mid.data.coins == 138 and mid.data.pilot == 3 and mid.data.unlocked == 11, "coins and equipped pilot")
	check(mid.data.max_level == 38 and mid.data.cleared == 37 and mid.data.room_stars == payload.room_stars, "midgame room and star masks")
	check(mid.data.best == 113.25 and mid.data.best_by[3] == 113.25 and mid.data.mastery[3] == 701, "times and mastery")
	check(not mid.data.relative and not mid.data.motion and (mid.data.medals & (1<<10))!=0, "settings and non-derived medal")
	check((mid.data.medals & TROPHY)==0, "partial old catalog has no complete award")
	mid.data.items |= (1<<53) | (1<<54) | (1<<59) | (1<<60)
	mid.save()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file("middle.json")))
	check(raw.items is String and raw.items == str(mid.data.items), "high mask is exact decimal text")
	var reread := read("middle.json")
	check(reread.data.items == (numeric | (1<<53) | (1<<54) | (1<<59) | (1<<60)), "new process sees both ends of sparse mask")
	check(reread.data.room_stars == payload.room_stars and reread.data.coins == 138, "saving new bits leaves old progress alone")


func gallery_and_backup():
	var rows := gallery_rows()
	var stars := {}
	for level in range(1,256):stars[str(level)] = 7
	var full := {"cleared":255,"max_level":255,"pilot":7,"unlocked":255,"room_stars":stars,
			"best":420.5,"coins":1974,"medals":TROPHY,"items":str(OLD_FULL),"album":rows}
	var original := JSON.stringify(full)
	write("legacy.json", original)
	var p := read("legacy.json")
	check(p.data.items == OLD_FULL and (p.data.medals & TROPHY)!=0, "honour previously earned 54-item trophy")
	check(p.data.cleared == 255 and p.data.max_level == 255 and Medals.total(p.data)==765, "all room scores survive")
	check(p.data.pilot == 7 and p.data.unlocked == 255 and p.data.best == 420.5, "full hangar and record")
	check_gallery(p.data)
	p.data.items |= 1<<59
	p.save()
	check(FileAccess.get_file_as_string(file("legacy.json.bak")) == original, "rotate exact 0.6.1 backup")
	var updated := read("legacy.json")
	check(updated.data.items == (OLD_FULL | (1<<59)) and (updated.data.medals & TROPHY)!=0, "legacy trophy after collecting 59")
	check_gallery(updated.data)
	write("legacy.json", '{"coins":197')
	var recovered := read("legacy.json")
	check(recovered.data.items == OLD_FULL and recovered.data.coins == 1974, "corrupt primary falls back to archived profile")
	check_gallery(recovered.data)
	recovered.data.items |= (1<<54) | (1<<59)
	recovered.save()
	check(FileAccess.get_file_as_string(file("legacy.json.bak")) == original, "repair never backs up the broken file")
	var repaired := read("legacy.json")
	check(repaired.data.items == (OLD_FULL | (1<<54) | (1<<59)), "replacement primary wins over older backup")
	check(not FileAccess.file_exists(file("legacy.json.tmp")), "no pending write")
	check_gallery(repaired.data)


func award_boundary():
	# Old complete profiles might not have performed a post-pickup settlement.
	for variant in ["untagged","54","60","61"]:
		var payload := {"items":str(OLD_FULL),"medals":0}
		if variant!="untagged":payload.catalog_version=int(variant)
		var name: String = variant+".json"
		write(name,JSON.stringify(payload))
		var p := read(name)
		check(p.data.catalog_version==61 and ((p.data.medals & TROPHY)!=0)==(variant in ["untagged","54"]), "54-item boundary " + variant)
		p.save()
		var again := read(name)
		check((again.data.medals & TROPHY)==(p.data.medals & TROPHY), "migration stable after save " + variant)
	write("sixty.json", JSON.stringify({"catalog_version":60,"items":str(SIXTY),"medals":0}))
	var complete := read("sixty.json")
	check(complete.data.items==SIXTY and (complete.data.medals & TROPHY)!=0, "award full legacy 60-item collection without inventing item 60")
	check("此前" in Medals.list_for(complete.data)[25].desc, "legacy credit distinguishes the old requirement")
	complete.save()
	var migrated := read("sixty.json")
	check(migrated.data.catalog_version==61 and migrated.data.items==SIXTY and (migrated.data.medals & TROPHY)!=0, "retain earned award after another load")
	migrated.data.items |= 1<<60
	migrated.save()
	var updated := read("sixty.json")
	check(updated.data.items==FULL and "61" in Medals.list_for(updated.data)[25].desc, "last item caught after upgrading")
	for entry in [[60,SIXTY^1,false],[61,SIXTY,false],[61,FULL^1,false],[61,FULL,true]]:
		write("boundary.json",JSON.stringify({"catalog_version":entry[0],"items":str(entry[1]),"medals":0}))
		var p := read("boundary.json")
		check(p.data.items==entry[1] and ((p.data.medals & TROPHY)!=0)==entry[2], "completion threshold %s"%[entry])


func _initialize():
	sandbox = DirAccess.create_temp("julius-legacy-")
	if sandbox == null:
		push_error("Cannot create isolated temporary directory")
		quit(1)
		return
	var folder := sandbox.get_current_dir()
	fresh_and_midgame()
	gallery_and_backup()
	award_boundary()
	sandbox = null
	check(not DirAccess.dir_exists_absolute(folder), "release the test-only directory")
	print("Legacy checkpoint: %d checks, %d errors." % [checks,errors])
	quit(int(errors>0 or checks<80))
