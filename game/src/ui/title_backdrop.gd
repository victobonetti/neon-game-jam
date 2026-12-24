class_name TitleBackdrop
extends Control
## O fundo da tela de início para outras telas (ADR-123): o piloto em duas tintas e o painel de corte
## inclinado. `widen` abre o painel quando a tela precisa de mais espaço.

const Mono := preload("res://src/ui/title_mono.gdshader")

var frame := TitleFrame.new()
var stage := TitleStage.new()
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var mono := ColorRect.new()
	var ink := ShaderMaterial.new()
	ink.shader = Mono
	mono.material = ink
	for c: Control in [mono, frame]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	stage.ready_to_show.connect(func() -> void:
		create_tween().tween_method(func(v: float) -> void: ink.set_shader_parameter("reveal", v), 0.0, 1.0, 0.7))
	resized.connect(_fit)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fit()


func widen(on: bool) -> void:
	var to := 1.0 if on else 0.0
	if _tween != null:
		_tween.kill()
	if not is_inside_tree():
		frame.wide = to
		return
	_tween = create_tween()
	_tween.tween_property(frame, "wide", to, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _fit() -> void:
	stage.view_x = frame.free_center()
