extends SceneTree

const Balance := preload("res://game/balance.gd")
const Lab := preload("res://scripts/balance.gd")
const Pilot := preload("res://scripts/pilot.gd")
var errors := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		push_error(reason)


func series(wins: Array, seeds: Array = [], factor := 1.0) -> Dictionary:
	var outcomes := []
	for i in wins.size(): outcomes.append({"won": wins[i], "seed": i if seeds.is_empty() else seeds[i]})
	return {"pressure": factor, "median_seconds": 30.0, "clears": wins.count(true), "trials": outcomes, "average_seconds": 30.0}


func _initialize() -> void:
	_test.call_deferred()


func _test_apply() -> void:
	check(Lab.can_apply(["--calibrate", "--all", "--apply"]), "full opt-in")
	check(not Lab.can_apply(["--apply", "--all"]), "require calibration")
	check(not Lab.can_apply(["--apply", "--calibrate", "--rooms=1"]), "reject partial write")
	check(not Lab.can_apply(["--apply", "--calibrate", "--all", "--stdout"]), "stdout read-only")
	var rows := []
	for i in 256:
		rows.append({"level": i, "screen": series([true, true, true, true], Lab.SCREEN), "recommended": 1.0})
	check(Lab.profile_line(rows.slice(1)).is_empty(), "reject missing room")
	check(Lab.profile_line(rows) == "const ROOMS := {}", "reset all old factors when neutral")
	var r: Dictionary = rows[14]
	r.screen = series([false, false, false, false], Lab.SCREEN)
	r.before = series([true, false, false, false, false, false], Lab.CONFIRM)
	r.after = series([true, true, true, true, false, false], Lab.CONFIRM, .90)
	r.recommended = .90
	check(Lab.profile_line(rows).is_empty(), "reject missing holdout")
	r.audit_before = series([false, true, false, false, false, false, false, false], Lab.AUDIT)
	r.audit_after = series([true, true, true, true, false, false, false, false], Lab.AUDIT, .90)
	var fixture := "# head\nconst ROOMS := {18: .86}\n# tail\n"
	var replaced := Lab.replace_line(fixture, rows)
	check(replaced == "# head\nconst ROOMS := {14: .90}\n# tail\n", "write only literal pressure data")
	check(replaced == Lab.replace_line(replaced, rows), "applying twice is a no-op")
	check(Lab.replace_line(fixture + fixture, rows).is_empty(), "refuse ambiguous source")
	var temp := "user://balance-test-%d-%d.gd" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(Lab._write_atomic(temp, fixture) and Lab._write_atomic(temp, replaced), "atomic replacement")
	check(FileAccess.get_file_as_string(temp) == replaced, "atomic replacement readback")
	DirAccess.remove_absolute(temp)
	for invalid in [.79, 1.13, NAN, INF, .89]:
		r.recommended = invalid
		check(Lab.profile_line(rows).is_empty(), "reject unsupported pressure")
	r.recommended = .90
	r.audit_after.trials[0].seed = -1
	check(not Lab.accept(r.audit_before, r.audit_after), "unpaired seeds")
	check(Lab.profile_line(rows).is_empty(), "reject mismatched pairs")
	r.audit_after.trials.pop_back()
	check(not Lab.accept(r.audit_before, r.audit_after), "unpaired size")


func _test() -> void:
	_test_apply()
	for id in range(-1, 257):
		var factor := Balance.factor(id)
		check(factor >= .80 and factor <= 1.12, "pressure limit")
		if id <= 0 or id > 255: check(factor == 1.0, "no pressure adjustment outside adventure")
	var poor := {"clears": 0, "median_seconds": 10.0, "average_seconds": 15.0}
	check(Lab.candidate(0, poor, 1.0) == 1.0, "ignore survival ranking")
	check(Lab.candidate(37, poor, .9) == .9, "do not stack changes")
	check(Lab.candidate(37, poor, 1.0) < 1.0, "one bounded recommendation")
	poor.clears = 1
	check(Lab.candidate(37, poor, 1.0) == 1.0, "do not adjust with one clear")
	var before := series([true, false, false, false])
	check(Lab.accept(before, series([true, true, true, false])), "accept paired improvement")
	check(not Lab.accept(before, series([true, true, false, false])), "ignore one win")
	check(not Lab.accept(before, series([true, true, true, true])), "preserve challenge")
	var used := {}
	for value in Lab.SCREEN + Lab.CONFIRM + Lab.AUDIT:
		check(not used.has(value), "held-out seeds must not overlap")
		used[value] = true
	var pilot := Pilot.new()
	var first := pilot.fly(root, 5, Lab.SCREEN.front(), 1.0)
	check(first == pilot.fly(root, 5, Lab.SCREEN.front(), 1.0), "same inputs produce identical outcomes")
	var survival := pilot.fly(root, 0, 42, .81, 2)
	check(survival == pilot.fly(root, 0, 42, 1.0, 2), "endless ignores factor")
	print("Balance: bounded calibration, distinct paired seeds, reproducible input. %d errors." % errors)
	quit(1 if errors else 0)
