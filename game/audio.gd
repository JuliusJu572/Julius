extends Node
## Loop public-domain score adaptations and mix short effects.

const TRACKS := {
	"menu": preload("res://audio/menu.wav"),
	"run": preload("res://audio/run.wav"),
	"boss": preload("res://audio/boss.wav"),
}
const EFFECTS := {
	"tap": preload("res://audio/tap.wav"),
	"expire": preload("res://audio/tap.wav"),
	"pop": preload("res://audio/pop.wav"),
	"pickup": preload("res://audio/pickup.wav"),
	"graze": preload("res://audio/graze.wav"),
	"hit": preload("res://audio/hit.wav"),
	"die": preload("res://audio/die.wav"),
	"clear": preload("res://audio/clear.wav"),
	"choose": preload("res://audio/choose.wav"),
	"record": preload("res://audio/record.wav"),
	"splash": preload("res://audio/splash.wav"),
	"roller": preload("res://audio/roller.wav"),
	"foil": preload("res://audio/foil.wav"),
	"ray": preload("res://audio/ray.wav"),
	"warp": preload("res://audio/warp.wav"),
}
# Arena.ITEMS ids. Each pickup owns one cue, even when it clears many dots.
const POWER_SOUNDS := {
	0: "splash", 1: "ray", 4: "roller", 24: "foil", 26: "ray", 27: "warp",
}
const LEVELS_DB := {
	"expire": -10.5,
	"tap": -12.0, "pop": -13.0, "pickup": -8.0, "graze": -10.5,
	"hit": -6.0, "die": -4.5, "clear": -6.0, "choose": -7.0, "record": -5.5,
	"splash": -12.0, "roller": -15.0, "foil": -13.0, "ray": -14.0, "warp": -13.0,
}
# Stay below the 60 ms arena pop gate to allow for uneven frame delivery.
# A single near miss gets one accent, even in a tightly packed swarm.
const COOLDOWN_MS := {
	"expire": 330,
	"pop": 48, "graze": 480, "hit": 100, "pickup": 87,
	"die": 350, "clear": 300, "record": 350, "tap": 32, "choose": 60,
	"splash": 135, "roller": 240, "foil": 165, "ray": 160, "warp": 180,
}
const MUSIC_GAIN := 0.225
const CROSSFADE := 0.3

var _music_on := true
var _sfx_on := true
var _mode := "off"
var _players := {}
var _voices := {}
var _next := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in TRACKS:
		var clip: AudioStreamWAV = TRACKS[key]
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_begin = 0
		clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
		var player := _new_player(clip)
		player.volume_db = -80.0
		_players[key] = player
	for key in EFFECTS:
		var voice := _new_player(EFFECTS[key])
		voice.max_polyphony = 2
		voice.volume_db = LEVELS_DB[key]
		_voices[key] = voice
	# Separate voice so a warning never changes the sound of a UI tap.
	_voices.expire.pitch_scale = 1.36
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
	_sync()


func music(mode: String) -> void:
	if mode == _mode:
		return
	_mode = mode if TRACKS.has(mode) else "off"
	_sync()


func _sync() -> void:
	if not is_inside_tree():
		return
	if _music_on and _players.has(_mode):
		var player: AudioStreamPlayer = _players[_mode]
		if not player.playing:
			player.play()
	set_process(true)


func _process(dt: float) -> void:
	var moving := false
	for key in _players:
		var player: AudioStreamPlayer = _players[key]
		if not player.playing:
			continue
		var target := MUSIC_GAIN if _music_on and key == _mode else 0.0
		var gain := move_toward(db_to_linear(player.volume_db), target, dt * MUSIC_GAIN / CROSSFADE)
		player.volume_db = linear_to_db(maxf(0.0001, gain))
		if gain <= 0.0:
			player.stop()
		elif not is_equal_approx(gain, target):
			moving = true
	set_process(moving)


func power(id: int) -> void:
	sfx(POWER_SOUNDS.get(id, "pickup"))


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
