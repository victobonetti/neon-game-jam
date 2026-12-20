extends Node3D
## Esfera de boost (ADR-48): bola dourada flutuando sobre a pista, com casca girando, luz e um
## facho de luz até o teto para ser vista de longe. Quem passar por ela ganha o boost.

const GOLD := Color(1.0, 0.72, 0.2)

var _core: Node3D
var _shell: Node3D
var _light: OmniLight3D
var _t := 0.0
var _born := 0.0  ## 0 a 1: aparece crescendo


func _ready() -> void:
	_core = Node3D.new()
	add_child(_core)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.45
	core_mesh.height = 0.9
	core_mesh.radial_segments = 8
	core_mesh.rings = 4
	var core := MeshInstance3D.new()
	core.mesh = core_mesh
	core.material_override = LowPoly.material(GOLD, 0.0, 4.0)
	_core.add_child(core)
	_shell = Node3D.new()
	add_child(_shell)
	var shell_mesh := SphereMesh.new()
	shell_mesh.radius = 0.75
	shell_mesh.height = 1.5
	shell_mesh.radial_segments = 6
	shell_mesh.rings = 3
	var shell := MeshInstance3D.new()
	shell.mesh = shell_mesh
	shell.material_override = LowPoly.material(Color(1.0, 0.85, 0.4, 0.22), 0.0, 1.5)
	_shell.add_child(shell)
	# Facho até o alto: visível do outro lado do anel.
	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.12
	beam_mesh.bottom_radius = 0.25
	beam_mesh.height = 30.0
	beam_mesh.radial_segments = 6
	beam.mesh = beam_mesh
	beam.position = Vector3(0, 15.0, 0)
	beam.material_override = LowPoly.material(Color(1.0, 0.75, 0.3, 0.18), 0.0, 2.0)
	add_child(beam)
	_light = OmniLight3D.new()
	_light.light_color = GOLD
	_light.omni_range = 7.0
	_light.light_energy = 2.0
	add_child(_light)
	scale = Vector3.ONE * 0.01


func _process(delta: float) -> void:
	_t += delta
	_born = minf(1.0, _born + delta * 2.0)
	var pop := 1.0 + 0.25 * sin(_born * PI)
	scale = Vector3.ONE * maxf(0.01, _born * pop)
	_core.position.y = sin(_t * 2.4) * 0.15
	_shell.position.y = _core.position.y
	_shell.rotation = Vector3(_t * 0.7, _t * 1.3, 0.0)
	_light.light_energy = 1.6 + sin(_t * 6.0) * 0.5
