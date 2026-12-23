class_name RenderQuality
extends Node
## Qualidade que se ajusta ao aparelho (ADR-83). O 3D é desenhado na resolução da tela, com um
## teto, e desce um degrau (menos pontos, menos suavização) quando o jogo não segura os quadros.
## A suavização nunca desliga: sem ela os degraus baixos voltariam a parecer PS1.
## A interface não muda: continua na resolução da tela.

## [fração do teto de pontos, MSAA]
const STEPS: Array[Array] = [
	[1.0, Viewport.MSAA_4X], [0.85, Viewport.MSAA_4X], [0.72, Viewport.MSAA_2X], [0.6, Viewport.MSAA_2X], [0.5, Viewport.MSAA_2X],
]
const MAX_HEIGHT := 1080.0  ## linhas de 3D, no máximo
const MAX_HEIGHT_MOBILE := 720.0
const SLOW := 1.0 / 48.0  ## s por quadro: acima disto, desce
const WINDOW := 1.0  ## s medidos por decisão
const HIDDEN := 1.0  ## s: um quadro mais longo que isso é aba escondida ou carga, não lentidão
const SETTLE := 1.2  ## s sem medir depois de trocar de degrau ou de cena

## Passos de física por segundo (ADR-99). A lógica custa várias vezes mais no navegador, e a 120 ela
## sozinha atrasava os quadros. Os acertos são varridos entre dois passos, então 60 não perde golpe.
const TICKS := 120
const TICKS_LIGHT := 60
const PREF := "user://qualidade.cfg"

static var step := -1  ## fica entre as lutas: não reaprende a cada uma
static var locked := false  ## parada no degrau atual (fotos e testes)

var _time := 0.0
var _frames := 0
var _wait := SETTLE
var _last := 0
var _first_slow := 0.0  ## s por quadro quando a descida começou
var _gave_up := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if step < 0:
		step = first_step(_saved(), MobileMode.active(), OS.has_feature("web"))
	Engine.physics_ticks_per_second = ticks_for(OS.has_feature("web"), MobileMode.active(), step)
	Engine.max_physics_steps_per_frame = 5  # atrasou: perde tempo de jogo, não quadros em cascata
	get_viewport().size_changed.connect(_apply)
	_apply()
	_last = Time.get_ticks_usec()


## Tempo de verdade: a câmera lenta não conta como quadro lento. Aba escondida também não.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real := (now - _last) / 1e6
	_last = now
	if locked or _gave_up or real > HIDDEN or get_tree().paused:
		_wait = maxf(_wait, 0.5)
		return
	if _wait > 0.0:
		_wait -= real
		return
	_time += real
	_frames += 1
	if _time < WINDOW:
		return
	if too_slow(_time, _frames):
		var each := _time / _frames
		if _first_slow == 0.0:
			_first_slow = each
		if step < STEPS.size() - 1:
			step = next_step(step, each)
		elif each > _first_slow * 0.9:
			# Menos pontos não ajudou: é o processador, ou uma tela presa em 30 quadros por segundo.
			# Então fica com uma imagem melhor.
			step = 2
			_gave_up = true
		_wait = SETTLE
		Engine.physics_ticks_per_second = ticks_for(OS.has_feature("web"), MobileMode.active(), step)
		_save()
		_apply()
	_time = 0.0
	_frames = 0


static func ticks_for(web: bool, mobile: bool, at_step: int) -> int:
	return TICKS_LIGHT if web or mobile or at_step >= 2 else TICKS


## Onde começar: no degrau em que este aparelho parou da última vez, menos um para tentar de novo.
static func first_step(saved: int, mobile: bool, web: bool) -> int:
	var least := 1 if mobile or web else 0
	return clampi(maxi(saved - 1, least), 0, STEPS.size() - 1)


static func _saved() -> int:
	var file := ConfigFile.new()
	return int(file.get_value("video", "degrau", -1)) if file.load(PREF) == OK else -1


static func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("video", "degrau", step)
	file.save(PREF)


## Muito lento desce dois degraus de uma vez.
static func next_step(from: int, seconds: float) -> int:
	return mini(from + (2 if seconds > SLOW * 2.0 else 1), STEPS.size() - 1)


static func too_slow(time: float, frames: int) -> bool:
	return time / maxf(1.0, frames) > SLOW


## Fração da resolução da janela em que o 3D é desenhado.
static func scale_for(height: float, at_step: int, mobile: bool) -> float:
	var cap := MAX_HEIGHT_MOBILE if mobile else MAX_HEIGHT
	return minf(1.0, cap / maxf(height, 1.0)) * float(STEPS[at_step][0])


func _apply() -> void:
	var view := get_viewport()
	if DisplayServer.get_name() == "headless":
		return
	view.scaling_3d_scale = clampf(scale_for(get_window().size.y, step, MobileMode.active()), 0.25, 1.0)
	view.msaa_3d = STEPS[step][1]
