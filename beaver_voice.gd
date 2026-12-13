extends AudioStreamPlayer

signal subtitle_changed(text: String)

# Each clip stores its normalized loudness as digits sampled at 40 Hz.
const ENVELOPE_FPS := 40.0
const VOICE_ROOT := "res://assets/beaver/voice/"
const CheckerSettings := preload("res://checker_settings.gd")
const INTRO_LINE := "Дружок, пизда тебе щас будет, если не выиграешь всех бобров!"
# Geralt conversion model by Meronix:
# https://huggingface.co/Meronix/RVC/blob/694d5de5bccfd3bdd0ded4ddbc0cf89238b3e97d/Geralt.zip
# Chef voice synthesized with Piper Denis (CC0 dataset), with pitch and timing adjusted.
# https://huggingface.co/rhasspy/piper-voices/tree/main/ru/ru_RU/denis/medium
const VOICES := [
	{
		&"intro": [],
		&"nose": [
			[
				"Ай-яй! Ну что ты за нос хватаешься? Больно же!",
				preload("res://assets/beaver/voice/red/nose_1.ogg"),
				"16988555565643210000000000000000122110003551108996259998999996431059861004669664111211110100000000000000000011126899765433554311110000",
			],
			[
				"Эй, пусти меня! У меня нос очень нежный!",
				preload("res://assets/beaver/voice/red/nose_2.ogg"),
				"24677667776100005962121001289944499886543321000000025765777797999987222121146751353499777879997662110001000",
			],
			[
				"Ой, ха-ха! Хорош нос крутить, я ж тебе не радио!",
				preload("res://assets/beaver/voice/red/nose_3.ogg"),
				"399888644300000000001898111399521000000000000000000000000000299875999923415999962111234671012543101556231002887899999697676553256432200",
			],
		],
		&"aim": [
			[
				"Так-так-так… Пузико втянул, прицелился… Погнали!",
				preload("res://assets/beaver/voice/red/aim_1.ogg"),
				"1553010006971110000487776655566776777766530000000000000000000000000057899984268210166211012348886667998889898776641000000000025456300012221367999976767765551122221578773000000000000000000099963566999999999864210000",
			],
			[
				"Щас как бахну! Только без обид, ладно?",
				preload("res://assets/beaver/voice/red/aim_2.ogg"),
				"01115879961100025532542111111101889988754100034434222111000000000000000069799711676542000000117976597755433220000000001569999569542100",
			],
			[
				"Ой-ой, посмотри, как удобно стоит! Полетела, родная!",
				preload("res://assets/beaver/voice/red/aim_3.ogg"),
				"022233445434564443232445432222100000000000024431100335674100224993102863007998632999995589996110007999998764641000000000000000000000000001676678666798886110000011266867668983555312334332222211100",
			],
			[
				"Дай-ка лапкой приложусь… Эх, красота будет!",
				preload("res://assets/beaver/voice/red/aim_4.ogg"),
				"2321356655100013444443333333333333443333334455567776420001441002256566656652111113666889994111111111222111000000000000000000000000000123455678831110001244411211441000000499999999211499999988976998520000000",
			],
		],
		&"own_lost": [
			[
				"Ой, вот незадача! Укатилась, родимая. Ну ничего, ещё есть.",
				preload("res://assets/beaver/voice/red/own_lost_1.ogg"),
				"247997663100000000000000000004899218999339996216897563121112210000000000000000000487117992100111146545445541111313432101135444433333333221000000000000000000398998962100223113221111114953455547987444211100110000",
			],
			[
				"Ха! Красиво ты её снёс, красавчик! Аж обидно чутка.",
				preload("res://assets/beaver/voice/red/own_lost_2.ogg"),
				"00004667578554555676543443221100001359999332112599755796100978999999841211373442111100000000124996100111113775431000111000000000000000000148522269873220299853124421011121000000221111",
			],
			[
				"Эх, ну ёлки-палки, хорошая была шашечка.",
				preload("res://assets/beaver/voice/red/own_lost_3.ogg"),
				"23420003464411099999941029711000037655431000132100114544574222221679321599999961122211146433311102210110001111000",
			],
		],
		&"rival_lost": [
			[
				"Опа-на! Вот это плюха! Лови под столом, дружище! Ха-ха!",
				preload("res://assets/beaver/voice/red/rival_lost_1.ogg"),
				"373000000000389887777533344444444444333321101235552000006795000794100006999978644444211045555220000000000000000024566886799510056511100048985457999985552484886311247852112114421100000000299931106997110000",
			],
			[
				"Бам! Минус одна! Ха-ха!",
				preload("res://assets/beaver/voice/red/rival_lost_2.ogg"),
				"1229998862210000000000000000000000134489989989322155441244575321100000000000000003577621001366321100",
			],
			[
				"Ого! Да я сегодня в ударе!",
				preload("res://assets/beaver/voice/red/rival_lost_3.ogg"),
				"01479999732389999865543110000000000476756863111554455688778996478984457656542100",
			],
			[
				"Была шашка — и вот её уже нет. Хм!",
				preload("res://assets/beaver/voice/red/rival_lost_4.ogg"),
				"11222222223455989851124765799974732100158999999951000133344223553431033335654566789843445433446744210000000000199831100",
			],
		],
		&"win": [
			[
				"Вот это заруба! Но сильнее сегодня оказался я!",
				preload("res://assets/beaver/voice/red/win_1.ogg"),
				"223864100000599999159999647978983477666642254321000000000000000255641111299877656554444453111143334544785872136986557766621113556865696544344320",
			],
			[
				"Ура, я победил! Не расстраивайся, в следующий раз повезёт сильнее!",
				preload("res://assets/beaver/voice/red/win_2.ogg"),
				"35644554443336999999896677788995556992000266522999314999999997774110000000000000000000000003578877479861111000011568655322222233100100000000000000025345752104511112444232222221000000034322233232244220111232221222243221110",
			],
		],
		&"lose": [
			[
				"Вот такие дела… Проиграл я, получается.",
				preload("res://assets/beaver/voice/red/lose_1.ogg"),
				"46100000399610011899667971129999889669877677777776556666531000000000000124556798359799987888899658766642110000023434454112111023322221111000111000111110",
			],
			[
				"Эх, продул… Ну ты даёшь, хорошо играешь!",
				preload("res://assets/beaver/voice/red/lose_2.ogg"),
				"00232111000000000000000000000449999754210199664542111000000000000000000000014465410002121017667799531259999987643211110000000000079899533233356778866663124469955311113110",
			],
		],
		&"draw": [
			[
				"Ха, ничья! Ещё партейку?",
				preload("res://assets/beaver/voice/red/draw_1.ogg"),
				"0014467541000002349721122149989966421000000000000000000000012122216763000998410019965310002210",
			],
			[
				"Дружеская ничья… Видимо.",
				preload("res://assets/beaver/voice/red/draw_2.ogg"),
				"11437983125311110124233210000123312331479998631000000000000000000000000000000000000000000000000000000003799998415543345754211000",
			],
		],
	},
	{
		&"intro": [
			[
				INTRO_LINE,
				preload("res://assets/beaver/voice/geralt/intro_1.ogg"),
				"00001346667754457663102110000000000015754323785334546665556456543333345433321010000000004689854338999999989999864567777645445543443222257544555544211110000000000",
			],
		],
		&"nose": [
			[
				"Руки прочь от носа.",
				preload("res://assets/beaver/voice/geralt/nose_1.ogg"),
				"355799841125973003789998234458720014565543222222432110000000",
			],
			[
				"Ай. Пусти, сука.",
				preload("res://assets/beaver/voice/geralt/nose_2.ogg"),
				"17999989874320000000002698656531035468853433443486421113432110000000",
			],
		],
		&"aim": [
			[
				"Хм. Дерево против дерева.",
				preload("res://assets/beaver/voice/geralt/aim_1.ogg"),
				"00011339997410000000000024347997997897214688874245544445677846765665310000000",
			],
			[
				"Ну, сука. Посмотрим.",
				preload("res://assets/beaver/voice/geralt/aim_2.ogg"),
				"000036799996566469974133653210000000000000189755249776445354333221000000",
			],
			[
				"Угол хреновый. Сойдёт.",
				preload("res://assets/beaver/voice/geralt/aim_3.ogg"),
				"00004996599973333599989987765544321000000000001456599975467765311100000000",
			],
		],
		&"own_lost": [
			[
				"Блядь. Прощай, шашка.",
				preload("res://assets/beaver/voice/geralt/own_lost_1.ogg"),
				"0001555668998422210000000000000279987678548866654554379997551001222100000000",
			],
			[
				"Хм. Пол сожрал мою шашку.",
				preload("res://assets/beaver/voice/geralt/own_lost_2.ogg"),
				"000012289952100000000000478654449976669987788888664465499865620122322100000000",
			],
			[
				"Сука. Хорошая была шашка.",
				preload("res://assets/beaver/voice/geralt/own_lost_3.ogg"),
				"00002456699973345632100000000000013599999857759877677766765665498865640123321100000000",
			],
		],
		&"rival_lost": [
			[
				"Минус одна. Привет, пол.",
				preload("res://assets/beaver/voice/geralt/rival_lost_1.ogg"),
				"000046799997764436743335554431100000000000004677558999311000167766432100000000",
			],
			[
				"Гори в аду. Под столом.",
				preload("res://assets/beaver/voice/geralt/rival_lost_2.ogg"),
				"0000345999799975689554566543100000000000000159647511699877777554421000000",
			],
			[
				"Улетела. Скатертью, блядь, дорога.",
				preload("res://assets/beaver/voice/geralt/rival_lost_3.ogg"),
				"0001799899742576998765764210000000000100499952685424467765567987432014477868886544543200000000",
			],
		],
		&"win": [
			[
				"Работа сделана. Где, блядь, монеты?",
				preload("res://assets/beaver/voice/geralt/win_1.ogg"),
				"00000659965467642477643246765445555433200000000000000245435799975556599884323676766789973134332100000000",
			],
		],
		&"lose": [
			[
				"Да ну нахуй. Плотину чинить пора.",
				preload("res://assets/beaver/voice/geralt/lose_1.ogg"),
				"000023489999988788998899842214644210000000000000015875313389899952563777665321015887787642100000000",
			],
		],
		&"draw": [
			[
				"Ничья. Дерьмо случается.",
				preload("res://assets/beaver/voice/geralt/draw_1.ogg"),
				"0000688985377538986421000000000000023489789999842368844857988665323442222100000000",
			],
		],
	},
	{
		&"intro": [
			[
				"Я шеф Бобёр! Сегодня в меню шашки. Твои подам с хрустящей корочкой!",
				preload("res://assets/beaver/voice/chef/intro_1.ogg"),
				"0000026999755688668998655899974211000000000000026887899877888876678877887644489985432224532100000000000000258999854499645898765432227764346886545874358999878543321243210000000000000000",
			],
		],
		&"nose": [
			[
				"Ай! За нос не хватать!",
				preload("res://assets/beaver/voice/chef/nose_1.ogg"),
				"0468998532100000000000000169755774212333116999311685211100000000",
			],
			[
				"Нос шефа не трогать!",
				preload("res://assets/beaver/voice/chef/nose_2.ogg"),
				"037994326752168653564227899535521100000000",
			],
		],
		&"aim": [
			[
				"Так, щепотку соли… и щёлк!",
				preload("res://assets/beaver/voice/chef/aim_1.ogg"),
				"0000004999755321022496448985324775448999888997433258886432210000000000000",
			],
			[
				"Шашечку — на сковородочку!",
				preload("res://assets/beaver/voice/chef/aim_2.ogg"),
				"000001489975676442358766896427889999899856874221256532000000000000000",
			],
			[
				"Сейчас будет фирменный шлепок!",
				preload("res://assets/beaver/voice/chef/aim_3.ogg"),
				"000001487569997556899768953215899887788877764246854437874322100000000000000",
			],
		],
		&"own_lost": [
			[
				"Ай! Это же моя котлетка!",
				preload("res://assets/beaver/voice/chef/own_lost_1.ogg"),
				"0000025899987422100000000000047754698667866899999964358874347887432246421100000000000000",
			],
			[
				"Кто пустил тебя на кухню?!",
				preload("res://assets/beaver/voice/chef/own_lost_2.ogg"),
				"00000049976436875434998643675579977895336885322455421000000000000000",
			],
			[
				"Она ещё сырая была!",
				preload("res://assets/beaver/voice/chef/own_lost_3.ogg"),
				"000000257777899878865568643488889999996456886789864211000000000000000",
			],
		],
		&"rival_lost": [
			[
				"На раздачу! Одна шашка готова!",
				preload("res://assets/beaver/voice/chef/rival_lost_1.ogg"),
				"0000002478999987546999643345421100000000000000029864688996458864325876569975436876656421100000000000000",
			],
			[
				"Хрусть! Приятного аппетита!",
				preload("res://assets/beaver/voice/chef/rival_lost_2.ogg"),
				"000000039999954334210000000000015678899995447767996442466433566534662111000000000000000",
			],
			[
				"Официант! Унесите тарелочку!",
				preload("res://assets/beaver/voice/chef/rival_lost_3.ogg"),
				"0000002687658753378999986542100000000000000146888986468875469644999988899999854421235321000000000000000",
			],
		],
		&"win": [
			[
				"Шеф победил! Счёт за ужин на столе.",
				preload("res://assets/beaver/voice/chef/win_1.ogg"),
				"000000137898444499756886568998753211000000000000025899644789988776678788897421369986676521110000000000000",
			],
		],
		&"lose": [
			[
				"Всё, увольняюсь! Ухожу печь сырники.",
				preload("res://assets/beaver/voice/chef/lose_1.ogg"),
				"000000249999975447877898788899999643210000000000000000368689998668984468876436887766554222342100000000000000000",
			],
		],
		&"draw": [
			[
				"Ничья. Значит, делим последний пирожок!",
				preload("res://assets/beaver/voice/chef/draw_1.ogg"),
				"000002478998544578899863210000000000000000269987446866447899887652599543478985677752178889999545876422210000000000000",
			],
		],
	},
]


var _opponent := 0
var _enraged := false
var _line_offsets: Dictionary[int, Dictionary] = {}
var _reactions: Array[StringName] = []
var _current_cue: StringName
var _current_line: Array = []
var _interrupted_intro: Array = []
var _intro_resume_at := 0.0
var _next_nose_line := 0
var _base_volume_db := 0.0
var _fade_gain := 1.0
var _fade_tween: Tween


func _ready() -> void:
	CheckerSettings.ensure_audio_buses()
	bus = &"Voice"
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_base_volume_db = volume_db
	finished.connect(_on_finished)


func select_opponent(index: int, enraged := false) -> void:
	_opponent = index
	_enraged = enraged


func speak_if_idle(cue: StringName) -> void:
	if not playing:
		_play_line(cue)


func fade_out(duration := 0.30) -> void:
	_reactions.clear()
	_interrupted_intro = []
	if is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_fade_tween = null
	if not playing or duration <= 0.0:
		skip_line()
		return
	_fade_tween = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fade_tween.tween_method(_set_fade_gain, _fade_gain, 0.0, duration)
	_fade_tween.tween_callback(_finish_fade_out)


func skip_line() -> void:
	_interrupted_intro = []
	_reactions.clear()
	_reset_fade()
	if playing:
		stop()
		_on_finished()


func react_to_knockout(own_piece: bool) -> void:
	var cue := &"own_lost" if own_piece else &"rival_lost"
	if not playing or _fade_tween != null:
		_play_line(cue)
	elif _current_cue == &"aim" and get_playback_position() >= 0.35:
		_play_line(cue)
	elif cue not in _reactions and _reactions.size() < 1:
		_reactions.append(cue)


func react_to_nose_pull() -> void:
	var now := Time.get_ticks_msec()
	if now < _next_nose_line or (playing and _current_cue != &"intro"):
		return
	if playing:
		_interrupted_intro = _current_line
		_intro_resume_at = get_playback_position()
	_next_nose_line = now + 2300
	_play_line(&"nose")


func _play_line(cue: StringName) -> void:
	var variants: Array = VOICES[_opponent].get(cue, [])
	if variants.is_empty():
		return
	var offsets: Dictionary = _line_offsets.get_or_add(_opponent, {})
	var index: int = offsets.get(cue, 0)
	offsets[cue] = (index + 1) % variants.size()
	_play_clip(cue, variants[index])


func _play_clip(cue: StringName, line: Array, from_position := 0.0) -> void:
	_reset_fade()
	_current_cue = cue
	_current_line = line
	var clip: AudioStream = line[1]
	# The processed recordings keep the source timing and also work with Web sample playback.
	if _enraged:
		var relative_path := clip.resource_path.trim_prefix(VOICE_ROOT)
		var enraged_clip := load(VOICE_ROOT + "arg/" + relative_path) as AudioStream
		if enraged_clip != null:
			clip = enraged_clip
	stream = clip
	play(from_position)
	subtitle_changed.emit(line[0])


func _set_fade_gain(gain: float) -> void:
	_fade_gain = clampf(gain, 0.0, 1.0)
	volume_db = _base_volume_db + linear_to_db(maxf(_fade_gain, 0.0005))


func _reset_fade() -> void:
	if is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_fade_tween = null
	_fade_gain = 1.0
	volume_db = _base_volume_db


func _finish_fade_out() -> void:
	_fade_tween = null
	if playing:
		stop()
	_fade_gain = 1.0
	volume_db = _base_volume_db
	_current_cue = &""
	subtitle_changed.emit("")


func mouth_opening() -> float:
	if not playing or _current_line.is_empty():
		return 0.0
	var envelope: String = _current_line[2]
	var playback_time := get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var frame := maxf(0.0, playback_time * ENVELOPE_FPS)
	var first := mini(int(frame), envelope.length() - 1)
	var next := mini(first + 1, envelope.length() - 1)
	return (lerpf(envelope.unicode_at(first) - 48, envelope.unicode_at(next) - 48,
		fposmod(frame, 1.0)) / 9.0) * _fade_gain


func _on_finished() -> void:
	if not _interrupted_intro.is_empty():
		var line := _interrupted_intro
		_interrupted_intro = []
		_play_clip(&"intro", line, _intro_resume_at)
		return
	if not _reactions.is_empty():
		_play_line(_reactions.pop_front())
		return
	_current_cue = &""
	subtitle_changed.emit("")
