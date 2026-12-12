extends CanvasLayer

signal return_requested

const ACCEPT_DELAY := 0.35

@onready var root: Control = $Root
@onready var backdrop: ColorRect = $Root/Backdrop
@onready var content: VBoxContainer = $Root/Center/Content
@onready var title_label: Label = $Root/Center/Content/Title
@onready var stage_label: Label = $Root/Center/Content/Stage
@onready var summary_label: Label = $Root/Center/Content/Summary
@onready var hint_label: Label = $Root/Center/Content/Hint

var _accepting := false
var _appear_tween: Tween
var _pulse_tween: Tween


func _ready() -> void:
	hide()
	set_process_unhandled_input(false)
	root.gui_input.connect(_on_root_gui_input)


func show_defeat(stage: int, challenge: String, victories: int, wins_required: int, scores: Vector2i) -> void:
	_stop_tweens()
	_accepting = false
	stage_label.text = "Уровень %d · %s" % [stage, challenge]
	summary_label.text = "Победы %d из %d   ·   Счёт раунда %d : %d" % [
		victories, wins_required, scores.x, scores.y
	]
	root.mouse_default_cursor_shape = Control.CURSOR_ARROW
	backdrop.modulate.a = 0.0
	content.modulate.a = 0.0
	hint_label.modulate.a = 0.0
	show()
	set_process_unhandled_input(true)

	_appear_tween = create_tween().set_ignore_time_scale(true).set_parallel()
	_appear_tween.tween_property(backdrop, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_appear_tween.tween_property(content, "modulate:a", 1.0, 0.36).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_appear_tween.chain().tween_interval(maxf(0.0, ACCEPT_DELAY - 0.36))
	_appear_tween.chain().tween_callback(_enable_continue)


func dismiss() -> void:
	_stop_tweens()
	_accepting = false
	set_process_unhandled_input(false)
	root.mouse_default_cursor_shape = Control.CURSOR_ARROW
	hide()


func _enable_continue() -> void:
	if not visible:
		return
	_accepting = true
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pulse_tween = create_tween().set_ignore_time_scale(true)
	_pulse_tween.tween_property(hint_label, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pulse_tween.chain().tween_callback(_start_hint_pulse)


func _start_hint_pulse() -> void:
	if not visible or not _accepting:
		return
	_pulse_tween = create_tween().set_ignore_time_scale(true).set_loops()
	_pulse_tween.tween_property(hint_label, "modulate:a", 0.52, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(hint_label, "modulate:a", 1.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_root_gui_input(event: InputEvent) -> void:
	if not _accepting:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		root.accept_event()
		_confirm_return()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _accepting:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			_confirm_return()


func _confirm_return() -> void:
	if not _accepting:
		return
	_accepting = false
	set_process_unhandled_input(false)
	root.mouse_default_cursor_shape = Control.CURSOR_ARROW
	return_requested.emit()


func _stop_tweens() -> void:
	if _appear_tween != null:
		_appear_tween.kill()
		_appear_tween = null
	if _pulse_tween != null:
		_pulse_tween.kill()
		_pulse_tween = null
