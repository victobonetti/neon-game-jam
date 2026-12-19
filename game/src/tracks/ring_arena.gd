extends Node3D
## Greybox do Coliseu em anel (ADR-16), gerado a partir de RingTrack.
## Faixas no chão e pilares dão referência de velocidade. Sem arte final (M4).

const SEGMENTS := 240
const COLUMNS := 28
const STRIPE_LENGTH := 10.0

var track: RingTrack


func build(p_track: RingTrack) -> void:
	track = p_track
	_build_floor()
	_build_walls()
	_build_pillars()
	_build_center_tower()


func _build_floor() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := track.length()
	for i in SEGMENTS:
		var s0 := length * i / SEGMENTS
		var s1 := length * (i + 1) / SEGMENTS
		for j in COLUMNS:
			var x0 := lerpf(-track.half_width, track.half_width, float(j) / COLUMNS)
			var x1 := lerpf(-track.half_width, track.half_width, float(j + 1) / COLUMNS)
			var color := _floor_color(s0, x0)
			for corner: Vector2 in [Vector2(s0, x0), Vector2(s1, x0), Vector2(s1, x1), Vector2(s0, x0), Vector2(s1, x1), Vector2(s0, x1)]:
				st.set_color(color)
				st.set_normal(track.surface_normal(corner.x, corner.y))
				st.add_vertex(track.to_world(corner.x, corner.y))
	_add_mesh(st.commit())


func _floor_color(s: float, x: float) -> Color:
	var stripe := int(floor(s / STRIPE_LENGTH)) % 2 == 0
	var base := Color(0.16, 0.16, 0.22) if stripe else Color(0.12, 0.12, 0.17)
	if x > track.bank_start:
		base = base.lerp(Color(0.55, 0.28, 0.12), 0.55)  # parede inclinada em laranja
	if absf(x) < 0.5:
		base = Color(0.85, 0.8, 0.6)  # linha central
	if absf(x) > track.half_width - 1.0:
		base = Color(0.8, 0.15, 0.15) if stripe else Color(0.9, 0.9, 0.9)  # zebras
	return base


func _build_walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := track.length()
	for i in SEGMENTS:
		var s0 := length * i / SEGMENTS
		var s1 := length * (i + 1) / SEGMENTS
		for side: float in [-1.0, 1.0]:
			var x := side * track.half_width
			# Muro interno baixo (meio-fio): dá para ver o rival vindo pelo outro lado do anel (M2).
			var height := 0.5 if side < 0.0 else 2.5
			var color := Color(0.3, 0.28, 0.36) if i % 2 == 0 else Color(0.24, 0.22, 0.3)
			var a := track.to_world(s0, x)
			var b := track.to_world(s1, x)
			var up := Vector3.UP * height
			var normal := -track.outward(s0) * side
			for v: Vector3 in [a, b, b + up, a, b + up, a + up]:
				st.set_color(color)
				st.set_normal(normal)
				st.add_vertex(v)
	_add_mesh(st.commit())


func _build_pillars() -> void:
	var pillar := BoxMesh.new()
	pillar.size = Vector3(1.2, 14.0, 1.2)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.35, 0.3, 0.38)
	var lamp := BoxMesh.new()
	lamp.size = Vector3(1.6, 0.6, 1.6)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.6, 0.3)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var count := 48
	for i in count:
		var s := track.length() * i / count
		var base := track.to_world(s, track.half_width + 1.5)
		var column := MeshInstance3D.new()
		column.mesh = pillar
		column.material_override = stone
		column.position = base + Vector3.UP * 7.0
		add_child(column)
		var light := MeshInstance3D.new()
		light.mesh = lamp
		light.material_override = glow if i % 2 == 0 else _cyan()
		light.position = base + Vector3.UP * 14.3
		add_child(light)


func _build_center_tower() -> void:
	var tower := CylinderMesh.new()
	tower.top_radius = 10.0
	tower.bottom_radius = 14.0
	tower.height = 40.0
	tower.radial_segments = 12
	var node := MeshInstance3D.new()
	node.mesh = tower
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.18, 0.26)
	node.material_override = material
	node.position = Vector3(0.0, 20.0, 0.0)
	add_child(node)


func _cyan() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.31, 1.0, 0.88)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _add_mesh(mesh: Mesh) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	add_child(node)
