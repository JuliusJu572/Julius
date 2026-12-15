extends SceneTree

const Audio := preload("res://game/audio.gd")


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var mixer := Audio.new()
	mixer.music("menu")
	root.add_child(mixer)
	await process_frame
	assert(mixer._players.size() == 3)
	assert(mixer._voices.size() == 9)
	for key in mixer.TRACKS:
		var stream: AudioStreamWAV = mixer.TRACKS[key]
		assert(stream.get_length() > 12.0)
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
		mixer.sfx(key)
		assert(mixer._voices[key].playing)
	mixer.configure(false, false)
	mixer._process(.4)
	assert(not mixer._players.boss.playing)
	for key in mixer.EFFECTS:
		assert(not mixer._voices[key].playing)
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
	print("Audio: three looping excerpts, nine effects, toggles, crossfades passed.")
	quit()
