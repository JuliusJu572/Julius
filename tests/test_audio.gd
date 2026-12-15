extends SceneTree

const Audio := preload("res://game/audio.gd")
const SOURCE_BEATS := {"menu": 24, "run": 64, "boss": 64}
const TEMPO := {"menu": 76, "run": 118, "boss": 150}


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var mixer := Audio.new()
	mixer.music("menu")
	root.add_child(mixer)
	await process_frame
	assert(mixer._players.size() == 3)
	assert(mixer._voices.size() == 15)
	for key in mixer.TRACKS:
		var stream: AudioStreamWAV = mixer.TRACKS[key]
		assert(stream.stereo and stream.mix_rate == 32000)
		var beats: int = SOURCE_BEATS[key]
		var expected: float = beats * 60.0 / float(TEMPO[key])
		assert(absf(stream.get_length() - expected) <= 1.0 / stream.mix_rate)
		assert(stream.loop_begin == 0)
		assert(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
		assert(stream.loop_end == roundi(stream.get_length() * stream.mix_rate))
		mixer.music(key)
		mixer._process(0.4)
		for name in mixer._players:
			assert(mixer._players[name].playing == (key == name))
	for key in mixer.EFFECTS:
		var stream: AudioStreamWAV = mixer.EFFECTS[key]
		assert(stream.get_length() > .03 and stream.get_length() < 1.0)
		assert(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED)
		assert(not stream.stereo and stream.mix_rate == 24000)
		mixer.sfx(key)
		assert(mixer._voices[key].playing)
	# Ink contacts fit between rapid clears. Keep the near miss at a
	# fixed speed so its short release always lands inside the bubble.
	var lengths := {"pop": 76, "pickup": 172, "graze": 180}
	for key in lengths:
		var cue: AudioStreamWAV = mixer.EFFECTS[key]
		var duration_ms: int = roundi(cue.get_length() * 1000.0)
		assert(duration_ms == lengths[key])
	assert(mixer.COOLDOWN_MS.pop < 60)
	assert(mixer.COOLDOWN_MS.graze >= 360 and mixer.COOLDOWN_MS.graze < 600)
	assert(mixer._voices.graze.pitch_scale == 1.0)
	assert(mixer.LEVELS_DB.pop < mixer.LEVELS_DB.graze and mixer.LEVELS_DB.graze < mixer.LEVELS_DB.pickup)
	mixer.configure(false, false)
	mixer._process(.4)
	assert(not mixer._players.boss.playing)
	for key in mixer.EFFECTS:
		assert(not mixer._voices[key].playing)
	mixer._next.clear()
	mixer.power(24)
	mixer.power(12)
	mixer.sfx("expire")
	mixer.sfx("pop", 20)
	assert(mixer._next.is_empty())
	assert(not mixer._voices.foil.playing and not mixer._voices.pickup.playing)

	# A new power replaces the generic cue. Both prism and cross use the air jet.
	mixer.configure(false, true)
	_check_contact_cues(mixer)
	var cases := {0: "splash", 4: "roller", 24: "foil", 1: "ray", 26: "ray", 27: "warp", 12: "pickup"}
	for id in cases:
		mixer._next.clear()
		mixer.power(id)
		assert(mixer._next.keys() == [cases[id]])
		for key in mixer.EFFECTS:
			assert(mixer._voices[key].playing == (key == cases[id]))
		var cue: AudioStreamPlayer = mixer._voices[cases[id]]
		if cases[id] != "pickup":
			assert(cue.volume_db <= -12.0 and cue.stream.get_length() <= .45)
		cue.stop()
		mixer.power(id)
		assert(not cue.playing)
	mixer.music("run")
	assert(not mixer._players.run.playing)
	mixer.configure(true, true)
	assert(mixer._players.run.playing)
	mixer.music("off")
	mixer._process(.4)
	assert(not mixer._players.run.playing)
	mixer.queue_free()
	# Let the audio thread retire the stopped one-shots before the tree exits.
	await create_timer(0.2).timeout
	print("Audio: three looping excerpts, 15 cues, chain, expiry, skill routing, cooldowns, toggles, crossfades passed.")
	quit()


func _check_contact_cues(mixer: Audio) -> void:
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
