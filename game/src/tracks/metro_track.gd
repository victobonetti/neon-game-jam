class_name MetroTrack
extends PathTrack
## LINHA ZERO (ADR-164): o corredor de um metrô abandonado, riscado como um mapa de metrô (ADR-166), com quinas
## de 45° e 90°, e túneis por dentro. Pista chata e estreita (12 m), com muro dos dois lados e teto baixo. O
## miolo é rocha: só os túneis (`MetroField`) passam por ele.

const HALF_WIDTH := 6.0
const CEILING := 5.4  ## m
const SAMPLE := 0.6  ## m entre as amostras de uma linha de tiro
const SAMPLES_MAX := 48
const CORNERS: PackedVector3Array = [Vector3(-74, -24, 20), Vector3(-52, -46, 20), Vector3(-10, -46, 20), Vector3(10, -26, 20), Vector3(46, -26, 18),
		Vector3(62, -42, 18), Vector3(92, -42, 20), Vector3(92, 20, 22), Vector3(56, 56, 22), Vector3(9, 56, 18), Vector3(-13, 34, 18), Vector3(-74, 34, 22)]


func _init() -> void:
	super(CORNERS, 0, 454.0, HALF_WIDTH, HALF_WIDTH, 0.0)
	field = MetroField.new(self)
	walled = true
	ceiling = CEILING
	walls = [Vector2(111.0, 170.0), Vector2(284.0, 352.0)]  # entre um portão do trem e o outro (ADR-172)
	wall_from = 3.55
	wall_radius = 2.0
	wall_taper = 14.0


## Cabe alguém (ou uma bala) aqui?
func is_free(p: Vector3) -> bool:
	if p.y < 0.0 or p.y > CEILING:
		return false
	var x := project(p).y
	if x > HALF_WIDTH or x > wall_from and wall_point(p).z < -0.02:
		return false
	return x >= -HALF_WIDTH or (field as MetroField).is_open(p.x, p.z, 0.0)


func blocks(from: Vector3, to: Vector3) -> bool:
	var n := clampi(ceili(from.distance_to(to) / SAMPLE), 1, SAMPLES_MAX)
	for k in range(1, n + 1):
		if not is_free(from.lerp(to, float(k) / n)):
			return true
	return false


## O último ponto livre no caminho de `from` a `to`.
func clip(from: Vector3, to: Vector3) -> Vector3:
	var n := clampi(ceili(from.distance_to(to) / 0.3), 1, SAMPLES_MAX * 2)
	var last := from
	for k in range(1, n + 1):
		var p := from.lerp(to, float(k) / n)
		if not is_free(p):
			return last
		last = p
	return to


## Quem ia de `from` para `to` a `margin` m dos muros. Quem está no corredor fica no corredor, a não ser na
## boca de um túnel: a rocha do meio nunca é atravessada.
func keep(from: Vector3, to: Vector3, margin: float) -> Vector3:
	var at := project(to)
	var side := outward(at.x)
	var outer := HALF_WIDTH - margin
	if at.y > outer:
		return to + side * (outer - at.y)
	var inside := project(from).y < -HALF_WIDTH
	if not inside and at.y < -outer and field.guarded(at.x):
		return to + side * (-outer - at.y)
	if at.y < -HALF_WIDTH or inside and field.guarded(at.x):
		return field.confine(to, margin)
	return to


## Para onde o muro (ou o chão, ou o teto) empurra quem bateu nele indo de `from` a `to`.
func wall_normal(from: Vector3, to: Vector3) -> Vector3:
	var w := wall_point(to)
	if w.z < 0.05:
		return surface_normal(w.x, w.y)
	if to.y < 0.0:
		return Vector3.UP
	if to.y > CEILING:
		return Vector3.DOWN
	var back := keep(from, to, 0.0) - to
	back.y = 0.0
	if back.length() > 0.001:
		return back.normalized()
	var way := from - to
	way.y = 0.0
	return way.normalized() if way.length() > 0.001 else Vector3.UP
