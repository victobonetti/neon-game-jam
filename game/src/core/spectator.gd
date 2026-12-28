extends Node
## Quem caiu num round com mais gente assiste pelos olhos de quem ainda está de pé (ADR-78).
## Clique, toque ou espaço troca de piloto.

## Só fazem sentido para quem está pilotando.
const PILOT_ONLY: Array[String] = ["boost_overlay", "rush_overlay", "joust_hud", "combat_feedback", "fall_warning", "gravity_gauge", "incoming_fire", "drone_alert", "control_hints", "weapon_bar"]
const WAIT := 2.6  ## s vendo o próprio tombo antes
const EYES := Vector3(0.0, 1.78, -0.75)

var session: Node3D
var watching := -1
var _camera: Camera3D
var _since := 0.0


func _process(delta: float) -> void:
	var fighters: Array = session.get("referee").get("fighters")
	if fighters.is_empty() or not fighters[0].get("down") or bool(session.get("referee").get("over")):
		return
	_since += delta
	if _since < WAIT:
		return
	if watching < 0 or fighters[watching].get("down"):
		next()
	if watching < 0:
		return
	if _camera == null:
		_camera = Camera3D.new()
		_camera.fov = 78.0
		_camera.near = 0.05
		_camera.far = 900.0
		session.add_child(_camera)
		(session.get("bike") as Node3D).set("camera", _camera)  # a HUD projeta por ela
		for part in (session.get("ui") as Node).get_children():
			var script := part.get_script() as Script
			if script != null and PILOT_ONLY.has(script.resource_path.get_file().get_basename()):
				part.process_mode = Node.PROCESS_MODE_DISABLED  # algumas se mostram sozinhas a cada quadro
				part.set("visible", false)
	if not _camera.current:
		_camera.make_current()
	var node: Node3D = fighters[watching].get("node")
	var at := node.global_transform * Transform3D(Basis(), EYES)
	_camera.global_transform = Transform3D(_camera.global_basis.slerp(at.basis.orthonormalized(), minf(1.0, delta * 12.0)).orthonormalized(), at.origin)


## O próximo jogador de pé (os chefes não contam).
func next() -> void:
	var fighters: Array = session.get("referee").get("fighters")
	var players: int = (session.get("client") as PvpClient).nicks.size()
	var from := watching
	watching = -1
	for k in range(1, players + 1):
		var i := posmod(from + k, players)
		if i != 0 and not fighters[i].get("down"):
			watching = i
			return


func _unhandled_input(event: InputEvent) -> void:
	if watching < 0:
		return
	var tapped := event is InputEventMouseButton and (event as InputEventMouseButton).pressed or event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if tapped or (event is InputEventKey and event.is_pressed() and (event as InputEventKey).physical_keycode == KEY_SPACE):
		next()
