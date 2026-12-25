extends "res://src/vehicle/bot_stub.gd"
## Boneco de teste de impacto num trenó (ADR-153): cabeça, peito, braços, corpo da moto e rodas ficam onde o
## árbitro acerta um piloto (HitZones). Balança com o golpe e pisca na cor dele.

const YELLOW := Color(1.0, 0.7, 0.1)

var _doll: Node3D
var _rock := 0.0
var _rock_side := 0.0
var _t := 0.0
var _flash := 0.0
var _glow: StandardMaterial3D
var _shell: MeshInstance3D


func _ready() -> void:
	var skin := LowPoly.material(YELLOW, 0.0, 0.0, LowPoly.Finish.PAINT)
	var black := AkiraKit.rubber()
	var steel := AkiraKit.steel()
	var bone := AkiraKit.bone()
	# Trenó: base de aço, barril acolchoado e dois rolos.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.07, 0), Vector3(0.8, 0.08, 2.0)), steel)
	for z: float in [-0.72, 0.72]:
		LowPoly.part(self, LowPoly.lathe(Vector3(-0.1, 0.34, z), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.28), Vector2(0.03, 0.31), Vector2(0.17, 0.31), Vector2(0.2, 0.28), Vector2(0.2, 0)]), 18), black)
		LowPoly.part(self, LowPoly.lathe(Vector3(-0.115, 0.34, z), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.13), Vector2(0.23, 0.13), Vector2(0.23, 0)]), 12), steel)
	for x: float in [-0.2, 0.2]:
		AkiraKit.hazard(self, Transform3D(Basis(Vector3.UP, PI * 0.5 * signf(x)), Vector3(x * 2.02, 0.07, 0)), Vector2(1.96, 0.08), 12)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.3, 0), Vector3(0.16, 0.5, 0.5)), steel)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.72, -0.92), Vector3(0, 0.72, -0.8), Vector3(0, 0.72, 0.8), Vector3(0, 0.72, 0.92)]),
			PackedVector2Array([Vector2(0.16, 0.16), Vector2(0.23, 0.23), Vector2(0.23, 0.23), Vector2(0.16, 0.16)]), 14), bone)
	for z: float in [-0.55, 0.55]:
		LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.72, z - 0.06), Vector3.BACK, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.243), Vector2(0.12, 0.243), Vector2(0.12, 0)]), 16), AkiraKit.red())
	LowPoly.fuse(self, [], AkiraKit.INK)
	# O boneco: gira a partir do quadril.
	_doll = Node3D.new()
	_doll.position = Vector3(0, 0.92, 0)
	add_child(_doll)
	var at := func(p: Vector3) -> Vector3: return p - _doll.position
	LowPoly.part(_doll, LowPoly.tube(PackedVector3Array([at.call(Vector3(0, 0.92, 0.02)), at.call(Vector3(0, 1.08, 0.01)), at.call(Vector3(0, 1.32, 0)), at.call(Vector3(0, 1.42, 0))]),
			PackedVector2Array([Vector2(0.16, 0.12), Vector2(0.15, 0.12), Vector2(0.21, 0.14), Vector2(0.1, 0.09)]), 14), skin)
	LowPoly.part(_doll, LowPoly.tube(PackedVector3Array([at.call(Vector3(0, 1.38, 0)), at.call(Vector3(0, 1.48, -0.03))]), PackedVector2Array([Vector2(0.055, 0.055), Vector2(0.055, 0.055)]), 10), black)
	var head := PackedVector2Array()
	for k in 11:
		var a := PI * k / 10.0
		head.append(Vector2(-cos(a) * 0.17, sin(a) * 0.15))
	LowPoly.part(_doll, LowPoly.lathe(at.call(HitZones.HELMET_CENTER + Vector3(0, 0.02, 0)), Vector3.UP, head, 18), skin)
	# Marcas de alvo: preto e branco, nos dois lados da cabeça, no peito e nas costas.
	for mark: Array in [[Vector3(-0.15, 1.57, -0.08), Vector3.LEFT, 0.055], [Vector3(0.15, 1.57, -0.08), Vector3.RIGHT, 0.055], [Vector3(0, 1.25, -0.142), Vector3.FORWARD, 0.1], [Vector3(0, 1.25, 0.142), Vector3.BACK, 0.1]]:
		var out: Vector3 = mark[1]
		for ring: Array in [[1.0, black, 0.0], [0.72, bone, 0.004], [0.36, AkiraKit.red(), 0.008]]:
			var r: float = float(mark[2]) * float(ring[0])
			LowPoly.part(_doll, LowPoly.lathe(at.call(mark[0]) + out * float(ring[2]), out, PackedVector2Array([Vector2(-0.02, r), Vector2(0.004, r), Vector2(0.004, 0)]), 16), ring[1])
	for side: float in [-1.0, 1.0]:
		var shoulder: Vector3 = at.call(Vector3(0.23 * side, 1.33, 0.0))
		var elbow: Vector3 = at.call(Vector3(0.33 * side, 1.12, -0.12))
		var hand: Vector3 = at.call(Vector3(0.28 * side, 1.02, -0.4))
		LowPoly.part(_doll, LowPoly.tube(PackedVector3Array([shoulder, elbow]), PackedVector2Array([Vector2(0.06, 0.06), Vector2(0.048, 0.048)]), 10), skin)
		LowPoly.part(_doll, LowPoly.tube(PackedVector3Array([elbow, hand]), PackedVector2Array([Vector2(0.048, 0.048), Vector2(0.036, 0.036)]), 10), skin)
		LowPoly.part(_doll, LowPoly.box(elbow, Vector3.ONE * 0.09), black)
		LowPoly.part(_doll, LowPoly.box(hand, Vector3(0.07, 0.08, 0.1)), black)
		var hip: Vector3 = at.call(Vector3(0.13 * side, 0.95, 0.02))
		var knee: Vector3 = at.call(Vector3(0.3 * side, 0.8, -0.36))
		var foot: Vector3 = at.call(Vector3(0.3 * side, 0.36, -0.12))
		LowPoly.part(_doll, LowPoly.tube(PackedVector3Array([hip, knee]), PackedVector2Array([Vector2(0.08, 0.08), Vector2(0.062, 0.062)]), 10), skin)
		LowPoly.part(_doll, LowPoly.tube(PackedVector3Array([knee, foot]), PackedVector2Array([Vector2(0.062, 0.062), Vector2(0.045, 0.045)]), 10), skin)
		LowPoly.part(_doll, LowPoly.box(knee, Vector3.ONE * 0.11), black)
		LowPoly.part(_doll, LowPoly.box(foot + Vector3(0, -0.04, -0.05), Vector3(0.1, 0.08, 0.24)), black)
	LowPoly.fuse(_doll, [], AkiraKit.INK)
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shell = AkiraKit.light(_doll, LowPoly.tube(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, 0.4, 0), Vector3(0, 0.84, -0.06)]), PackedVector2Array([Vector2(0.2, 0.17), Vector2(0.26, 0.2), Vector2(0.15, 0.15)]), 12), _glow)
	_shell.visible = false


func knock(amount: float, side: float = 0.0) -> void:
	_rock = minf(1.0, _rock + 0.35 + amount * 0.5)
	_rock_side = side
	_t = 0.0


func flash(color: Color, strength: float = 1.0) -> void:
	_glow.albedo_color = Color(color, 0.7 * strength)
	_flash = 0.12


func _process(delta: float) -> void:
	_flash -= delta
	_shell.visible = _flash > 0.0
	if _rock <= 0.001:
		return
	_t += delta
	_rock *= exp(-2.6 * delta)
	_doll.rotation = Vector3(cos(_t * 15.0) * 0.55, 0.0, sin(_t * 13.0) * 0.35 * (_rock_side if _rock_side != 0.0 else 1.0)) * _rock
