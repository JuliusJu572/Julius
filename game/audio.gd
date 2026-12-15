extends Node
## The main scene loader resolves the first menu loop and every short cue
## in the background. Other loops load on demand in the two playback slots.
const FIRST_MENU := preload("res://audio/menu.wav")
const TRACKS = preload("res://game/playlist.gd").TRACKS
const EFFECTS := {
	"tap": preload("res://audio/tap.wav"),
	"expire": preload("res://audio/tap.wav"),
	"pop": preload("res://audio/pop.wav"),
	"pickup": preload("res://audio/pickup.wav"),
	"volley": preload("res://audio/volley.wav"),
	"shell_pop": preload("res://audio/shell_pop.wav"),
	"graze": preload("res://audio/graze.wav"),
	"hit": preload("res://audio/hit.wav"),
	"die": preload("res://audio/die.wav"),
	"clear": preload("res://audio/clear.wav"),
	"choose": preload("res://audio/choose.wav"),
	"record": preload("res://audio/record.wav"),
}
# Arena.ITEMS order, one gesture per pickup. All 54 mono sounds together
# occupy less space than one long stereo loop.
const POWER_SOUNDS: Array[AudioStreamWAV] = [
	preload("res://audio/splash.wav"), preload("res://audio/ray.wav"),
	preload("res://audio/arc.wav"), preload("res://audio/orbit.wav"),
	preload("res://audio/roller.wav"), preload("res://audio/spark.wav"),
	preload("res://audio/ember.wav"), preload("res://audio/lamp.wav"),
	preload("res://audio/shadow.wav"), preload("res://audio/frost.wav"),
	preload("res://audio/thread.wav"), preload("res://audio/seal.wav"),
	preload("res://audio/guard.wav"), preload("res://audio/web.wav"),
	preload("res://audio/spin.wav"), preload("res://audio/lure.wav"),
	preload("res://audio/gust.wav"), preload("res://audio/unroll.wav"),
	preload("res://audio/sink.wav"), preload("res://audio/chomp.wav"),
	preload("res://audio/rewind.wav"), preload("res://audio/copy.wav"),
	preload("res://audio/magnet.wav"), preload("res://audio/shell.wav"),
	preload("res://audio/foil.wav"), preload("res://audio/mirror.wav"),
	preload("res://audio/prism.wav"), preload("res://audio/warp.wav"),
	preload("res://audio/focus.wav"), preload("res://audio/bounce.wav"),
	preload("res://audio/tide.wav"), preload("res://audio/surge.wav"),
	preload("res://audio/coins.wav"), preload("res://audio/sensor.wav"),
	preload("res://audio/fork.wav"), preload("res://audio/fan.wav"),
	preload("res://audio/return.wav"), preload("res://audio/pipette.wav"),
	preload("res://audio/zip.wav"), preload("res://audio/eraser.wav"),
	preload("res://audio/bloom.wav"), preload("res://audio/storm.wav"),
	preload("res://audio/bubbles.wav"), preload("res://audio/shutter.wav"),
	preload("res://audio/helix.wav"), preload("res://audio/pin.wav"),
	preload("res://audio/hinge.wav"), preload("res://audio/comet.wav"),
	preload("res://audio/train.wav"), preload("res://audio/snowball.wav"),
	preload("res://audio/sandwich.wav"), preload("res://audio/butterfly.wav"),
	preload("res://audio/relay.wav"), preload("res://audio/crown.wav"),
]
const POWER_CHANNELS := 4
const LEVELS_DB := {
	"expire": -10.5,
	"tap": -12.0, "pop": -13.0, "pickup": -8.0, "graze": -12.0,
	"volley": -15.5, "shell_pop": -10.5, "pipette": -14.0, "pin": -12.0, "comet": -14.0,
	"hit": -6.0, "die": -4.5, "clear": -6.0, "choose": -7.0, "record": -5.5,
	"splash": -12.0, "roller": -15.0, "foil": -13.0, "ray": -14.0, "warp": -13.0,
	"orbit": -15.0, "gust": -14.5, "eraser": -13.0, "guard": -12.0,
	"return": -14.0, "chomp": -14.0, "surge": -14.0, "ember": -14.0,
}
# Stay below the 60 ms arena pop gate to allow for uneven frame delivery.
const COOLDOWN_MS := {
	"expire": 330, "volley": 125, "shell_pop": 320,
	"pop": 48, "graze": 480, "hit": 100, "pickup": 87,
	"die": 350, "clear": 300, "record": 350, "tap": 32, "choose": 60,
}
const MUSIC_GAIN := 0.225
const CROSSFADE := 0.3

var _music_on := true
var _sfx_on := true
var _paused := false
var _mode := "off"
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _index := {}
var _previous_position := 0.0
var _wraps := 0
var _voices := {}
var _channels: Array[AudioStreamPlayer] = []
var _channel := 0
var _next := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		_players.append(_new_player(null))
	for key in EFFECTS:
		var voice := _new_player(EFFECTS[key])
		voice.max_polyphony = 2
		voice.volume_db = LEVELS_DB[key]
		_voices[key] = voice
	# A warning never changes the sound of a UI tap.
	_voices.expire.pitch_scale = 1.36
	for i in POWER_CHANNELS:
		_channels.append(_new_player(null))
	_sync()


func _new_player(clip: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = clip
	add_child(player)
	return player


func configure(music_on: bool, sfx_on: bool) -> void:
	_music_on = music_on
	_sfx_on = sfx_on
	if not _sfx_on:
		for voice: AudioStreamPlayer in _voices.values():
			voice.stop()
		for channel in _channels:
			channel.stop()
		_next.clear()
	_sync()


func music(mode: String) -> void:
	if mode == "pause":
		_paused = true
		_sync()
		return
	var requested := mode if TRACKS.has(mode) else "off"
	if requested == _mode and not _paused:
		return
	if requested != _mode:
		# Keep the previous loop for a crossfade only if it was audible.
		if _paused or not _music_on:
			for player in _players:
				_retire(player)
		_mode = requested
		if _mode != "off" and _music_on and not _players.is_empty():
			_advance()
	_paused = false
	_sync()


func _sync() -> void:
	if _players.is_empty():
		return
	var hold := _paused or not _music_on
	for player in _players:
		if player.stream:
			player.stream_paused = hold
	if not hold and _mode != "off" and not _players[_active].stream:
		_advance()
	set_process(not hold and (_mode != "off" or _players[0].stream or _players[1].stream))


func _retire(player: AudioStreamPlayer) -> void:
	player.stop()
	player.stream = null


func _advance() -> void:
	var list: Array = TRACKS[_mode]
	var idx := (int(_index.get(_mode, -1)) + 1) % list.size()
	_index[_mode] = idx
	# Recycle the quieter channel if interrupted during a crossfade.
	if _players[_active].volume_db < _players[1 - _active].volume_db and _players[1 - _active].stream:
		_active = 1 - _active
	_active = 1 - _active
	var player := _players[_active]
	_retire(player)
	var clip: AudioStreamWAV = FIRST_MENU if list[idx] == "menu" else load("res://audio/%s.wav" % list[idx])
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_begin = 0
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	player.stream = clip
	player.volume_db = -80.0
	player.play()
	_previous_position = 0.0
	_wraps = 0


func _process(dt: float) -> void:
	if _paused or not _music_on:
		return
	if _mode != "off":
		var current := _players[_active]
		_follow_position(current.get_playback_position(), current.stream.get_length())
	var live := false
	for i in _players.size():
		var player := _players[i]
		if not player.stream:
			continue
		var target := MUSIC_GAIN if _mode != "off" and i == _active else 0.0
		var gain := move_toward(db_to_linear(player.volume_db), target, dt * MUSIC_GAIN / CROSSFADE)
		player.volume_db = linear_to_db(maxf(.0001, gain))
		if gain <= 0.0:
			_retire(player)
		else:
			live = true
	set_process(live)


func _follow_position(position: float, length: float) -> void:
	# Play twice, with one native gapless wrap. The audio clock is not
	# affected by frame skips, menus, or a slow-motion gameplay effect.
	if position < _previous_position - .5:
		_wraps += 1
	_previous_position = position
	if _wraps >= 2 or (_wraps == 1 and position >= length - CROSSFADE):
		_advance()


func power(id: int) -> void:
	if not _sfx_on:
		return
	if id < 0 or id >= POWER_SOUNDS.size() or _channels.is_empty():
		sfx("pickup")
		return
	var clip := POWER_SOUNDS[id]
	var event := clip.resource_path.get_file().get_basename()
	var now := Time.get_ticks_msec()
	if now < int(_next.get(event, 0)):
		return
	_next[event] = now + clampi(roundi(clip.get_length() * 540), 100, 240)
	var player := _channels[_channel]
	_channel = (_channel + 1) % POWER_CHANNELS
	player.stream = clip
	player.volume_db = LEVELS_DB.get(event, -13.0)
	player.play()


func sfx(event: String, chain: int = 1) -> void:
	if not _sfx_on or not _voices.has(event):
		return
	var now := Time.get_ticks_msec()
	if now < int(_next.get(event, 0)):
		return
	_next[event] = now + int(COOLDOWN_MS[event])
	var player: AudioStreamPlayer = _voices[event]
	if event == "pop":
		# Follow actual kills, including those coalesced into a single pop.
		# Taper the rise so dense swarms reach a stable, bounded timbre.
		var progress := clampf((float(chain) - 1.0) / 31.0, 0.0, 1.0)
		player.pitch_scale = 1.0 + .5 * progress * (2.0 - progress)
	player.play()
