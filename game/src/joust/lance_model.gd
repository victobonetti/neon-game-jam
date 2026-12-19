extends Node3D
## Lança de justa (ADR-17, ADR-20) na paleta da Ren: coto atrás da mão (passa sob o braço),
## empunhadura em couro, vamplate de aço com aro dourado, haste afunilada em faixas
## vermelhas e brancas e ponta de aço. Origem = mão; a lança aponta para −Z.

const LENGTH := 4.55  ## da mão à ponta (alcance do ADR-17)
## Cores da equipe: faixas da haste e vamplate (padrão: Ren).
var primary := Color(0.6, 0.1, 0.12)
var secondary := Color(0.9, 0.85, 0.75)
## Brilho vermelho do ataque (ADR-17: lança baixada e vermelha), ligado por `set_attacking`.
var _attack_glow: MeshInstance3D
const LEATHER := Color(0.2, 0.12, 0.08)
const STEEL := Color(0.7, 0.72, 0.78)
const GOLD := Color(0.86, 0.68, 0.28)


func _ready() -> void:
	var red := LowPoly.material(primary)
	var white := LowPoly.material(secondary)
	var leather := LowPoly.material(LEATHER)
	var steel := LowPoly.material(STEEL, 0.85)
	var gold := LowPoly.material(GOLD, 0.7)
	# Coto traseiro e pomo.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, 0.75), Vector3(0, 0, 0.1), 0.034, 0.04, 8), red)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, 0.79), Vector3(0, 0, 0.74), 0.03, 0.045, 8), steel)
	# Empunhadura com tiras de couro.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, 0.1), Vector3(0, 0, -0.1), 0.042, 0.042, 8), leather)
	for z: float in [0.07, 0.0, -0.07]:
		LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, z + 0.008), Vector3(0, 0, z - 0.008), 0.046, 0.046, 8), steel)
	# Vamplate: cone que protege a mão, aberto para trás.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0, -0.12), Vector3(0, 0, -0.2), Vector3(0, 0, -0.38)]),
			PackedVector2Array([Vector2(0.12, 0.12), Vector2(0.095, 0.095), Vector2(0.048, 0.048)]), 10, 2.0), red, "Vamplate")
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, -0.112), Vector3(0, 0, -0.128), 0.124, 0.121, 10), steel)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, -0.3), Vector3(0, 0, -0.32), 0.07, 0.066, 10), gold)
	# Haste afunilada em faixas alternadas (lembram a espiral das lanças de torneio).
	var bands := 10
	var start := 0.38
	var end := 4.15
	for i in bands:
		var z0 := -lerpf(start, end, float(i) / bands)
		var z1 := -lerpf(start, end, float(i + 1) / bands)
		var r0 := lerpf(0.05, 0.022, float(i) / bands)
		var r1 := lerpf(0.05, 0.022, float(i + 1) / bands)
		LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, z0), Vector3(0, 0, z1), r0, r1, 8), red if i % 2 == 0 else white)
	# Colar e ponta de aço.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, -end), Vector3(0, 0, -end - 0.05), 0.03, 0.03, 8), gold)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, -end - 0.05), Vector3(0, 0, -LENGTH), 0.028, 0.002, 6), steel, "Tip")
	# Brilho do ataque: envoltório vermelho aceso ao longo da haste.
	_attack_glow = LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, -0.38), Vector3(0, 0, -LENGTH), 0.075, 0.03, 8),
			LowPoly.material(Color(1.0, 0.15, 0.1, 0.45), 0.0, 2.5), "AttackGlow")
	_attack_glow.visible = false


func set_attacking(on: bool) -> void:
	if _attack_glow != null:
		_attack_glow.visible = on
