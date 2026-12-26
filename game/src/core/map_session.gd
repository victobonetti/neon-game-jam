extends "res://src/core/joust_session.gd"
## Justa num dos cinco mapas (ADR-50, ADR-67, ADR-103, ADR-164): pista, cenário, luz e clima de cada um. O roguelike
## e o PvP partem daqui; quem herda diz o mapa (`map_id`) e tem um `overlay` com `banner`.

const SerraArena := preload("res://src/tracks/serra_arena.gd")
const BrejoArena := preload("res://src/tracks/brejo_arena.gd")
const TorcidoArena := preload("res://src/tracks/torcido_arena.gd")
const MetroArena := preload("res://src/tracks/metro_arena.gd")
const Headlights := preload("res://src/vehicle/headlights.gd")
const MAP_NOTES := {
	&"serra": ["A SERRA", "Vento na barragem empurra para o abismo. Gelo na encosta."],
	&"brejo": ["O BREJO", "Poças seguram e escorregam. A passarela corta caminho, mas sem proteção."],
	&"torcido": ["UNIVERSO TORCIDO", "O chão vira parede, a parede vira teto. Descida embala, subida segura."],
	&"metro": ["LINHA ZERO", "Corredor estreito, túneis por dentro. Luz vermelha: o trem vai passar."],
}

var overlay: Control
var weather: SerraWeather  ## vento e gelo da Serra (ADR-50); null no anel
var _was_warning := false


func is_serra() -> bool:
	return map_id() == &"serra"


func is_brejo() -> bool:
	return map_id() == &"brejo"


func is_torcido() -> bool:
	return map_id() == &"torcido"


func is_metro() -> bool:
	return map_id() == &"metro"


## De onde sai o horário do trem; o online troca pela semente do servidor.
func train_seed() -> int:
	return randi() & 0xffffff


func _make_track() -> RingTrack:
	match map_id():
		&"serra":
			return SerraTrack.new()
		&"brejo":
			return BrejoTrack.new()
		&"torcido":
			return TorcidoTrack.new()
		&"metro":
			return MetroTrack.new()
	return super()


func _make_arena() -> Node3D:
	match map_id():
		&"serra":
			return SerraArena.new()
		&"brejo":
			return BrejoArena.new()
		&"torcido":
			return TorcidoArena.new()
		&"metro":
			return MetroArena.new()
	return super()


func _build_environment() -> void:
	match map_id():
		&"serra":
			SerraArena.make_environment(self)
		&"brejo":
			BrejoArena.make_environment(self)
		&"torcido":
			TorcidoArena.make_environment(self)
		&"metro":
			MetroArena.make_environment(self)
		_:
			super()
			return
	add_child(RenderQuality.new())


## Clima e faróis; chamar com a luta já montada.
func setup_map() -> void:
	if is_brejo() or is_torcido():
		# Noite: faróis em todas as motos (e no caminhão), vaga-lumes atrás de você.
		arena.set("follow", bike)
		Headlights.attach(bike, true)
		for r: Node3D in rivals:
			Headlights.attach(r, false)
	elif is_serra():
		weather = SerraWeather.new(track as SerraTrack)
		arena.set("follow", bike)
	elif is_metro():
		MetroLine.start(self, train_seed())
	if not track.walls.is_empty():
		var hint := WallHint.new()
		hint.sim = bike.get("sim")
		hint.mark_height = 3.0 if track.walled else 9.0
		ui.add_child(hint)
	if is_torcido():
		var gauge := GravityGauge.new()
		gauge.sim = bike.get("sim")
		ui.add_child(gauge)
	if overlay != null and MAP_NOTES.has(map_id()):
		var note: Array = MAP_NOTES[map_id()]
		get_tree().create_timer(4.2, false).timeout.connect(func() -> void: overlay.call("banner", note[0], note[1]))


func spawn_rival(start_s: float, start_x: float, direction: int, palette: Dictionary, seed_value: int, slot: int = -1,
		style: StringName = &"") -> int:
	var index := super(start_s, start_x, direction, palette, seed_value, slot, style)
	if (is_brejo() or is_torcido() or is_metro()) and is_inside_tree() and bike != null and arena != null:
		Headlights.attach(referee.get("fighters")[index].get("node"), false)  # lacaios que chegam no meio da luta
	return index


## Motos que este computador simula: sentem o vento, o gelo e a água.
func weather_fighters() -> Array:
	return referee.get("fighters")


## Vento e gelo em todas as motos de pé; aviso (assobio) antes da rajada.
func _update_weather(delta: float) -> void:
	if track is BrejoTrack:
		var brejo := track as BrejoTrack
		for f: Object in weather_fighters():
			var fs: BikeSim = f.get("sim")
			if f.get("down"):
				continue
			var wet := brejo.apply_water(fs, delta)
			if not wet:
				fs.grip = 1.0
			if f.get("node") == bike:
				arena.call("set_splash", wet and fs.speed > 6.0)
		return
	if weather == null:
		return
	var clock: float = referee.get("clock")
	for f: Object in weather_fighters():
		var fs: BikeSim = f.get("sim")
		if not f.get("down") and not fs.is_off_track():
			weather.apply(fs, clock, delta)
		elif fs.is_off_track():
			fs.grip = 1.0
	arena.call("set_wind", weather.wind_visual(clock))
	var warn := weather.warning(clock)
	if warn and not _was_warning:
		Sfx.play(self, &"wind", -4.0)
	_was_warning = warn
