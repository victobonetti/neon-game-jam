class_name RockOutline
extends RefCounted
## O contorno da rocha entre os túneis da LINHA ZERO (ADR-166), tirado das mesmas contas que seguram a moto
## (`NetField.room_at` e a borda de dentro da pista): a parede que se vê é a parede em que se bate.

const CELL := 1.0


## Voltas fechadas, com o lado livre à esquerda de quem anda.
static func trace(track: RingTrack, field: NetField, box: Rect2) -> Array[PackedVector2Array]:
	var nx := int(box.size.x / CELL) + 1
	var nz := int(box.size.y / CELL) + 1
	var v := PackedFloat32Array()
	v.resize(nx * nz)
	for j in nz:
		for i in nx:
			var p := box.position + Vector2(i, j) * CELL
			v[j * nx + i] = maxf(track.project(Vector3(p.x, 0.0, p.y)).y + track.half_width, field.room_at(p)) + 0.0001
	var next := {}  # aresta → [aresta seguinte, ponto]
	for j in nz - 1:
		for i in nx - 1:
			var c := [v[j * nx + i], v[j * nx + i + 1], v[(j + 1) * nx + i + 1], v[(j + 1) * nx + i]]
			var spots := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var ids := [[i, j, 0], [i + 1, j, 1], [i, j + 1, 0], [i, j, 1]]
			var enter := []
			var leave := []
			for e in 4:
				var a: float = c[e]
				var b: float = c[(e + 1) % 4]
				if (a > 0.0) == (b > 0.0):
					continue
				var at: Vector2 = box.position + (spots[e] as Vector2).lerp(spots[(e + 1) % 4], a / (a - b)) * CELL
				var key: int = (ids[e][1] * nx + ids[e][0]) * 2 + ids[e][2]
				if a > 0.0:
					leave.append([key, at])
				else:
					enter.append([key, at])
			for k in enter.size():
				next[enter[k][0]] = [leave[k][0], enter[k][1]]
	var out: Array[PackedVector2Array] = []
	while not next.is_empty():
		var key: int = next.keys()[0]
		var line := PackedVector2Array()
		while next.has(key):
			var step: Array = next[key]
			next.erase(key)
			line.append(step[1])
			key = step[0]
		if line.size() > 8:
			out.append(_even(line))
	return out


## Pontos a cada ~0,8 m, para seguir a curva sem degraus da grade.
static func _even(line: PackedVector2Array) -> PackedVector2Array:
	var soft := line.duplicate()  # tira o tremido da interpolação
	for i in line.size():
		soft[i] = line[i] * 0.5 + (line[i - 1] + line[(i + 1) % line.size()]) * 0.25
	line = soft
	var total := 0.0
	for i in line.size():
		total += line[i].distance_to(line[(i + 1) % line.size()])
	var n := maxi(8, roundi(total / 0.8))
	var out := PackedVector2Array()
	var walked := 0.0
	var i := 0
	for k in n:
		var want := total * k / n
		while walked + line[i % line.size()].distance_to(line[(i + 1) % line.size()]) < want:
			walked += line[i % line.size()].distance_to(line[(i + 1) % line.size()])
			i += 1
		var a := line[i % line.size()]
		var b := line[(i + 1) % line.size()]
		out.append(a.move_toward(b, want - walked))
	return out
