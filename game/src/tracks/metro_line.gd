class_name MetroLine
extends Node
## O que a LINHA ZERO (ADR-164) põe numa luta além do cenário: o trem, os sons, o tremor e o aviso. Serve ao
## online (a semente vem do servidor) e ao sandbox. Fica depois do árbitro na árvore: lê o relógio dele.

const Headlights := preload("res://src/vehicle/headlights.gd")

var train: MetroTrain
var session: Node3D
var view: MetroTrainModel
var _told := -1  ## passagem já avisada
var _roars := 0  ## quantas vezes o som da passagem já tocou: são dois, um emendado no outro


static func start(p_session: Node3D, seed_value: int) -> MetroLine:
	var line := MetroLine.new()
	line.name = "MetroLine"
	line.session = p_session
	line.train = MetroTrain.make(seed_value)
	var referee: Object = p_session.get("referee")
	referee.set("train", line.train)
	referee.connect("run_over", line._on_run_over)
	line.view = MetroTrainModel.new()
	line.add_child(line.view)
	p_session.add_child(line)
	var arena: Node = p_session.get("arena")
	arena.set("follow", p_session.get("bike"))
	Headlights.attach(p_session.get("bike"), true)
	for r: Node3D in p_session.get("rivals"):
		Headlights.attach(r, false)
	return line


func clock() -> float:
	return float((session.get("referee") as Object).get("clock"))


func _physics_process(_delta: float) -> void:
	var t := clock()
	for r: Node3D in session.get("rivals"):
		var brain: RivalBrain = r.get("brain") if is_instance_valid(r) else null
		if brain != null:
			brain.train = train
			brain.time = t


func _process(_delta: float) -> void:
	var t := clock()
	var k := train.pass_at(t)
	var arena: Node = session.get("arena")
	arena.call("set_alarm", k, train.alarm(t), train.way(k) if k >= 0 else Vector3.ZERO)
	view.run(train, k, t)
	if k < 0 or bool((session.get("referee") as Object).get("over")):
		return
	var bike: Node3D = session.get("bike")
	if _told != k:
		_told = k
		_roars = 0
		var from := -train.way(k) * (MetroTrain.PORTAL - 4.0) + Vector3.UP * 3.0
		Sfx.play_at(session, &"train_horn", from, 8.0)
		Sfx.play(session, &"train_horn", -12.0, 0.98)
		Sfx.play(session, &"rail", -6.0)
		var overlay: Object = session.get("overlay")
		if k == 0 and overlay != null and overlay.has_method("banner"):
			overlay.call("banner", "LÁ VEM O TREM", "Saia do túnel de luz vermelha. Ele derruba quem estiver no trilho.")
	var moving := train.moving(t)
	if moving and _roars < 2 and t - train.leaves_at(k) >= 1.6 * _roars:
		_roars += 1
		Sfx.play_at(session, &"train_run", train.way(k) * -20.0 + Vector3.UP * 2.0, 10.0)
		Sfx.play(session, &"train_run", -9.0)
	# O chão treme: um fio no aviso, forte com o trem por perto.
	var near := 0.05 + 0.1 * train.alarm(t)
	if moving:
		var nose := train.nose(k, t)
		var at := bike.global_position
		var along := clampf(at.dot(train.way(k)), nose - MetroTrain.LENGTH, nose)
		near = 0.12 + 0.6 * (1.0 - smoothstep(4.0, 45.0, at.distance_to(train.way(k) * along)))
	if not bool((session.get("referee") as Object).get("fighters")[0].get("down")):
		bike.call("rumble", near)


func _on_run_over(index: int, point: Vector3) -> void:
	Sfx.play_at(session, &"crash", point, 6.0, 0.8)
	Sfx.play_at(session, &"boom", point, -2.0, 1.2)
	ImpactFx.streaks(session, point, Color(1.0, 0.85, 0.6), 46, 20.0, 0.6)
	ImpactFx.light_flash(session, point, Color(1.0, 0.75, 0.5), 5.0, 12.0, 0.2)
	if index == 0:
		(session.get("bike") as Node3D).call("quake", 1.0)
