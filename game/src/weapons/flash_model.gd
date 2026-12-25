class_name FlashModel
extends Node3D
## A granada de luz (ADR-142): uma lata de metal gasto com tampas vermelhas, janelas de vidro aceso, alavanca,
## argola e adesivos. O corpo segue o cabo das outras armas de fogo, e a mão fecha em volta dele.
## `loaded` falso: a mão está vazia. `flying`: sem alavanca nem argola, com o vidro mais forte.

const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)
const GRIP_TILT := -0.26
const MUZZLE := Vector3(0.0, 0.05, -0.02)
const LIGHT := Color(1.0, 0.94, 0.72)

var loaded := true:
	set(value):
		loaded = value
		if _body != null:
			_body.visible = value
var flying := false
var _body: Node3D
var _away := 0.0


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	var steel := AkiraKit.steel()
	var worn := AkiraKit.worn()
	var red := AkiraKit.red()
	var glass := AkiraKit.neon(LIGHT, 3.4 if flying else 2.0)
	var up := Vector3.UP
	LowPoly.part(_body, LowPoly.lathe(Vector3(0, -0.078, 0), up, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.024), Vector2(0.006, 0.029), Vector2(0.022, 0.029), Vector2(0.026, 0.025)]), 12), red)
	LowPoly.part(_body, LowPoly.lathe(Vector3(0, -0.054, 0), up, PackedVector2Array([Vector2(0, 0.0245), Vector2(0.1, 0.0245)]), 12), worn)
	LowPoly.part(_body, LowPoly.lathe(Vector3(0, 0.03, 0), up, PackedVector2Array([Vector2(0, 0.021), Vector2(0.052, 0.021)]), 12), glass)
	for k in 6:  # grade em volta do vidro
		var a := TAU * k / 6.0
		LowPoly.part(_body, LowPoly.box(Vector3(cos(a) * 0.0255, 0.056, sin(a) * 0.0255), Vector3(0.006, 0.056, 0.007), Basis(up, -a)), steel)
	LowPoly.part(_body, LowPoly.lathe(Vector3(0, 0.028, 0), up, PackedVector2Array([Vector2(0, 0.0245), Vector2(0.001, 0.0295), Vector2(0.007, 0.0295), Vector2(0.008, 0.021)]), 12), steel)
	LowPoly.part(_body, LowPoly.lathe(Vector3(0, 0.08, 0), up, PackedVector2Array([Vector2(0, 0.021), Vector2(0, 0.03), Vector2(0.012, 0.03), Vector2(0.018, 0.024), Vector2(0.019, 0.012), Vector2(0.03, 0.011), Vector2(0.031, 0)]), 12), red)
	AkiraKit.hazard(_body, Transform3D(Basis.IDENTITY, Vector3(0, 0.014, 0.0248)), Vector2(0.03, 0.011), 4)
	AkiraKit.label(_body, Transform3D(Basis(up, PI), Vector3(0, -0.012, -0.0248)), Vector2(0.028, 0.034), 4)
	AkiraKit.pill(_body, Transform3D(Basis(up, PI * 0.5), Vector3(0.0252, -0.01, 0)), 0.024)
	if not flying:
		LowPoly.part(_body, LowPoly.tube(PackedVector3Array([Vector3(0, 0.1, 0.004), Vector3(0, 0.104, 0.026), Vector3(0, 0.09, 0.037), Vector3(0, 0.0, 0.036)]),
				PackedVector2Array([Vector2(0.008, 0.0025), Vector2(0.008, 0.0025), Vector2(0.008, 0.0025), Vector2(0.006, 0.002)]), 6, 3.0, Vector3.RIGHT), steel)
		var ring := PackedVector3Array()
		var thin := PackedVector2Array()
		for k in 13:
			var a := TAU * k / 12.0
			ring.append(Vector3(-0.022 + cos(a) * 0.014, 0.1 + sin(a) * 0.014, 0.0))
			thin.append(Vector2(0.0018, 0.0018))
		LowPoly.part(_body, LowPoly.tube(ring, thin, 5), AkiraKit.yellow())
	LowPoly.fuse(_body, [], AkiraKit.INK)
	if not flying:
		_body.transform = Transform3D(Basis(Vector3.RIGHT, GRIP_TILT), GRIP_CENTER)
	_body.visible = loaded


func kick() -> void:
	_away = 0.8
	_body.visible = false


func _process(delta: float) -> void:
	if _away > 0.0:
		_away -= delta
		_body.visible = loaded and _away <= 0.0
