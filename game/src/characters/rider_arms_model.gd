extends Node3D
## Braços do piloto em primeira pessoa (ADR-20, ADR-24), na paleta da Ren (Legado/ren.webp):
## - direito: manga do casaco vermelho com faixas brancas e luva preta fechada no guidão;
## - esquerdo: braço de armadura (ombreira, cotoveleira, braçal em lâminas e manopla
##   articulada) segurando a lança ao lado da moto.
## Coordenadas da moto: origem no chão, −Z à frente, +X à direita.

const COAT := Color(0.6, 0.11, 0.12)
const STRIPE := Color(0.91, 0.86, 0.76)
const GLOVE := Color(0.08, 0.08, 0.1)
const STEEL := Color(0.66, 0.68, 0.74)
const STEEL_DARK := Color(0.34, 0.35, 0.4)
const AMBER := Color(1.0, 0.62, 0.2)

## Onde a mão esquerda fecha na lança e para onde a lança aponta (ADR-20: ao lado da moto).
const LANCE_GRIP := Vector3(-0.5, 0.9, -0.46)
const LANCE_DIRECTION := Vector3(-0.04, 0.02, -1.0)

## Punho direito do guidão (igual a bike_cockpit_model.gd).
const RIGHT_GRIP_START := Vector3(0.3, 0.955, -0.58)
const RIGHT_GRIP_END := Vector3(0.42, 0.945, -0.555)


## Braço esquerdo da lança; some quando a pistola está na mão (ADR-46).
var left_arm: Node3D
## Braço esquerdo erguido segurando a pistola (ADR-46): mão em GUN_HAND, à vista.
var gun_arm: Node3D
const GUN_HAND := Vector3(-0.2, 1.24, -0.55)


func _ready() -> void:
	_right_arm()
	_left_arm()
	_gun_arm()


func set_gun_drawn(drawn: bool) -> void:
	left_arm.visible = not drawn
	gun_arm.visible = drawn


## Braço estendido para a frente, na altura do peito, com a mão fechada na empunhadura.
func _gun_arm() -> void:
	gun_arm = Node3D.new()
	gun_arm.name = "GunArm"
	gun_arm.visible = false
	add_child(gun_arm)
	var steel := LowPoly.material(STEEL, 0.85)
	var steel_dark := LowPoly.material(STEEL_DARK, 0.7)
	var shoulder := Vector3(-0.24, 1.2, 0.15)
	var elbow := Vector3(-0.3, 1.06, -0.2)
	var wrist := GUN_HAND + Vector3(0.0, -0.03, 0.08)
	LowPoly.part(gun_arm, LowPoly.tube(PackedVector3Array([shoulder, elbow]), PackedVector2Array([Vector2(0.08, 0.075), Vector2(0.068, 0.065)]), 8, 2.4), steel)
	LowPoly.part(gun_arm, LowPoly.frustum(elbow, wrist, 0.064, 0.052, 8), steel_dark)
	LowPoly.part(gun_arm, LowPoly.box(GUN_HAND + Vector3(0, -0.04, 0.02), Vector3(0.07, 0.08, 0.08)), steel)


func _right_arm() -> void:
	var coat := LowPoly.material(COAT)
	var stripe := LowPoly.material(STRIPE)
	var glove := LowPoly.material(GLOVE)
	var shoulder := Vector3(0.22, 1.18, 0.14)
	var elbow := Vector3(0.31, 1.0, -0.18)
	var wrist := Vector3(0.36, 0.975, -0.48)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([shoulder, elbow, wrist]),
			PackedVector2Array([Vector2(0.07, 0.065), Vector2(0.06, 0.055), Vector2(0.045, 0.04)]), 8, 2.2), coat, "RightSleeve")
	# Faixas brancas duplas na manga (lado de fora) e punho escuro.
	for offset: float in [0.0, 0.022]:
		var lift := Vector3(0.0, offset, 0.0)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([shoulder + Vector3(0.068, 0.0, 0) + lift, elbow + Vector3(0.058, 0, 0) + lift,
				wrist + Vector3(0.044, 0, 0) + lift]), PackedVector2Array([Vector2(0.006, 0.008), Vector2(0.006, 0.008), Vector2(0.006, 0.007)]),
				4, 2.0), stripe)
	LowPoly.part(self, LowPoly.frustum(wrist + Vector3(0, 0, 0.03), wrist - Vector3(0, 0, 0.01), 0.05, 0.047, 8), glove)
	_closed_hand(glove, RIGHT_GRIP_START.lerp(RIGHT_GRIP_END, 0.5), (RIGHT_GRIP_END - RIGHT_GRIP_START).normalized(), 0.034,
			wrist, Vector3.UP, 1.0)


func _left_arm() -> void:
	var arm := Node3D.new()
	arm.name = "LeftArm"
	add_child(arm)
	left_arm = arm
	var steel := LowPoly.material(STEEL, 0.85)
	var steel_dark := LowPoly.material(STEEL_DARK, 0.7)
	var coat := LowPoly.material(COAT)
	var amber := LowPoly.material(AMBER, 0.0, 1.8)
	var direction := LANCE_DIRECTION.normalized()
	var shoulder := Vector3(-0.24, 1.2, 0.15)
	var elbow := Vector3(-0.47, 1.02, 0.03)
	var wrist := LANCE_GRIP - direction * 0.1 + Vector3(0, 0.035, 0)
	# Braço (rerebrace): placa de aço sobre a manga vermelha.
	LowPoly.part(arm, LowPoly.tube(PackedVector3Array([shoulder, elbow]), PackedVector2Array([Vector2(0.08, 0.075), Vector2(0.068, 0.065)]),
			8, 2.4), steel, "LeftRerebrace")
	# Cotoveleira: concha e asa externa.
	var elbow_cap := elbow + Vector3(-0.02, 0.01, 0.02)
	LowPoly.part(arm, LowPoly.tube(PackedVector3Array([elbow_cap + Vector3(0, 0, 0.06), elbow_cap, elbow_cap - Vector3(0, 0, 0.06)]),
			PackedVector2Array([Vector2(0.03, 0.03), Vector2(0.085, 0.08), Vector2(0.03, 0.03)]), 8, 2.0), steel)
	LowPoly.part(arm, LowPoly.box(elbow_cap + Vector3(-0.07, 0.0, 0.0), Vector3(0.012, 0.11, 0.12), Basis(Vector3.FORWARD, deg_to_rad(12.0))), steel_dark)
	# Braçal em três lâminas sobrepostas, cada uma mais larga na frente.
	for i in 3:
		var a := elbow.lerp(wrist, float(i) / 3.0 - 0.02)
		var b := elbow.lerp(wrist, float(i + 1) / 3.0 + 0.04)
		var r := lerpf(0.066, 0.052, float(i) / 2.0)
		LowPoly.part(arm, LowPoly.frustum(a, b, r * 0.92, r * 1.05, 8), steel if i != 1 else steel_dark)
	# Luz âmbar no braçal (detalhe cyberpunk da arte conceitual) e friso vermelho no punho.
	var mid := elbow.lerp(wrist, 0.5)
	LowPoly.part(arm, LowPoly.box(mid + Vector3(0.0, 0.062, 0.0), Vector3(0.03, 0.012, 0.05), Basis.looking_at(wrist - elbow, Vector3.UP)), amber)
	LowPoly.part(arm, LowPoly.frustum(wrist + direction * -0.01, wrist + direction * 0.015, 0.056, 0.056, 8), coat)
	# Manopla: punho alargado, dorso em lâminas e dedos articulados fechados na lança.
	LowPoly.part(arm, LowPoly.frustum(wrist, wrist + direction * 0.05, 0.052, 0.066, 8), steel)
	_closed_hand(steel, LANCE_GRIP, direction, 0.046, wrist, Vector3(-0.35, 1.0, 0.0).normalized(), 1.0, steel_dark, arm)


## Mão fechada em volta de um cabo (guidão ou lança).
## `axis`: direção do cabo; `radius`: raio do cabo + espessura da luva; `back`: para onde fica o dorso.
func _closed_hand(material: Material, center: Vector3, axis: Vector3, radius: float, wrist: Vector3,
		back: Vector3, scale_factor: float, accent: Material = null, parent: Node3D = null) -> void:
	if parent == null:
		parent = self
	var side := axis.cross(back).normalized()
	var up := back.normalized()
	# Dorso da mão sobre o cabo.
	var palm_center := center + up * (radius + 0.012)
	var frame := Basis(side, up, side.cross(up))
	LowPoly.part(parent, LowPoly.box(palm_center, Vector3(0.095, 0.03, 0.085) * scale_factor, frame), material)
	if accent != null:
		LowPoly.part(parent, LowPoly.box(palm_center + up * 0.018, Vector3(0.07, 0.008, 0.05), frame), accent)
	# Ligação punho → dorso.
	LowPoly.part(parent, LowPoly.frustum(wrist, palm_center, 0.04 * scale_factor, 0.035 * scale_factor, 6), material)
	# Quatro dedos enrolados em volta do cabo, do dorso por cima até embaixo.
	for i in 4:
		var along := axis * (float(i) - 1.5) * 0.022
		var finger := PackedVector3Array()
		var finger_radii := PackedVector2Array()
		for angle_deg: float in [80.0, 20.0, -45.0, -110.0]:
			var a := deg_to_rad(angle_deg)
			finger.append(center + along + (up * sin(a) + side * cos(a)) * (radius + 0.006))
			finger_radii.append(Vector2(0.0105, 0.0095))
		LowPoly.part(parent, LowPoly.tube(finger, finger_radii, 5, 2.0, axis), material)
	# Polegar fechando por baixo do outro lado.
	var thumb_root := center - axis * 0.055 + side * -0.02 + up * 0.01
	LowPoly.part(parent, LowPoly.tube(PackedVector3Array([thumb_root, center - axis * 0.03 - side * (radius + 0.004) - up * 0.01,
			center - axis * 0.01 - up * (radius + 0.002)]), PackedVector2Array([Vector2(0.014, 0.012), Vector2(0.012, 0.011), Vector2(0.01, 0.01)]),
			5, 2.0, axis), material)
