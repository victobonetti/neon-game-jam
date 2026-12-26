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
		var track: RingTrack = TrackOf.map(map)
		var steps: Array[Callable] = arena.call("build_steps", track)
		var least := 3 if map == &"treino" else 20  # o do tutorial (ADR-114) é tão simples que cabe em três
		assert_true(steps.size() >= least and steps.size() <= MatchLoader.PARTS, "%s: %d partes" % [map, steps.size()])
		arena.free()


## O cenário da tela de carga é feito sobre a mesma pista em que a moto anda: já faltou a parede do anel.
func test_the_loader_builds_over_the_track_of_the_fight() -> void:
	for map: StringName in MatchLoader.ARENAS:
		var loader := MatchLoader.new()
		loader._map = map
		var steps := loader._steps()
		var first := steps.size() - MatchLoader.PARTS - 3
		steps[first].call()
		steps[first + 1].call()
		var arena := MatchLoader.take_arena(map)
		var used: RingTrack = arena.get("track")
		var ride := TrackOf.map(map)
		assert_true(used.get_script() == ride.get_script(), "traçado de %s" % map)
		assert_eq(used.walls, ride.walls, "paredes de %s" % map)
		arena.free()
		loader.free()
	assert_true(not TrackOf.map(&"anel").walls.is_empty(), "o anel tem paredes")


## Cena que já responde pelo mapa da próxima luta, como a sessão depois de a corrida avançar.
class LeavingScene:
	extends Node3D
	var arena: Node3D

	func map_id() -> StringName:
		return &"serra"


## O cenário da luta que sai serve para a próxima no mesmo mapa, e só para ela. O anel já entrou na
## Serra porque o nome vinha da sessão, que muda de mapa antes de sair.
func test_arena_is_reused_only_on_its_own_map() -> void:
	for map: StringName in MatchLoader.ARENAS:
		var scene := LeavingScene.new()
		scene.arena = (load(MatchLoader.ARENAS[map]) as GDScript).new()
		var arena := scene.arena
		scene.add_child(arena)
		MatchLoader.keep_arena(scene)
		for other: StringName in MatchLoader.ARENAS:
			if other != map:
				assert_true(MatchLoader.take_arena(other) == null, "%s não serve em %s" % [map, other])
		assert_true(MatchLoader.take_arena(map) == arena, map)
		assert_true(MatchLoader.take_arena(map) == null, "uma vez só")
		arena.free()
		scene.free()


func test_weak_machines_start_lighter() -> void:
	assert_eq(RenderQuality.first_step(-1, false, false), 0)
	assert_eq(RenderQuality.first_step(-1, false, true), 1, "no navegador começa um degrau abaixo")
	assert_eq(RenderQuality.first_step(4, false, true), 3, "lembra onde parou e tenta um acima")
	assert_eq(RenderQuality.ticks_for(false, false, 0), 120)
	assert_eq(RenderQuality.ticks_for(true, false, 0), 60)
	assert_eq(RenderQuality.ticks_for(false, false, 3), 60, "computador lento também")
