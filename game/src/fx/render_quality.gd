class_name RenderQuality
extends Node
## Qualidade que se ajusta ao aparelho (ADR-83). O 3D é desenhado na resolução da tela, com um
## teto, e desce um degrau (menos pontos, menos suavização) quando o jogo não segura os quadros.
## A suavização nunca desliga: sem ela os degraus baixos voltariam a parecer PS1.
## A interface não muda: continua na resolução da tela.
##
## Quem joga também pode fixar um nível (ADR-107, painel de configurações): aí ela não se ajusta mais sozinha. BAIXA e
## MÍNIMA ligam o modo leve dos shaders (`lite`): sem reflexos no asfalto nem textura fina.

enum Level { AUTO, HIGH, MEDIUM, LOW, MINIMUM }
const LEVEL_NAMES := ["AUTO", "ALTA", "MÉDIA", "BAIXA", "MÍNIMA"]
## Níveis fixos: [fração do teto de pontos, MSAA, modo leve]
const FIXED := {Level.HIGH: [1.0, Viewport.MSAA_4X, false], Level.MEDIUM: [0.7, Viewport.MSAA_2X, false],
		Level.LOW: [0.5, Viewport.MSAA_2X, true], Level.MINIMUM: [0.36, Viewport.MSAA_DISABLED, true]}
const EYES := &"quality_eyes"  ## câmeras que enxergam menos longe nos níveis baixos
## O que some na MÍNIMA: enche a cena, mas não ajuda a jogar.
const EXTRAS: Array[String] = ["Crowd", "SkyTraffic", "FlyingCar", "Halos", "Steam", "Fireflies", "SkyLanterns", "Snow"]
## AUTO: [fração do teto de pontos, MSAA, modo leve]
const STEPS: Array[Array] = [
	[1.0, Viewport.MSAA_4X, false], [0.85, Viewport.MSAA_4X, false], [0.72, Viewport.MSAA_2X, false],
	[0.6, Viewport.MSAA_2X, false], [0.5, Viewport.MSAA_2X, false], [0.45, Viewport.MSAA_2X, true], [0.38, Viewport.MSAA_2X, true],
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
static var level: int = _pref("nivel", Level.LOW)  ## começa em BAIXA (ADR-108); quem joga sobe no painel de configurações
static var show_fps: bool = _pref("fps", false)
static var locked := false  ## parada no degrau atual (fotos e testes)

var _time := 0.0
var _frames := 0
var _wait := SETTLE
var _last := 0
var _first_slow := 0.0  ## s por quadro quando a descida começou
var _gave_up := false
var _fps: Label
var _look_in := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if step < 0:
		step = first_step(_saved(), MobileMode.active(), OS.has_feature("web"))
	Engine.max_physics_steps_per_frame = 5  # atrasou: perde tempo de jogo, não quadros em cascata
	add_to_group(&"render_quality")
	get_viewport().size_changed.connect(_apply)
	_apply()
	_last = Time.get_ticks_usec()


## Tempo de verdade: a câmera lenta não conta como quadro lento. Aba escondida também não.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real := (now - _last) / 1e6
	_last = now
	_look_in -= real
	if _look_in <= 0.0:
		_look_in = 0.5
		_trim_scene()
		_write_fps()
	if locked or level != Level.AUTO or _gave_up or real > HIDDEN or get_tree().paused:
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
		_save("degrau", step)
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
	return _pref("degrau", -1)


static func _pref(key: String, or_else: Variant) -> Variant:
	var file := ConfigFile.new()
	return file.get_value("video", key, or_else) if file.load(PREF) == OK else or_else


static func _save(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(PREF)
	file.set_value("video", key, value)
	file.save(PREF)


## Troca o nível agora, na cena aberta. A torcida pela metade só vale no próximo mapa.
static func set_level(tree: SceneTree, to: int) -> void:
	level = to
	if to == Level.AUTO:
		step = first_step(-1, MobileMode.active(), OS.has_feature("web"))
	_save("nivel", to)
	tree.call_group(&"render_quality", "refresh")


static func set_show_fps(on: bool) -> void:
	show_fps = on
	_save("fps", on)


func refresh() -> void:
	_gave_up = false
	_first_slow = 0.0
	_time = 0.0
	_frames = 0
	_wait = SETTLE
	_look_in = 0.0
	_apply()


## [fração do teto de pontos, MSAA, modo leve] de agora.
static func now() -> Array:
	return STEPS[maxi(step, 0)] if level == Level.AUTO else FIXED[level]


## Metade da torcida e das lanternas: celular e níveis baixos.
static func thin() -> bool:
	return MobileMode.active() or level >= Level.LOW


## m de alcance da câmera de quem joga (a névoa esconde o corte).
static func far() -> float:
	if level == Level.MINIMUM:
		return 300.0
	return 420.0 if MobileMode.active() or level == Level.LOW else 900.0


## Na MÍNIMA some o que só enfeita. Volta se o nível subir.
func _trim_scene() -> void:
	var arena: Variant = get_parent().get("arena")
	if not arena is Node3D:
		return
	var hide_it := level == Level.MINIMUM
	for n: Node in (arena as Node3D).get_children():
		if not n is Node3D or not (n is CPUParticles3D or EXTRAS.any(func(e: String) -> bool: return str(n.name).begins_with(e))):
			continue
		if hide_it and (n as Node3D).visible:
			(n as Node3D).visible = false
			n.set_meta(&"trimmed", true)
		elif not hide_it and n.has_meta(&"trimmed"):
			(n as Node3D).visible = true
			n.remove_meta(&"trimmed")


## Quadros por segundo e quanto do tempo é a lógica do jogo: se ela passa de 16 ms, baixar a imagem não resolve.
func _write_fps() -> void:
	if _fps == null:
		if not show_fps:
			return
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		_fps = Label.new()
		_fps.position = Vector2(6, 46)  # abaixo do mostrador da gravidade
		_fps.add_theme_font_size_override("font_size", 9)
		_fps.add_theme_constant_override("outline_size", 3)
		_fps.add_theme_color_override("font_outline_color", Color.BLACK)
		layer.add_child(_fps)
	_fps.visible = show_fps
	_fps.text = "%d fps  ·  jogo %.0f ms  ·  %d linhas" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, roundi(get_window().size.y * get_viewport().scaling_3d_scale)]


## Nome da placa que está desenhando, ou "" se o navegador não diz.
static func gpu_name() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("(function(){try{var g=document.createElement('canvas').getContext('webgl');var e=g.getExtension('WEBGL_debug_renderer_info');return String(g.getParameter(e?e.UNMASKED_RENDERER_WEBGL:g.RENDERER));}catch(x){return '';}})()", true))
	return RenderingServer.get_video_adapter_name()


## O processador está fazendo o trabalho da placa (aceleração de hardware desligada no navegador)?
static func is_software(gpu: String) -> bool:
	var low := gpu.to_lower()
	return ["swiftshader", "llvmpipe", "software", "basic render"].any(func(s: String) -> bool: return low.contains(s))


## Muito lento desce dois degraus de uma vez.
static func next_step(from: int, seconds: float) -> int:
	return mini(from + (2 if seconds > SLOW * 2.0 else 1), STEPS.size() - 1)


static func too_slow(time: float, frames: int) -> bool:
	return time / maxf(1.0, frames) > SLOW


## Fração da resolução da janela em que o 3D é desenhado.
static func scale_for(height: float, at_step: int, mobile: bool) -> float:
	return scaled(height, float(STEPS[at_step][0]), mobile)


static func scaled(height: float, part: float, mobile: bool) -> float:
	var cap := MAX_HEIGHT_MOBILE if mobile else MAX_HEIGHT
	return minf(1.0, cap / maxf(height, 1.0)) * part


func _apply() -> void:
	var web := OS.has_feature("web")
	Engine.physics_ticks_per_second = ticks_for(web, MobileMode.active(), step if level == Level.AUTO else (0 if level == Level.HIGH else 2))
	for eye: Node in get_tree().get_nodes_in_group(EYES):
		(eye as Camera3D).far = far()
	var view := get_viewport()
	if DisplayServer.get_name() == "headless":
		return
	var use := now()
	view.scaling_3d_scale = clampf(scaled(get_window().size.y, use[0], MobileMode.active()), 0.25, 1.0)
	view.msaa_3d = use[1]
	view.mesh_lod_threshold = 4.0 if use[2] else 1.0  # malhas mais simples, mais perto
	RenderingServer.global_shader_parameter_set(&"lite", use[2])
