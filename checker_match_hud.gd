extends Control

const Run := preload("res://checker_run.gd")
const Beaver := preload("res://beaver.gd")
const HUD_FONT := preload("res://assets/fonts/PT_Serif-Web-Bold.ttf")
const SCORE_PLAQUE := preload("res://assets/ui/match/score-plaque.png")
const SCORE_CHANNEL := preload("res://assets/ui/match/score-channel.png")
const SCORE_CHANNEL_RIM := preload("res://assets/ui/match/score-channel-rim.png")
const SCORE_INLAY := preload("res://assets/ui/match/score-inlay.png")
const FAIRY_PORTRAIT := preload("res://assets/ui/match/fairy-lilith.png")
const OPPONENT_PORTRAITS := {
	Beaver.Opponent.ORIGINAL: preload("res://assets/ui/match/beaver-original.png"),
	Beaver.Opponent.BLUE: preload("res://assets/ui/match/beaver-blue.png"),
	Beaver.Opponent.CHEF: preload("res://assets/ui/match/beaver-chef.png"),
	Beaver.Opponent.BOSS: preload("res://assets/ui/match/beaver-boss.png"),
}
const PLAYER_COLOR := Color("edb36b")
const BEAVER_COLOR := Color("89b9cc")
const WARM_WHITE := Color("ffead0")
const PLAYER_INLAY := Color("ffca6c")
const BEAVER_INLAY := Color("81c4d7")
const IDLE_MARKER_COLOR := Color("8c5c37")
const WIDTH := 388.0
const MIN_WIDTH := 235.0
const HEIGHT := 74.0
const MARGIN := 12.0
const PORTRAIT_INSET := 0.0
const PORTRAIT_SIZE := 66.0
const PLAQUE_CAP_PIXELS := 105.0
const CHANNEL_CAP_PIXELS := 29.0
const RESULT_HEIGHT := 25.0
const GOAL_HEIGHT := 25.0
const ELITE_COLOR := Color("ff877b")

var readability_scale := 1.0
var _scores := Vector2i.ZERO
var _fill := Vector2.ZERO
var _fill_tween: Tween
var _opponent_portrait: Texture2D = OPPONENT_PORTRAITS[Beaver.Opponent.ORIGINAL]
var _opponent_number := 1
var _elite := false
var _round_results: Array[Run.RoundResult] = []
var _result := ""
var _wins_required := 1
var _round_limit := 1
var _round_number := 1
var _cap := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)
	get_viewport().size_changed.connect(_update_scale)
	_update_scale()


func _update_scale() -> void:
	var viewport_scale := get_viewport().get_stretch_transform().get_scale().x
	readability_scale = maxf(1.0, 0.86 / maxf(0.01, viewport_scale))
	queue_redraw()


func reset_round(opponent: Beaver.Opponent, run: Run) -> void:
	_opponent_portrait = OPPONENT_PORTRAITS[opponent]
	_opponent_number = run.stage
	_elite = run.is_elite()
	_round_results = run.round_results.duplicate()
	_result = ""
	_wins_required = run.wins_required()
	_round_limit = run.round_limit()
	_round_number = run.round_number()
	_cap = run.round_cap
	_scores = Vector2i.ZERO
	if _fill_tween != null:
		_fill_tween.kill()
	_set_fill(Vector2.ZERO)


func show_scores(scores: Vector2i, cap: int) -> void:
	_scores = scores
	if _fill_tween != null:
		_fill_tween.kill()
	_fill_tween = create_tween().set_ignore_time_scale(true)
	_fill_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fill_tween.tween_method(_set_fill, _fill, Vector2(scores) / maxf(float(cap), 1.0), 0.36)


func show_result(result: Run.RoundResult, results: Array[Run.RoundResult]) -> void:
	_round_results = results.duplicate()
	match result:
		Run.RoundResult.PLAYER: _result = "Раунд за тобой"
		Run.RoundResult.BEAVER: _result = "Раунд за бобром"
		Run.RoundResult.DRAW: _result = "Ничья"
	queue_redraw()


func popup_clearance() -> float:
	var height := HEIGHT + GOAL_HEIGHT
	if not _result.is_empty():
		height += RESULT_HEIGHT
	return position.y + _inset() + height * _layout_scale()


func _set_fill(value: Vector2) -> void:
	_fill = value
	queue_redraw()


func _draw() -> void:
	var layout_scale := _layout_scale()
	if layout_scale <= 0.0:
		return
	var offset := Vector2.ONE * _inset()
	var width := minf((size.x - offset.x * 2.0) / layout_scale, WIDTH)
	var center := width * 0.5
	var portrait_size := minf(PORTRAIT_SIZE, width * 0.18)
	var portrait_y := 37.0 - portrait_size * 0.5
	var portrait_edge := PORTRAIT_INSET + portrait_size
	var channel_left := portrait_edge - 6.0
	var caption_left := portrait_edge + 4.0
	var caption_width := width - caption_left * 2.0
	var stage_width := minf(48.0, caption_width * 0.30)
	var score_width := (caption_width - stage_width) * 0.5
	var status_width := minf(274.0, width - MARGIN * 2.0)
	var goal_bounds := Rect2(center - status_width * 0.5, HEIGHT - 1.0, status_width, GOAL_HEIGHT)
	var status_bounds := Rect2(goal_bounds.position + Vector2(0, GOAL_HEIGHT - 1), goal_bounds.size)

	draw_set_transform(offset, 0.0, Vector2.ONE * layout_scale)
	_draw_tiled_frame(SCORE_PLAQUE, Rect2(0, 5, width, 64), PLAQUE_CAP_PIXELS)
	_draw_score_track(Rect2(channel_left, 34, width - channel_left * 2.0, 21))
	draw_texture_rect(FAIRY_PORTRAIT, Rect2(PORTRAIT_INSET, portrait_y, portrait_size, portrait_size), false)
	var opponent_rect := Rect2(width - portrait_edge, portrait_y, portrait_size, portrait_size)
	draw_texture_rect(_opponent_portrait, opponent_rect, false)
	if _elite:
		draw_arc(opponent_rect.get_center(), portrait_size * 0.5 + 0.5, 0, TAU, 48, ELITE_COLOR, 1.5, true)

	for i in _round_limit:
		var marker_x := center + (i - (_round_limit - 1) * 0.5) * 14.0
		_round_marker(Vector2(marker_x, 60.0), i)
	_draw_tiled_frame(SCORE_CHANNEL, goal_bounds, CHANNEL_CAP_PIXELS)
	if not _result.is_empty():
		_draw_tiled_frame(SCORE_CHANNEL, status_bounds, CHANNEL_CAP_PIXELS)

	draw_set_transform(offset)
	_caption(str(_scores.x), Rect2(caption_left, 10, score_width, 23), 19, PLAYER_COLOR, layout_scale)
	_caption(str(_scores.y), Rect2(center + stage_width * 0.5, 10, score_width, 23), 19, BEAVER_COLOR, layout_scale)
	_caption("%d/%d" % [_opponent_number, Run.LEVEL_COUNT],
		Rect2(center - stage_width * 0.5, 10, stage_width, 23), 13,
		ELITE_COLOR if _elite else WARM_WHITE, layout_scale)
	var goal: String
	if _round_limit == 1:
		goal = "1 раунд (ничья = переигровка)   •   %d очков" % _cap
	else:
		goal = "Счёт %d:%d   •   Раунд %d/%d   •   %d очк." % [
			_round_results.count(Run.RoundResult.PLAYER),
			_round_results.count(Run.RoundResult.BEAVER),
			mini(_round_number, _round_limit),
			_round_limit,
			_cap,
		]
	_caption(goal, goal_bounds.grow_individual(-10.0, -3.0, -10.0, -3.0), 13, WARM_WHITE, layout_scale)
	if not _result.is_empty():
		_caption(_result, status_bounds.grow_individual(-10.0, -3.0, -10.0, -3.0), 14, WARM_WHITE, layout_scale)


func _inset() -> float:
	return MARGIN * (readability_scale - 1.0)


func _layout_scale() -> float:
	return clampf((size.x - _inset() * 2.0) / MIN_WIDTH, 0.0, readability_scale)


func _draw_score_track(channel: Rect2) -> void:
	_draw_tiled_frame(SCORE_CHANNEL, channel, CHANNEL_CAP_PIXELS)
	var texture_scale := channel.size.y / SCORE_CHANNEL.get_height()
	# Run the fill under the rim so it meets the curved ends and the jewels stay visible.
	var groove := channel.grow_individual(-5.0 * texture_scale, -7.5 * texture_scale,
		-5.0 * texture_scale, -7.5 * texture_scale)
	var inlay := Rect2(Vector2.ZERO, SCORE_INLAY.get_size())
	if _fill.x > 0.0:
		var left := Rect2(groove.position, Vector2(groove.size.x * _fill.x, groove.size.y))
		_draw_tiles(SCORE_INLAY, left, inlay, PLAYER_INLAY)
	if _fill.y > 0.0:
		var offset_x := groove.size.x * (1.0 - _fill.y)
		var right := Rect2(groove.position + Vector2(offset_x, 0), Vector2(groove.size.x * _fill.y, groove.size.y))
		_draw_tiles(SCORE_INLAY, right, inlay, BEAVER_INLAY, offset_x)
	if _fill != Vector2.ZERO:
		_draw_tiled_frame(SCORE_CHANNEL_RIM, channel, CHANNEL_CAP_PIXELS)
	var center := groove.get_center()
	draw_line(center + Vector2(0, -6), center + Vector2(0, 6), Color("36231c"), 3)
	draw_line(center + Vector2(0, -5), center + Vector2(0, 5), Color("dfb075"), 1)


func _draw_tiled_frame(texture: Texture2D, area: Rect2, cap_pixels: float) -> void:
	var texture_size := texture.get_size()
	var scale := area.size.y / texture_size.y
	var cap_width := cap_pixels * scale
	var tile_pixels := texture_size.y * 2.0
	var tile := Rect2((texture_size.x - tile_pixels) * 0.5, 0, tile_pixels, texture_size.y)
	var middle := area.grow_individual(-cap_width, 0, -cap_width, 0)
	_draw_tiles(texture, middle, tile)
	var left := Rect2(area.position, Vector2(cap_width, area.size.y))
	var right := Rect2(area.end.x - cap_width, area.position.y, cap_width, area.size.y)
	draw_texture_rect_region(texture, left, Rect2(0, 0, cap_pixels, texture_size.y))
	draw_texture_rect_region(texture, right,
		Rect2(texture_size.x - cap_pixels, 0, cap_pixels, texture_size.y))


func _draw_tiles(texture: Texture2D, area: Rect2, tile: Rect2, tint := Color.WHITE, offset_x := 0.0) -> void:
	var scale := area.size.y / tile.size.y
	var source_offset := fposmod(offset_x, tile.size.x * scale) / scale
	var x := area.position.x
	while x < area.end.x - 0.001:
		var width := minf((tile.size.x - source_offset) * scale, area.end.x - x)
		var dest := Rect2(x, area.position.y, width, area.size.y)
		var source := Rect2(tile.position.x + source_offset, tile.position.y, width / scale, tile.size.y)
		draw_texture_rect_region(texture, dest, source, tint)
		x += width
		source_offset = 0.0


func _caption(value: String, area: Rect2, design_size: int, color: Color, layout_scale: float) -> void:
	var bounds := Rect2(area.position * layout_scale, area.size * layout_scale).grow(-2.0 * layout_scale)
	if bounds.size.x < 1.0 or bounds.size.y < 1.0:
		return
	var font_size := maxi(1, floori(design_size * layout_scale))
	while font_size > 1:
		var line_size := HUD_FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		if line_size.x <= bounds.size.x and HUD_FONT.get_height(font_size) <= bounds.size.y:
			break
		font_size -= 1
	var baseline := Vector2(bounds.position.x, bounds.get_center().y
		+ (HUD_FONT.get_ascent(font_size) - HUD_FONT.get_descent(font_size)) * 0.5)
	draw_string(HUD_FONT, baseline + Vector2(0, layout_scale), value,
		HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, font_size, Color("100b09"))
	draw_string(HUD_FONT, baseline, value, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, font_size, color)


func _round_marker(center: Vector2, index: int) -> void:
	var color := IDLE_MARKER_COLOR
	var radius := 2.5
	if index < _round_results.size():
		match _round_results[index]:
			Run.RoundResult.PLAYER: color = PLAYER_COLOR
			Run.RoundResult.BEAVER: color = BEAVER_COLOR
			Run.RoundResult.DRAW: color = Color("b1a99d")
		radius = 4.0
	elif index == _round_results.size() and _result.is_empty():
		color = WARM_WHITE
		radius = 4.0
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0)]), color)
