extends "res://tests/test_case.gd"
## ADR-99: a luta é montada em etapas, atrás da capa.


func test_every_listed_script_exists() -> void:
	for path in MatchLoader.SCRIPTS + MatchLoader.MODELS:
		assert_true(ResourceLoader.exists("res://src/%s.gd" % path), path)
	for map: StringName in CampaignRun.MAPS:
		assert_true(MatchLoader.ARENAS.has(map), "cenário de %s" % map)


func test_arenas_build_in_many_parts() -> void:
	for map: StringName in MatchLoader.ARENAS:
		var arena: Node3D = (load(MatchLoader.ARENAS[map]) as GDScript).new()
		var track: RingTrack = {&"serra": SerraTrack, &"brejo": BrejoTrack}.get(map, RingTrack).new()
		var steps: Array[Callable] = arena.call("build_steps", track)
		assert_true(steps.size() >= 20 and steps.size() <= MatchLoader.PARTS, "%s: %d partes" % [map, steps.size()])
		arena.free()


## O cenário da luta que sai serve para a próxima no mesmo mapa, e só para ela.
func test_arena_is_reused_on_the_same_map() -> void:
	var scene := preload("res://src/core/ride_session.gd").new()
	var arena := Node3D.new()
	scene.add_child(arena)
	scene.arena = arena
	MatchLoader.keep_arena(scene)
	assert_true(MatchLoader.take_arena(&"serra") == null, "outro mapa monta o dele")
	assert_true(MatchLoader.take_arena(&"anel") == arena)
	assert_true(MatchLoader.take_arena(&"anel") == null, "uma vez só")
	arena.free()
	scene.free()


func test_weak_machines_start_lighter() -> void:
	assert_eq(RenderQuality.first_step(-1, false, false), 0)
	assert_eq(RenderQuality.first_step(-1, false, true), 1, "no navegador começa um degrau abaixo")
	assert_eq(RenderQuality.first_step(4, false, true), 3, "lembra onde parou e tenta um acima")
	assert_eq(RenderQuality.ticks_for(false, false, 0), 120)
	assert_eq(RenderQuality.ticks_for(true, false, 0), 60)
	assert_eq(RenderQuality.ticks_for(false, false, 3), 60, "computador lento também")
