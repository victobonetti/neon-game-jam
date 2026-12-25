class_name FlashModel
extends Node3D
## A granada de luz (ADR-143): uma esfera vermelha com duas linhas que se cruzam, uma deitada e uma em pé.
## Ao pegar, a mão aperta e as linhas acendem. `loaded` falso: a mão está vazia. `flying`: já acesa e mais forte.

const RADIUS := 0.044
const CENTER := Vector3(0.0, 0.0, 0.0)
const MUZZLE := Vector3(0.0, 0.03, -0.04)
const LIGHT := Color(1.0, 0.86, 0.42)
const SQUEEZE_AT := 0.34  ## s depois de pegar
const AWAY := 0.75  ## s até a próxima chegar à mão

signal lit_up

var loaded := true
var flying := false
var lit := 0.0  ## 0 a 1: as linhas
var _ball: Node3D
var _lines: Array[MeshInstance3D] = []
var _groove: StandardMaterial3D
var _halo: ShaderMaterial
var _t := 0.0  ## s com ela na mão
var _away := 0.0


func _ready() -> void:
	_ball = Node3D.new()
	_ball.position = CENTER
	_ball.rotation = Vector3(-0.55, 0.3, 0.0)  # o cruzamento virado para quem segura
	add_child(_ball)
	var arc := PackedVector2Array()
	for k in 13:
		var a := PI * k / 12.0
		arc.append(Vector2(-cos(a) * RADIUS, sin(a) * RADIUS))
	LowPoly.part(_ball, LowPoly.lathe(Vector3.ZERO, Vector3.RIGHT, arc, 24), AkiraKit.red())
	var flat := AkiraKit.ring(Vector3.ZERO, Vector3.RIGHT * RADIUS, Vector3.BACK * RADIUS)
	var tall := AkiraKit.ring(Vector3.ZERO, Vector3.UP * RADIUS, Vector3.BACK * RADIUS)
	LowPoly.fuse(_ball, [], AkiraKit.INK)
	_groove = StandardMaterial3D.new()
	_groove.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo = AkiraKit.halo(LIGHT)
	_lines = [AkiraKit.light(_ball, AkiraKit.tubes([flat, tall], 0.0036), _groove), AkiraKit.light(_ball, AkiraKit.tubes([flat, tall], 0.013), _halo)]
	_show()


## 0 a 1: quanto a mão aperta agora.
func squeeze() -> float:
	return smoothstep(SQUEEZE_AT - 0.16, SQUEEZE_AT, _t) * (1.0 - 0.6 * smoothstep(SQUEEZE_AT + 0.08, SQUEEZE_AT + 0.3, _t))


## A mão já tem uma?
func here() -> bool:
	return loaded and _away <= 0.0


func kick() -> void:
	_away = AWAY
	_t = 0.0
	_show()


func _process(delta: float) -> void:
	_away = maxf(0.0, _away - delta)
	var was := _t
	_t = _t + delta if is_visible_in_tree() and here() else 0.0
	if was < SQUEEZE_AT and _t >= SQUEEZE_AT:
		lit_up.emit()
	_show()


func _show() -> void:
	if _ball == null:
		return
	_ball.visible = flying or here()
	# Acende de uma vez, passa do ponto e assenta.
	var on := smoothstep(SQUEEZE_AT, SQUEEZE_AT + 0.07, _t)
	lit = 1.5 if flying else on * (1.0 + 0.9 * exp(-maxf(0.0, _t - SQUEEZE_AT) * 5.0))
	_groove.albedo_color = Color(0.05, 0.03, 0.04).lerp(LIGHT.lerp(Color.WHITE, 0.55), minf(1.0, lit))
	_halo.set_shader_parameter("level", lit)
	_lines[1].visible = lit > 0.01
