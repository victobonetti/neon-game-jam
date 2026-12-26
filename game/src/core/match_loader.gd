class_name MatchLoader
extends CanvasLayer
## Carga da luta em etapas (ADR-99). Montar tudo num quadro só congelava a tela por vários segundos no
## navegador, logo depois da escolha da skill. Aqui a capa aparece no quadro seguinte ao clique e o
## trabalho vai em fatias: scripts, modelos, cenário e sons. A cena de luta recebe o cenário pronto.
## O cenário da última luta fica guardado: a próxima no mesmo mapa não o constrói de novo.

const ARENAS := {
	&"anel": "res://src/tracks/ring_arena.gd",
	&"serra": "res://src/tracks/serra_arena.gd",
	&"brejo": "res://src/tracks/brejo_arena.gd",
	&"torcido": "res://src/tracks/torcido_arena.gd",
	&"metro": "res://src/tracks/metro_arena.gd",
	&"treino": "res://src/tracks/treino_arena.gd",
}
## Das folhas para o tronco: cada um já encontra carregado aquilo de que depende.
const SCRIPTS: Array[String] = [
	"joust/lance_model", "weapons/gun_model", "weapons/machine_gun_model", "weapons/bazooka_model", "weapons/shotgun_model",
	"weapons/sword_model", "weapons/bat_model", "weapons/void_axe_model", "weapons/nuke_box_model", "weapons/torch_model",
	"characters/rider_body", "characters/rider_arms_model", "characters/rival_model", "tracks/ring_arena", "controls/touch_controls",
	"vehicle/bike", "vehicle/rival_bike", "vehicle/truck_boss", "vehicle/robot_boss", "joust/joust_referee", "ui/ride_hud", "core/ride_session",
	"ui/joust_hud", "ui/combat_feedback", "ui/control_hints", "weapons/bullet_fx", "weapons/fire_fx", "weapons/rocket_fx",
	"pickups/ammo_crates", "core/joust_session", "tracks/serra_arena", "tracks/brejo_arena", "core/map_session",
	"ui/campaign_overlay", "core/campaign_session",
]
## Modelos montados uma vez aqui: a sessão os remonta com as malhas prontas.
const MODELS: Array[String] = [
	"characters/rider_arms_model", "characters/rival_model", "joust/lance_model", "weapons/gun_model", "weapons/machine_gun_model",
	"weapons/bazooka_model", "weapons/shotgun_model", "weapons/sword_model", "weapons/bat_model", "weapons/void_axe_model",
	"weapons/nuke_box_model", "weapons/torch_model", "tracks/lance_rack",
]
const SLICE := 10000  ## µs de trabalho por quadro antes de devolver a tela
const PARTS := 48  ## partes em que o cenário se divide, para a barra (as que passarem disso vão juntas)
const SHARE := 0.75  ## parte da barra que é daqui; o resto é do aquecimento

static var _arena: Node3D  ## cenário pronto, fora da árvore
static var _arena_map := &""
static var _scripts: Array[Script] = []  ## seguros aqui, não saem da memória entre as cenas
static var _running: MatchLoader
static var _model_ready := false

var _path := ""
var _map := &""
var _cover: LoadCover


## Troca para a cena de luta `path` no mapa `map`, com a capa por cima.
static func go(tree: SceneTree, path: String, map: StringName) -> void:
	cancel()
	if tree.current_scene != null:
		tree.current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	keep_arena(tree.current_scene)
	LoadCover.reset()
	var loader := MatchLoader.new()
	loader._path = path
	loader._map = map
	_running = loader
	tree.root.add_child(loader)


## A partida acabou no meio da carga: outra cena vai entrar.
static func cancel() -> void:
	if is_instance_valid(_running):
		_running._path = ""
		_running.queue_free()
	_running = null


## Carrega o próximo script que falta; falso quando não falta nenhum. O menu chama uma vez por quadro.
static func warm_next() -> bool:
	if _scripts.size() >= SCRIPTS.size():
		return false
	_scripts.append(load("res://src/%s.gd" % SCRIPTS[_scripts.size()]))
	return true


## O cenário pronto de `map`, ou null: a sessão então monta o dela.
static func take_arena(map: StringName) -> Node3D:
	if not is_instance_valid(_arena) or _arena_map != map:
		return null
	var arena := _arena
	_arena = null
	if arena.get_parent() != null:
		arena.get_parent().remove_child(arena)
	arena.visible = true
	arena.process_mode = Node.PROCESS_MODE_INHERIT
	return arena


## Guarda o cenário da luta que está saindo. O mapa vem do próprio cenário: a esta altura a sessão já
## responde pelo mapa da próxima luta.
static func keep_arena(scene: Node) -> void:
	if scene == null or not "arena" in scene or scene.get("arena") == null:
		return
	var arena: Node3D = scene.get("arena")
	var map: Variant = map_of(arena)
	if map == null:
		return
	_drop_arena()
	if "follow" in arena:
		arena.set("follow", null)
	scene.set("arena", null)
	scene.remove_child(arena)
	_arena = arena
	_arena_map = map


## De que mapa é este cenário; null se não é de nenhum.
static func map_of(arena: Node3D) -> Variant:
	var script: Script = arena.get_script()
	return ARENAS.find_key(script.resource_path) if script != null else null


static func _drop_arena() -> void:
	if is_instance_valid(_arena):
		_arena.queue_free()
	_arena = null


func _ready() -> void:
	layer = 101
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover = LoadCover.new()
	add_child(_cover)
	_run()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame  # a capa aparece antes de qualquer trabalho
	await tree.process_frame
	if _path == "":
		return
	# A cena que sai vai embora já: a memória dela é a que esta luta vai usar.
	tree.unload_current_scene()
	var steps := _steps()
	var total := maxi(1, steps.size())
	var done := 0
	var since := Time.get_ticks_usec()
	for step in steps:
		step.call()
		done += 1
		if Time.get_ticks_usec() - since > SLICE:
			_cover.advance(SHARE * done / total)
			await tree.process_frame
			if _path == "":
				return
			since = Time.get_ticks_usec()
	_cover.advance(SHARE)
	await tree.process_frame
	if _path == "":
		return
	tree.change_scene_to_file(_path)
	_running = null
	await tree.process_frame  # a luta entra com a capa dela (o aquecimento) por cima
	await tree.process_frame
	queue_free()


func _steps() -> Array[Callable]:
	var steps: Array[Callable] = []
	for i in SCRIPTS.size() - _scripts.size():
		steps.append(warm_next)
	for i in Sfx.missing():
		steps.append(Sfx.warm_next)
	if not _model_ready:
		for body: StringName in [&"ren", &"rider"]:
			for file in CharacterSkin.files_of(body):
				steps.append(CharacterSkin.fetch.bind(file))
		for path in MODELS:
			steps.append(_prime.bind("res://src/%s.gd" % path))
		_model_ready = true
	if not is_instance_valid(_arena) or _arena_map != _map:
		_drop_arena()
		steps.append(func() -> void:
			_arena = (load(ARENAS[_map]) as GDScript).new()
			_arena_map = _map
			_arena.process_mode = Node.PROCESS_MODE_DISABLED
			_arena.visible = false
			add_child(_arena))
		# Cada parte do cenário só existe depois do passo acima: por isso o passo pede a próxima da lista.
		var track: RingTrack = {&"serra": SerraTrack, &"brejo": BrejoTrack, &"torcido": TorcidoTrack, &"metro": MetroTrack}.get(_map, RingTrack).new()
		var parts: Array[Callable] = []
		steps.append(func() -> void: parts.append_array(_arena.call("build_steps", track)))
		for i in PARTS:
			steps.append(func() -> void:
				if not parts.is_empty():
					(parts.pop_front() as Callable).call())
		steps.append(func() -> void:
			while not parts.is_empty():
				(parts.pop_front() as Callable).call())
	return steps


## Monta um modelo uma vez e joga fora: as malhas e texturas dele ficam na memória.
func _prime(path: String) -> void:
	var node: Node = (load(path) as GDScript).new()
	var holder := Node3D.new()
	holder.visible = false
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(holder)
	holder.add_child(node)
	holder.queue_free()
