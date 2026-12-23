class_name LimbIk
extends RefCounted
## Dois ossos resolvidos por ângulo (ombro, cotovelo, punho ou quadril, joelho, tornozelo).
## As mesmas contas estão em tools/personagens/receitas.py: é o que casa a escultura com o esqueleto.


## Onde fica a junta do meio, dobrando para o lado de `pole`.
static func middle(a: Vector3, c: Vector3, len_a: float, len_b: float, pole: Vector3) -> Vector3:
	var to := c - a
	var dist := clampf(to.length(), absf(len_a - len_b) + 0.001, len_a + len_b - 0.001)
	var axis := to.normalized()
	var along := (len_a * len_a - len_b * len_b + dist * dist) / (2.0 * dist)
	var height := sqrt(maxf(len_a * len_a - along * along, 0.0))
	var bend := pole - axis * pole.dot(axis)
	bend = bend.normalized() if bend.length() > 0.0001 else Vector3.DOWN
	return a + axis * along + bend * height


static func bend_of(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var axis := (c - a).normalized()
	var off := (b - a) - axis * (b - a).dot(axis)
	return off.normalized() if off.length() > 0.0001 else Vector3.DOWN


## Referencial de um osso: origem em `a`, −Z de `a` para `b`, Y para o lado da dobra.
static func frame(a: Vector3, b: Vector3, bend: Vector3) -> Transform3D:
	var z := (a - b).normalized()
	var y := bend - z * bend.dot(z)
	y = y.normalized() if y.length() > 0.0001 else Vector3.UP
	return Transform3D(Basis(y.cross(z), y, z), a)


## O ponto mais perto de `to` que o membro alcança a partir de `from`.
static func reach(from: Vector3, to: Vector3, len_a: float, len_b: float) -> Vector3:
	var d := to - from
	return from + d.normalized() * clampf(d.length(), absf(len_a - len_b) + 0.002, len_a + len_b - 0.002)


## Gira o espaço em volta de um ponto.
static func about(point: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, point - turn * point)
