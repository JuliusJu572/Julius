extends SceneTree

const Audio := preload("res://game/audio.gd")
# Lock Arena.ITEMS ordering independently of the preloaded resources.
const POWER_IDS := [
	"splash", "ray", "arc", "orbit", "roller", "spark",
	"ember", "lamp", "shadow", "frost", "thread", "seal",
	"guard", "web", "spin", "lure", "gust", "unroll",
	"sink", "chomp", "rewind", "copy", "magnet", "shell",
	"foil", "mirror", "prism", "warp", "focus", "bounce",
	"tide", "surge", "coins", "sensor", "fork", "fan",
	"return", "pipette", "zip", "eraser", "bloom", "storm",
	"bubbles", "shutter", "helix", "pin", "hinge", "comet",
	"train", "snowball", "sandwich", "butterfly", "relay", "crown",
]
# Quarter-note count and BPM for each historical excerpt.
const SCORE := {
	"menu": [24, 76], "menu_satie1": [36, 81], "menu_satie3": [32, 83],
	"run": [64, 118], "run_prelude": [48, 107], "run_stride": [64, 123],
	"boss": [64, 150], "boss_prelude": [60, 145], "boss_bach": [64, 127],
}


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	# All first-frame sounds must be available before the mixer enters the tree.
	assert(ResourceLoader.has_cached("res://audio/menu.wav"))
	assert(Audio.POWER_SOUNDS.size() == 54)
	for cue in POWER_IDS:
		assert(ResourceLoader.has_cached("res://audio/%s.wav" % cue))
	var mixer := Audio.new()
	mixer.music("menu")
	root.add_child(mixer)
	await process_frame
	assert(mixer._players.size() == 2)
	assert(mixer._players[mixer._active].stream == Audio.FIRST_MENU)
	assert(mixer._voices.size() == 12)
	_check_playlists(mixer)
	_check_toggles(mixer)
	for key in mixer.EFFECTS:
		var stream: AudioStreamWAV = mixer.EFFECTS[key]
		assert(stream.get_length() > .03 and stream.get_length() < 1.0)
		assert(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED)
		assert(not stream.stereo and stream.mix_rate == 24000)
		mixer.sfx(key)
		assert(mixer._voices[key].playing)
	var lengths := {"pop": 76, "pickup": 172, "graze": 180, "volley": 109, "shell_pop": 316}
	for key in lengths:
		var cue: AudioStreamWAV = mixer.EFFECTS[key]
		assert(roundi(cue.get_length() * 1000.0) == lengths[key])
	assert(mixer.COOLDOWN_MS.pop < 60)
	assert(mixer.COOLDOWN_MS.graze >= 360 and mixer.COOLDOWN_MS.graze < 600)
	assert(mixer._voices.graze.pitch_scale == 1.0)
	assert(mixer.LEVELS_DB.pop < mixer.LEVELS_DB.graze and mixer.LEVELS_DB.graze < mixer.LEVELS_DB.pickup)
	mixer.configure(false, false)
	mixer._process(.4)
	for key in mixer.EFFECTS:
		assert(not mixer._voices[key].playing)
	mixer.power(24)
	mixer.power(12)
	mixer.sfx("expire")
	mixer.sfx("volley")
	mixer.sfx("shell_pop")
	mixer.sfx("pop", 20)
	assert(mixer._next.is_empty())
	mixer.configure(false, true)
	_check_contact_cues(mixer)
	_check_powers(mixer)
	if "--audio-clock" in OS.get_cmdline_user_args():
		await _check_audio_clock(mixer)
	# The test queues the entire pickup library inside one frame. Let the
	# audio thread drain stopped playbacks before destroying its players.
	mixer.configure(false,false)
	for voice in mixer.get_children():
		voice.stop()
		voice.stream=null
	await create_timer(.45).timeout
	mixer.queue_free()
	await process_frame
	print("Audio: startup cache, 9 loops, two slots, rotation, pause, mute, 54 power sounds, 12 general cues passed.")
	quit()


func _check_playlists(mixer: Audio) -> void:
	# Scene changes and long sessions both rotate without touching global RNG.
	seed(8710)
	var expected := randi()
	seed(8710)
	var used := {}
	for mode in mixer.TRACKS:
		mixer.music(mode)
		var list: Array = mixer.TRACKS[mode]
		assert(list.size() >= 3)
		for key in list:
			mixer._process(.4)
			var player := mixer._players[mixer._active]
			var stream := player.stream as AudioStreamWAV
			assert(stream.resource_path == "res://audio/%s.wav" % key)
			assert(not used.has(key))
			used[key] = true
			assert(stream.stereo and stream.mix_rate == 32000)
			assert(stream.format == AudioStreamWAV.FORMAT_QOA)
			assert(absf(stream.get_length() - SCORE[key][0] * 60.0 / SCORE[key][1]) <= 1.0 / stream.mix_rate)
			assert(stream.loop_begin == 0 and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
			assert(stream.loop_end == roundi(stream.get_length() * stream.mix_rate))
			assert(player.playing and not player.stream_paused)
			assert(not mixer._players[1 - mixer._active].stream)
			mixer.music(mode)
			mixer._follow_position(stream.get_length() - .01, stream.get_length())
			mixer._follow_position(.01, stream.get_length())
			assert(mixer._wraps == 1 and player == mixer._players[mixer._active])
			mixer._follow_position(stream.get_length() - .15, stream.get_length())
			assert(player != mixer._players[mixer._active] and player.playing)
		assert(mixer._index[mode] == 0)
	assert(used.size() == SCORE.size() and randi() == expected)
	# Interrupt a crossfade with a second transition.
	mixer.music("run")
	mixer._process(.08)
	mixer.music("menu")
	mixer._process(.4)
	assert(mixer._players[mixer._active].stream.resource_path.ends_with("menu_satie1.wav"))


func _check_toggles(mixer: Audio) -> void:
	mixer.music("run")
	mixer._process(.4)
	var before := mixer._players[mixer._active]
	var previous := before.stream
	var order := mixer._index.duplicate()
	mixer.music("pause")
	mixer.music("pause")
	assert(before.stream_paused and not mixer.is_processing())
	mixer.configure(false, true)
	mixer.configure(true, true)
	assert(before.stream_paused and not mixer.is_processing())
	mixer.music("run")
	assert(before.playing and not before.stream_paused)
	assert(before.stream == previous and mixer._index == order)
	mixer.configure(false, true)
	mixer._process(2.0)
	assert(before.stream_paused and not mixer.is_processing())
	mixer.configure(true, true)
	assert(before.playing and not before.stream_paused and mixer._index == order)
	mixer.configure(false, true)
	mixer.music("boss")
	assert(not before.stream and mixer._index == order)
	mixer.configure(true, true)
	mixer._process(.4)
	assert(mixer._players[mixer._active].playing)
	assert(mixer._index.boss == (order.boss + 1) % 3)
	mixer.music("pause")
	mixer.music("menu")
	mixer._process(.4)
	assert(mixer._players[mixer._active].playing and not mixer._players[mixer._active].stream_paused)
	mixer.music("off")
	mixer._process(.4)
	for player in mixer._players:
		assert(not player.stream and not player.playing)
	assert(not mixer.is_processing())


func _check_powers(mixer: Audio) -> void:
	assert(mixer.POWER_SOUNDS.size() == 54 and mixer._channels.size() == 4)
	var samples := {}
	for id in mixer.POWER_SOUNDS.size():
		var key: String = POWER_IDS[id]
		var stream := mixer.POWER_SOUNDS[id]
		assert(stream.resource_path == "res://audio/%s.wav" % key)
		assert(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED)
		assert(not stream.stereo and stream.mix_rate == 24000)
		assert(stream.get_length() >= .15 and stream.get_length() <= .45)
		var digest := hash(stream.data)
		assert(not samples.has(digest))
		samples[digest] = true
		mixer._next.clear()
		var channel := mixer._channel
		mixer.power(id)
		var voice := mixer._channels[channel]
		assert(voice.playing and voice.stream == stream)
		assert(voice.volume_db >= -15 and voice.volume_db <= -12)
		assert(mixer._next.keys() == [key])
		mixer.power(id)
		assert(mixer._channel == (channel + 1) % mixer.POWER_CHANNELS)
	mixer.power(-1)
	assert(mixer._voices.pickup.playing)
	mixer.configure(true, false)
	for channel in mixer._channels:
		assert(not channel.playing)


func _check_contact_cues(mixer: Audio) -> void:
	# The quiet paper stutter can repeat at the half-second firing interval.
	# Shield breaks have a separate, stronger transient than shield pickups.
	assert(mixer.COOLDOWN_MS.volley >= 109 and mixer.COOLDOWN_MS.volley < 500)
	assert(mixer.COOLDOWN_MS.shell_pop >= 316)
	assert(mixer.LEVELS_DB.volley < mixer.LEVELS_DB.pop)
	assert(mixer.LEVELS_DB.shell_pop > mixer.LEVELS_DB.guard)
	assert(mixer.EFFECTS.shell_pop != mixer.POWER_SOUNDS[33])
	for key in ["volley", "shell_pop", "graze"]:
		var voice: AudioStreamPlayer = mixer._voices[key]
		mixer.sfx(key)
		assert(voice.playing)
		voice.stop()
		mixer.sfx(key)
		assert(not voice.playing)
	var pop: AudioStreamPlayer = mixer._voices.pop
	var last := 0.0
	for chain in [1, 2, 5, 11, 24, 32]:
		mixer._next.erase("pop")
		mixer.sfx("pop", chain)
		assert(pop.playing and pop.pitch_scale > last and pop.pitch_scale <= 1.5)
		last = pop.pitch_scale
		pop.stop()
	mixer._next.erase("pop")
	mixer.sfx("pop", 10000)
	assert(pop.pitch_scale == last)
	mixer._next.erase("pop")
	mixer.sfx("pop")
	assert(pop.pitch_scale == 1.0)
	pop.stop()

	var warning: AudioStreamPlayer = mixer._voices.expire
	var tap: AudioStreamPlayer = mixer._voices.tap
	assert(warning.stream == tap.stream and warning != tap)
	mixer.sfx("expire")
	assert(warning.playing and warning.pitch_scale > 1.0)
	warning.stop()
	mixer.sfx("expire")
	assert(not warning.playing)
	mixer.sfx("tap")
	assert(tap.playing and tap.pitch_scale == 1.0)
	tap.stop()


# Optional real-time test for the Godot mixer. The regular suite also runs
# with fixed FPS, which can advance scene time faster than the audio device.
func _check_audio_clock(mixer: Audio) -> void:
	mixer.music("menu")
	await create_timer(.15).timeout
	var player := mixer._players[mixer._active]
	var length := player.stream.get_length()
	var idx: int = mixer._index.menu
	assert(player.get_playback_position() > 0.0)
	player.seek(length - .24)
	await create_timer(.5).timeout
	assert(mixer._wraps == 1 and player.get_playback_position() < 1.0)
	mixer.music("pause")
	await create_timer(.12).timeout
	var held := player.get_playback_position()
	await create_timer(.12).timeout
	assert(absf(player.get_playback_position() - held) < .001)
	mixer.music("menu")
	await create_timer(.15).timeout
	assert(player.get_playback_position() > held)
	player.seek(length - .48)
	await create_timer(.7).timeout
	assert(mixer._index.menu == (idx + 1) % mixer.TRACKS.menu.size())
	assert(not player.stream)
	print("Audio clock: native wrap, pause at %.3f s, resume and handoff passed." % held)
