extends SceneTree
## Bounded and reproducible difficulty lab. Flags follow Godot's "--" separator.
## godot --headless -s scripts/balance.gd -- --calibrate --all
const Pilot = preload("res://scripts/pilot.gd")
const Balance = preload("res://game/balance.gd")
const SCREEN := [127, 416, 943, 2827]
const CONFIRM := [7254, 2843, 5917, 8134, 4080, 3321]
const AUDIT := [9871, 3247, 2786, 1438, 6319, 6640, 9124, 7439]
const PROFILE := "res://game/balance.gd"
const PROFILE_PREFIX := "const ROOMS := "
const REPORT := "res://builds/balance.json"
const SAMPLE := [0, 1, 4, 5, 10, 14, 15, 31, 44, 60, 96, 97, 115, 119, 131, 145, 149, 156, 164, 171, 172, 173, 190, 200, 202, 204, 206, 210,
	214, 231, 240, 251, 254, 255]

var pilot := Pilot.new()
var limits := []
var calibrate := false
var use_stdout := false
var apply_changes := false
var original := ""


static func can_apply(options: PackedStringArray) -> bool:
	# No partial-room edits, no stale JSON input and no accidental stdout writes.
	return (options.size() == 3 and "--all" in options and "--calibrate" in options
		and "--apply" in options)


func _initialize() -> void:
	var options := OS.get_cmdline_user_args()
	if preload("res://game/rules.gd").ROOMS and ("--apply" in options or "--calibrate" in options):
		printerr("Legacy survival targets disabled for mission timelines. Run scripts/mission_trials.gd instead.")
		quit(2)
		return
	if "--apply" in options:
		if not can_apply(options):
			printerr("--apply requires exactly --calibrate --all --apply.")
			quit(2)
			return
		original = FileAccess.get_file_as_string(PROFILE)
		if original.is_empty():
			printerr("No readable balance source.")
			quit(1)
			return
	for arg in options:
		if arg == "--all":
			limits = range(256)
		elif arg.begins_with("--rooms="):
			limits.clear()
			for raw in arg.trim_prefix("--rooms=").split(","):
				if not raw.is_valid_int() or int(raw) not in range(256):
					printerr("Invalid room ", raw)
					quit(2)
					return
				if not int(raw) in limits: limits.append(int(raw))
		elif arg == "--calibrate":
			calibrate = true
		elif arg == "--apply":
			apply_changes = true
		elif arg == "--stdout":
			use_stdout = true
		else:
			printerr("Unknown option: ", arg)
			quit(2)
			return
	if limits.is_empty(): limits = SAMPLE
	_run.call_deferred()


func _series(room: int, seeds: Array, pressure: float) -> Dictionary:
	var trials := []
	var clears := 0
	var elapsed := 0.0
	var survival := []
	for value in seeds:
		var record := pilot.fly(root, room, value, pressure)
		trials.append(record)
		if record.won: clears += 1
		elapsed += record.seconds
		survival.append(record.seconds)
	survival.sort()
	return {
		"clears": clears, "pressure": pressure,
		"average_seconds": snappedf(elapsed / seeds.size(), .01),
		"median_seconds": snappedf((survival[(seeds.size()-1)/2] + survival[seeds.size()/2]) * .5, .01),
		"trials": trials
	}


static func candidate(room: int, screen: Dictionary, base: float) -> float:
	# Compute from a neutral reference. Never stack an adjustment on a previous one.
	if room <= 0 or room > 255 or not is_equal_approx(base, 1.0) or screen.clears > 0:
		return base
	var boss := room % 5 == 0
	var threshold := 18.0 + .048 * room if boss else 33.0
	if screen.median_seconds >= threshold: return base
	return clampf(.86 if screen.average_seconds < threshold*.66 else .90,
		Balance.MIN_PRESSURE, Balance.MAX_PRESSURE)


static func accept(before: Dictionary, after: Dictionary) -> bool:
	if before.trials.size() != after.trials.size() or before.trials.is_empty():
		return false
	var lost := 0
	var paired := {}
	var prior_wins := 0
	var revised_wins := 0
	for i in before.trials.size():
		var key = before.trials[i].get("seed")
		if key == null or key != after.trials[i].get("seed") or paired.has(key):
			return false
		paired[key] = true
		if before.trials[i].won: prior_wins += 1
		if after.trials[i].won: revised_wins += 1
		if before.trials[i].won and not after.trials[i].won: lost += 1
	return (before.clears == prior_wins and after.clears == revised_wins
		and after.clears >= before.clears + 2 and lost <= 1
		and after.clears < after.trials.size()
		and after.average_seconds >= before.average_seconds)


func _assess(room: int) -> Dictionary:
	var base := 1.0 if calibrate else Balance.factor(room)
	var initial := _series(room, SCREEN, base)
	var row := {"level": room, "screen": initial, "recommended": base}
	if not calibrate: return row
	var adjust := candidate(room, initial, base)
	if is_equal_approx(adjust, base): return row
	# Same seeds in each pair. Validation seeds never informed the candidate value.
	var prior := _series(room, CONFIRM, base)
	var revised := _series(room, CONFIRM, adjust)
	row.before = prior
	row.after = revised
	if accept(prior, revised):
		# Locked holdout: no search for a second candidate if the effect disappears.
		row.audit_before = _series(room, AUDIT, base)
		row.audit_after = _series(room, AUDIT, adjust)
		if accept(row.audit_before, row.audit_after):
			row.recommended = adjust
	return row


static func _matches(series: Dictionary, seeds: Array, factor: float) -> bool:
	if series.get("pressure") != factor or series.get("trials", []).size() != seeds.size():
		return false
	for i in seeds.size():
		if series.trials[i].get("seed") != seeds[i]: return false
	return true


static func profile_line(rows: Array) -> String:
	# Derive the values directly from this execution's ordered per-room data.
	# A missing trial or a partial sweep invalidates the whole proposed write.
	if rows.size() != 256: return ""
	var entries := PackedStringArray()
	for id in rows.size():
		var row: Dictionary = rows[id]
		if row.get("level") != id or not _matches(row.screen, SCREEN, 1.0): return ""
		var value: float = row.recommended
		if not is_finite(value) or value < Balance.MIN_PRESSURE or value > Balance.MAX_PRESSURE:
			return ""
		var proposal := candidate(id, row.screen, 1.0)
		var expected := 1.0
		if proposal != 1.0:
			if not _matches(row.get("before", {}), CONFIRM, 1.0) \
					or not _matches(row.get("after", {}), CONFIRM, proposal):
				return ""
			if accept(row.before, row.after):
				if not _matches(row.get("audit_before", {}), AUDIT, 1.0) \
						or not _matches(row.get("audit_after", {}), AUDIT, proposal):
					return ""
				if accept(row.audit_before, row.audit_after): expected = proposal
		if value != expected: return ""
		if value != 1.0:
			entries.append("%d: %s" % [id, ("%.2f" % value).trim_prefix("0")])
	return PROFILE_PREFIX + "{" + ", ".join(entries) + "}"


static func replace_line(source: String, rows: Array) -> String:
	var replacement := profile_line(rows)
	if replacement.is_empty(): return ""
	var found := false
	var lines := source.split("\n")
	for i in lines.size():
		if not lines[i].begins_with(PROFILE_PREFIX): continue
		if found: return ""
		found = true
		lines[i] = replacement
	return "\n".join(lines) if found else ""


static func _write_atomic(path: String, contents: String) -> bool:
	var temp := "%s.%d.tmp" % [path, OS.get_process_id()]
	var output := FileAccess.open(temp, FileAccess.WRITE)
	if not output: return false
	var written := output.store_string(contents)
	output.close()
	if written and FileAccess.get_file_as_string(temp) == contents \
			and DirAccess.rename_absolute(temp, path) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false


func _publish(report: Dictionary) -> bool:
	var next := original
	if apply_changes:
		next = replace_line(original, report.rooms)
		if next.is_empty() or FileAccess.get_file_as_string(PROFILE) != original:
			printerr("Balance input invalid or source modified during calibration.")
			return false
		if next != original and not _write_atomic(PROFILE, next):
			printerr("Could not replace balance source.")
			return false
	DirAccess.make_dir_recursive_absolute("res://builds")
	if not _write_atomic(REPORT, JSON.stringify(report, "\t")):
		if next != original and FileAccess.get_file_as_string(PROFILE) == next:
			if not _write_atomic(PROFILE, original):
				printerr("Unable to roll back ", PROFILE)
		printerr("Cannot write ", REPORT)
		return false
	if apply_changes: print("Profile already current." if next == original else "Updated " + PROFILE)
	return true


func _run() -> void:
	var report := {
		"fps": Pilot.FPS, "response_frames": Pilot.REACTION, "speed": Pilot.SPEED,
		"base": "neutral" if calibrate else "published", "calibrate": calibrate, "rooms": [], "recommendations": {}
	}
	for room in limits:
		var data := _assess(room)
		report.rooms.append(data)
		if data.recommended != data.screen.pressure:
			report.recommendations[str(room)] = data.recommended
		if not use_stdout:
			print("%3d    %d/%d    %6.2f s    %.2f -> %.2f" %
				[room, data.screen.clears, SCREEN.size(), data.screen.median_seconds,
				data.screen.pressure, data.recommended])
	if use_stdout:
		print(JSON.stringify(report))
	else:
		if not _publish(report):
			quit(1)
			return
		print("Wrote ", REPORT, "  Adjustments: ", report.recommendations)
	quit()
