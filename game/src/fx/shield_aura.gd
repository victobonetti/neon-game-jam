extends Node3D
## Aura de energia ciano sob e ao redor da moto (ADR-17: frear = escudo).
## Disco no chão + casca translúcida, com pulso leve. Ligada por `set_active`.

const CYAN := Color(0.3, 0.95, 1.0)
var tint := CYAN  ## cor (o boost usa dourado, ADR-48); definir antes de entrar na árvore
var shell_alpha := 0.16  ## a casca envolve a câmera: o boost usa bem pouco para não tingir a tela

var _shell: MeshInstance3D
var _ring: MeshInstance3D
var _time := 0.0


func _ready() -> void:
	var shell := LowPoly.tube(PackedVector3Array([Vector3(0, 0.05, 1.5), Vector3(0, 0.7, 0.9), Vector3(0, 0.95, 0.0),
			Vector3(0, 0.7, -0.9), Vector3(0, 0.05, -1.5)]), PackedVector2Array([Vector2(0.3, 0.1), Vector2(0.95, 0.6),
			Vector2(1.1, 0.75), Vector2(0.95, 0.6), Vector2(0.3, 0.1)]), 12, 2.0)
	_shell = LowPoly.part(self, shell, LowPoly.material(Color(tint, shell_alpha), 0.0, 1.5), "Shell")
	_ring = LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, 0.03, 0)]),
			PackedVector2Array([Vector2(1.3, 1.9), Vector2(1.3, 1.9)]), 16, 2.0, Vector3.FORWARD), LowPoly.material(Color(tint, 0.35), 0.0, 2.5), "Ring")
	_shell.visible = shell_alpha > 0.0
	visible = false


func set_active(on: bool) -> void:
	visible = on


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var pulse := 1.0 + sin(_time * 14.0) * 0.04
	_shell.scale = Vector3(pulse, pulse, pulse)
