extends "res://src/weapons/void_axe_model.gd"
## Machado do Antípoda (ADR-115, ADR-169): duas lâminas de chapa de trem, serradas e enferrujadas, com o gume em
## brasa, na ponta de um poste.

const EMBER := Color(1.0, 0.36, 0.06)
const SIZE := 1.7  ## vezes o do jogador


func _init() -> void:
	tint = EMBER
	twin = true


func _ready() -> void:
	super()
	_heart_mat.set_shader_parameter("deep", Vector3(1.0, 0.16, 0.02))
	_heart_mat.set_shader_parameter("bright", Vector3(1.0, 0.62, 0.25))
	_shell_mat.set_shader_parameter("veil_color", Vector3(1.0, 0.3, 0.04))
	_edge.scale = Vector3(1.04, 0.7, 1.04)
	var plate := LowPoly.material(Color(0.6, 0.52, 0.42), 0.0, 0.0, LowPoly.Finish.RUST)
	var steel := LowPoly.material(Color(0.45, 0.4, 0.36), 0.1, 0.0, LowPoly.Finish.RUST)
	var iron := Node3D.new()
	iron.position = _edge.position
	_body.add_child(iron)
	for turn: float in [0.0, PI]:
		var outline := PackedVector2Array([Vector2(0.05, 0.12), Vector2(0.3, 0.26)])
		for i in 9:  # o gume, com dentes comidos
			var a := lerpf(1.15, -1.15, i / 8.0)
			var r := RADIUS * (0.93 if i % 3 != 1 else 0.82)
			outline.append(Vector2(cos(a), sin(a)) * r)
		outline.append_array([Vector2(0.3, -0.26), Vector2(0.05, -0.12)])
		outline.reverse()
		LowPoly.part(iron, LowPoly.plate(outline, 0.07, 0.02, Transform3D(Basis(Vector3.BACK, turn) * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)), plate)
		for at: Vector2 in [Vector2(0.24, 0.1), Vector2(0.24, -0.1), Vector2(0.44, 0.0)]:
			for face: float in [-1.0, 1.0]:
				LowPoly.part(iron, LowPoly.bolt(Basis(Vector3.BACK, turn) * Vector3(at.x, face * 0.036, at.y), Vector3.UP * face, 0.03, 0.018), steel)
	LowPoly.part(iron, LowPoly.box(Vector3.ZERO, Vector3(0.2, 0.12, 0.3)), steel)
	LowPoly.fuse(iron, [], Color(0.05, 0.03, 0.02))


## `reach`: m da mão à ponta, já no tamanho do robô.
func set_reach(reach: float) -> void:
	length = reach / SIZE


func pose(hand: Vector3, dir: Vector3) -> void:
	transform = Transform3D(grip_basis(dir).scaled_local(Vector3.ONE * SIZE), hand)
