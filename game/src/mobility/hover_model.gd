extends "res://src/characters/rival_model.gd"
## A moto sem rodas do PLANADOR (ADR-181): a mesma carenagem e o mesmo piloto, em cima de duas placas que a
## seguram no ar, com uma forquilha de lâminas na frente e uma turbina atrás.

const LIFT := 0.24  ## m acima de onde ela ficaria com rodas
const BOB := 0.03

var _float_t := randf() * TAU


func _bike(white: Material, blue: Material, gold: Material, rubber: Material, steel: Material) -> void:
	var dark := LowPoly.material(Color(0.13, 0.13, 0.155), 0.55)
	var plastic := LowPoly.material(Color(0.035, 0.035, 0.045))
	var glow := LowPoly.material(team_glow(palette.blue), 0.0, 2.6)
	_front = _group(self)
	_slider = _group(self)
	_swing = _group(self)
	BikeParts.engine(self, steel, dark, gold)
	BikeParts.radiator(self, Vector3(0, 0.52, -0.33), Vector2(0.3, 0.26), steel, plastic, 0.25)
	_fairing(white, blue, gold, plastic, steel)
	_tail(white, blue, plastic, steel, dark)
	_lights(plastic, steel)
	_controls(blue, plastic, rubber, steel)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.13, 0.7, -0.62), Vector3(side * 0.19, 0.55, -1.05), Vector3(side * 0.22, 0.48, -1.5), Vector3(side * 0.22, 0.47, -1.72)]),
				PackedVector2Array([Vector2(0.05, 0.045), Vector2(0.042, 0.038), Vector2(0.034, 0.03), Vector2(0.03, 0.026)]), 8), steel)
		LowPoly.painted(LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-2.02, 0.4), Vector2(-1.86, 0.64), Vector2(-1.52, 0.6), Vector2(-1.42, 0.48), Vector2(-1.56, 0.33), Vector2(-1.9, 0.29)]), 0.04, 0.012,
				Transform3D(LowPoly.SIDE, Vector3(side * 0.25, 0, 0))), blue))
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.276, 0.46, -1.7), Vector3(0.008, 0.02, 0.4)), glow)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.1, 0.72, 0.42), Vector3(side * 0.14, 0.5, 0.6), Vector3(side * 0.15, 0.33, 0.72)]), PackedVector2Array([Vector2(0.035, 0.05), Vector2(0.032, 0.045), Vector2(0.03, 0.04)]), 8), steel)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.49, -1.42), Vector3(0.46, 0.03, 0.05)), steel)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.46, -0.72), Vector3(0.1, 0.26, 0.12), Basis(Vector3.RIGHT, 0.35)), dark)
	for pad: Array in [[Vector3(0, 0.3, -0.8), Vector3(0.36, 0.08, 0.56)], [Vector3(0, 0.3, 0.78), Vector3(0.42, 0.09, 0.62)]]:
		var at: Vector3 = pad[0]
		var big: Vector3 = pad[1]
		LowPoly.part(self, LowPoly.box(at, big), dark)
		LowPoly.part(self, LowPoly.box(at + Vector3.UP * 0.045, Vector3(big.x * 0.8, 0.03, big.z * 0.86)), steel)
		LowPoly.part(self, LowPoly.box(at - Vector3.UP * (big.y * 0.5 + 0.005), Vector3(big.x * 0.82, 0.012, big.z * 0.86)), glow)
		for side: float in [-1.0, 1.0]:
			LowPoly.part(self, LowPoly.box(at + Vector3(side * big.x * 0.5, 0, 0), Vector3(0.012, 0.022, big.z * 0.9)), glow)
	# Turbina no lugar da roda de trás.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.55, 0.45), Vector3.BACK, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.1), Vector2(0.12, 0.145), Vector2(0.4, 0.15), Vector2(0.62, 0.115), Vector2(0.62, 0.095), Vector2(0.55, 0.09), Vector2(0.55, 0)]), 16), steel)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.55, 1.01), Vector3.BACK, PackedVector2Array([Vector2(0, 0.085), Vector2(0.012, 0.06), Vector2(0.016, 0)]), 14), glow)
	_scrape = ImpactFx.sparks(self, Vector3(0.34, 0.12, 0.2))
	_scrape.visible = false  # nada raspa no chão
	_flames = LowPoly.part(self, _exhaust_flames(), LowPoly.material(Color(1.0, 0.62, 0.22), 0.0, 3.0))
	_flames.position = Vector3(0, 0.77, 1.05)
	_flames.visible = false


func _process(delta: float) -> void:
	super(delta)
	_float_t += delta
	transform.origin += transform.basis.y.normalized() * (LIFT + BOB * sin(_float_t * 2.3))
	_shadow.transform = transform.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3.UP * 0.06)
