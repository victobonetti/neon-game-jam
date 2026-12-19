extends Node3D
## Escudeiro junto ao muro externo (ADR-27): suporte com lanças novas e um ajudante de pé.
## Passar rente a ele com a lança quebrada troca por uma nova. Quando a lança do jogador
## está quebrada, o anel no chão pulsa em âmbar para chamar atenção, sem texto.
## Coordenadas locais: origem no chão, −Z = sentido de s crescente, +X = para fora do anel.

const AMBER := Color(1.0, 0.66, 0.24)
const LanceModel := preload("res://src/joust/lance_model.gd")

var highlight := false
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _time := 0.0


func _ready() -> void:
	var steel := LowPoly.material(Color(0.4, 0.42, 0.48), 0.7)
	var dark := LowPoly.material(Color(0.1, 0.1, 0.13))
	# Suporte: dois postes e travessa, três lanças em pé encostadas.
	for z: float in [-0.7, 0.7]:
		LowPoly.part(self, LowPoly.frustum(Vector3(0.4, 0, z), Vector3(0.4, 1.6, z), 0.05, 0.04, 6), steel)
	LowPoly.part(self, LowPoly.frustum(Vector3(0.4, 1.5, -0.75), Vector3(0.4, 1.5, 0.75), 0.04, 0.04, 6), steel)
	for i in 3:
		var lance: Node3D = LanceModel.new()
		lance.position = Vector3(0.5, 0.15, -0.45 + 0.45 * i)
		lance.rotation = Vector3(deg_to_rad(84.0), 0.0, deg_to_rad(-6.0))
		lance.scale = Vector3.ONE * 0.75
		add_child(lance)
	# Escudeiro: corpo escuro com faixa âmbar, braço estendido oferecendo uma lança.
	var squire := Vector3(-0.3, 0, 0.0)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([squire + Vector3(0, 0.0, 0), squire + Vector3(0, 0.9, 0), squire + Vector3(0, 1.45, 0)]),
			PackedVector2Array([Vector2(0.12, 0.1), Vector2(0.16, 0.12), Vector2(0.18, 0.13)]), 8, 2.0), dark)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([squire + Vector3(0, 1.0, 0), squire + Vector3(0, 1.08, 0)]),
			PackedVector2Array([Vector2(0.17, 0.13), Vector2(0.17, 0.13)]), 8, 2.0), LowPoly.material(AMBER, 0.0, 1.5))
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([squire + Vector3(0, 1.5, 0), squire + Vector3(0, 1.62, 0), squire + Vector3(0, 1.72, 0)]),
			PackedVector2Array([Vector2(0.08, 0.08), Vector2(0.12, 0.12), Vector2(0.07, 0.07)]), 8, 2.0), dark)
	LowPoly.part(self, LowPoly.frustum(squire + Vector3(-0.1, 1.38, 0), squire + Vector3(-0.55, 1.3, -0.1), 0.05, 0.04, 6), dark)
	# Anel no chão.
	_ring_mat = LowPoly.material(Color(AMBER, 0.5), 0.0, 2.5)
	_ring = LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-1.2, 0.03, 0), Vector3(-1.2, 0.04, 0)]),
			PackedVector2Array([Vector2(1.6, 2.6), Vector2(1.6, 2.6)]), 16, 2.0, Vector3.FORWARD), _ring_mat, "Ring")


func _process(delta: float) -> void:
	_time += delta
	var pulse := 0.5 + 0.5 * sin(_time * 6.0)
	_ring_mat.albedo_color.a = (0.25 + 0.6 * pulse) if highlight else 0.12
	_ring_mat.emission_energy_multiplier = (1.5 + 2.5 * pulse) if highlight else 0.6
