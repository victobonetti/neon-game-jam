extends "res://tests/test_case.gd"
## ADR-75: nada é criado pela primeira vez no meio da luta.


## Todo som tocado no código está na lista do aquecimento.
func test_every_played_sound_is_warmed() -> void:
	var regex := RegEx.create_from_string("Sfx\\.play(?:_at)?\\([^&\\n]*&\"([a-z_]+)\"")
	var found := 0
	for path in _scripts("res://src"):
		for m in regex.search_all(FileAccess.get_file_as_string(path)):
			found += 1
			assert_true(Sfx.NAMES.has(StringName(m.get_string(1))), "%s em %s" % [m.get_string(1), path])
	assert_true(found > 30, "achou os sons (%d)" % found)


func test_warm_next_generates_everything_once() -> void:
	for i in Sfx.NAMES.size():
		Sfx.warm_next()
	assert_false(Sfx.warm_next(), "não falta nenhum")


## Um material de cada tipo, inclusive de peças escondidas, e sem repetir.
func test_copies_hidden_materials_once() -> void:
	FxWarmup._warm.clear()  # o que outra luta já desenhou não se repete
	var warmup := FxWarmup.new()
	var camera := Camera3D.new()
	warmup.set("_camera", camera)
	var root := Node3D.new()
	var gun := LowPoly.part(root, BoxMesh.new(), LowPoly.material(Color.RED))
	gun.visible = false
	var twin := LowPoly.part(root, gun.mesh, null)
	twin.material_override = gun.material_override
	LowPoly.part(root, BoxMesh.new(), LowPoly.material(Color.BLUE, 0.0, 3.0))
	root.add_child(ImpactFx._emitter(ImpactFx.ember_mesh(0.1, Color.WHITE)))
	warmup.copy_materials(root)
	assert_eq(camera.get_child_count(), 3, "arma escondida, brilho e partícula")
	for copy in camera.get_children():
		assert_true((copy as Node3D).visible)
	root.free()
	camera.free()
	warmup.free()


## O primeiro traçante nascia com o material do laser, e o do traçante só aparecia no tiro.
func test_first_tracer_has_the_tracer_material() -> void:
	var fx: Node3D = preload("res://src/weapons/bullet_fx.gd").new()
	fx._ready()
	fx._grow(fx._tracers, 1)
	fx._grow(fx._lasers, 1)
	assert_true(fx._tracers[0].material_override == fx._amber)
	assert_true(fx._lasers[0].material_override == fx._laser)
	fx.free()


## Cada moto nova usa o shader que já existe.
func test_shaders_are_shared() -> void:
	assert_true(ShaderCache.from_code("shader_type canvas_item;") == ShaderCache.from_code("shader_type canvas_item;"))
	for path in _scripts("res://src"):
		if not path.ends_with("shader_cache.gd"):
			assert_false(FileAccess.get_file_as_string(path).contains("Shader" + ".new()"), "%s usa o ShaderCache" % path)


func _scripts(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	return out
