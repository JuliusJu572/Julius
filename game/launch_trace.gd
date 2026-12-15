extends RefCounted
## Local diagnostics, no device identifiers or player data. Engine ticks
## exclude the time spent launching the process and attaching a debugger.
const PATH := "user://julius-launch.log"
static var active := false
static var log_file: FileAccess

static func start():
	active = true
	if OS.has_feature("mobile"):
		log_file = FileAccess.open(PATH,FileAccess.WRITE)
		if log_file:
			log_file.store_line("%s UTC  %s"%[Time.get_datetime_string_from_system(true),ProjectSettings.get_setting("application/config/version")])
	mark("start")

static func mark(stage:String):
	if not active:return
	var line := "Julius launch %s at %d ms"%[stage,Time.get_ticks_msec()]
	print(line)
	if log_file:
		log_file.store_line(line)
		log_file.flush()

static func finish():
	mark("home_frame")
	log_file = null
	active = false
