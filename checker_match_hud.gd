extends Control

const Run := preload("res://checker_run.gd")
const PLAYER_COLOR := Color("edb36b")
const BEAVER_COLOR := Color("89b9cc")
const WARM_WHITE := Color("ffead0")
const TRACK_COLOR := Color(0.99, 0.87, 0.73, 0.30)
const WIDTH := 330.0
const HEIGHT := 32.0
const MARGIN := 12.0
const FONT_SIZE := 16
const RESULT_HEIGHT := 22.0

var readability_scale := 1.0
var _font: Font
var _fill := Vector2.ZERO
var _fill_tween: Tween
var _stage := 1
var _wins := 0
var _result := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	resized.connect(queue_redraw)
	get_viewport().size_changed.connect(_update_scale)
	_update_scale()


func _update_scale() -> void:
	var viewport_scale := get_viewport().get_stretch_transform().get_scale().x
	readability_scale = maxf(1.0, 0.86 / maxf(0.01, viewport_scale))
	queue_redraw()


func reset_round(stage: int, wins: int) -> void:
	_stage = stage
	_wins = wins
	_result = ""
	if _fill_tween != null:
		_fill_tween.kill()
	_set_fill(Vector2.ZERO)


func show_scores(scores: Vector2i, cap: int) -> void:
	if _fill_tween != null:
		_fill_tween.kill()
	_fill_tween = create_tween().set_ignore_time_scale(true)
	_fill_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fill_tween.tween_method(_set_fill, _fill, Vector2(scores) / cap, 0.36)


func show_result(result: Run.RoundResult, wins: int) -> void:
	_wins = wins
	match result:
		Run.RoundResult.PLAYER: _result = "Раунд за тобой"
		Run.RoundResult.BEAVER: _result = "Раунд за бобром"
		Run.RoundResult.DRAW: _result = "Ничья"
	queue_redraw()


func popup_clearance() -> float:
	var height := MARGIN + HEIGHT + (RESULT_HEIGHT if not _result.is_empty() else 0.0)
	return position.y + height * readability_scale - MARGIN


func _set_fill(value: Vector2) -> void:
	_fill = value
	queue_redraw()


func _draw() -> void:
	var inset := MARGIN * (readability_scale - 1.0)
	var width := minf((size.x - inset * 2.0) / readability_scale, WIDTH)
	if width < 155.0:
		return
	var offset := Vector2.ONE * inset
	var font_size := roundi(FONT_SIZE * readability_scale)
	var center := width * 0.5
	draw_set_transform(offset, 0.0, Vector2.ONE * readability_scale)
	for i in Run.ROUNDS_PER_MATCH:
		_round_marker(Vector2(center + (i - (Run.ROUNDS_PER_MATCH - 1) * 0.5) * 16.0, 12.0), i)

	const BAR_Y := 24.0
	const BAR_HEIGHT := 5.0
	draw_rect(Rect2(0, BAR_Y, width, BAR_HEIGHT), TRACK_COLOR)
	draw_rect(Rect2(0, BAR_Y, width * _fill.x, BAR_HEIGHT), PLAYER_COLOR)
	draw_rect(Rect2(width * (1.0 - _fill.y), BAR_Y, width * _fill.y, BAR_HEIGHT), BEAVER_COLOR)
	draw_line(Vector2(center, BAR_Y + BAR_HEIGHT + 1), Vector2(center, BAR_Y + BAR_HEIGHT + 3), WARM_WHITE)
	draw_set_transform(offset)
	_caption("Ты", Vector2(0, 17), font_size, PLAYER_COLOR)
	_caption("Бобёр", Vector2(width, 17), font_size, BEAVER_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
	if not _result.is_empty():
		_caption(_result, Vector2(center, HEIGHT + 17), font_size, WARM_WHITE, HORIZONTAL_ALIGNMENT_CENTER)


func _caption(value: String, baseline: Vector2, font_size: int, color: Color,
		alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	baseline *= readability_scale
	var width := _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	match alignment:
		HORIZONTAL_ALIGNMENT_CENTER: baseline.x -= width * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT: baseline.x -= width
	draw_string(_font, baseline + Vector2(0, readability_scale), value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("100b09"))
	draw_string(_font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _round_marker(center: Vector2, index: int) -> void:
	var color := TRACK_COLOR
	var radius := 2.5
	if index < _wins:
		color = PLAYER_COLOR
		radius = 4.0
	elif index + 1 == _stage:
		color = WARM_WHITE
		radius = 4.0
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0)]), color)
