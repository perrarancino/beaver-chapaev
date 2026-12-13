extends AudioStreamPlayer

const CheckerSettings := preload("res://checker_settings.gd")

# The two short cues live in the pack. Web exports fetch the four loops on demand.
const VICTORY := preload("res://assets/music/victory.ogg")
const DEFEAT := preload("res://assets/music/defeat.ogg")
const LOOP_DIR := "res://assets/music/loops/"
const GAIN := 0.22
const CROSSFADE := 1.25

var _players: Dictionary[String, AudioStreamPlayer] = {}
var _pending: Dictionary[String, HTTPRequest] = {}
var _wanted := ""
var _fade: Tween
var _result_fade: Tween


func _ready() -> void:
	CheckerSettings.ensure_audio_buses()
	bus = &"Music"
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	finished.connect(_result_finished)


func menu() -> void:
	_select("shuler")


func stage(step: int, boss_step: int, elite := false) -> void:
	if playing:
		if _result_fade:
			_result_fade.kill()
		_result_fade = create_tween().set_ignore_time_scale(true)
		_result_fade.tween_property(self, "volume_linear", 0.0, 0.38)
		_result_fade.tween_callback(stop)
	_select("iron" if elite else ("pogonya" if step >= boss_step - 2 else "zastava"))


func result(won: bool) -> void:
	if _result_fade:
		_result_fade.kill()
	_wanted = ""
	_crossfade("", 0.32)
	stream = VICTORY if won else DEFEAT
	volume_linear = 0.28
	play()
	if won:
		menu()


func _result_finished() -> void:
	if _players.has(_wanted):
		_crossfade(_wanted, 0.65)


func _select(cue: String) -> void:
	if cue == _wanted and (_pending.has(cue) or _players.has(cue)):
		return
	_wanted = cue
	if _players.has(cue):
		_crossfade(cue, CROSSFADE)
		return
	if _pending.has(cue):
		return
	var path := LOOP_DIR + cue + ".ogg"
	if ResourceLoader.exists(path):
		_register(cue, load(path) as AudioStreamOggVorbis)
	elif OS.has_feature("web"):
		_fetch(cue, path.trim_prefix("res://"))


func _fetch(cue: String, relative_path: String) -> void:
	var request := HTTPRequest.new()
	add_child(request)
	_pending[cue] = request
	request.timeout = 15.0
	request.request_completed.connect(func(status: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray):
		request.queue_free()
		_pending.erase(cue)
		if status == HTTPRequest.RESULT_SUCCESS and code == 200:
			_register(cue, AudioStreamOggVorbis.load_from_buffer(bytes))
		else:
			push_warning("Could not fetch soundtrack: " + relative_path)
	)
	var url: JavaScriptObject = JavaScriptBridge.create_object("URL", relative_path, JavaScriptBridge.get_interface("document").baseURI)
	if request.request(url.href) != OK:
		_pending.erase(cue)
		request.queue_free()
		push_warning("Could not request soundtrack: " + relative_path)


func _register(cue: String, audio: AudioStreamOggVorbis) -> void:
	if audio == null:
		push_warning("Could not decode soundtrack: " + cue)
		return
	audio.loop = true
	var player := AudioStreamPlayer.new()
	player.bus = &"Music"
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.stream = audio
	player.volume_linear = 0.0
	add_child(player)
	_players[cue] = player
	# A late download may be cached, but must never change the current scene's music.
	if cue == _wanted:
		_crossfade(cue, CROSSFADE)


func _crossfade(cue: String, duration: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween().set_ignore_time_scale(true).set_parallel()
	var has_audio := false
	for key in _players:
		var player := _players[key]
		var active := key == cue
		if active and not player.playing:
			player.play()
		if not player.playing:
			continue
		has_audio = true
		var seconds := 0.32 if playing and not active else duration
		var target := GAIN * (0.16 if playing and cue == "shuler" else 1.0) if active else 0.0
		# Interpolate power from the current gain, including interrupted transitions.
		_fade.tween_method(_set_power.bind(player), player.volume_linear ** 2, target ** 2, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if not active:
			_fade.tween_callback(player.stop).set_delay(seconds)
	if not has_audio:
		_fade.kill()


func _set_power(power: float, player: AudioStreamPlayer) -> void:
	player.volume_linear = sqrt(maxf(0.0, power))
