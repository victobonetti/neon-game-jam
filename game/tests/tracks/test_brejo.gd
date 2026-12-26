extends "res://tests/test_case.gd"
## ADR-67: o Brejo, mapa do 3º ato. Traçado sinuoso (ADR-166), poças que seguram e escorregam, cenário
## que monta com estrelas, vaga-lumes e asfalto iluminado de verdade (para os faróis).

const BrejoArena := preload("res://src/tracks/brejo_arena.gd")
const Headlights := preload("res://src/vehicle/headlights.gd")


func test_track_winds_both_ways_without_a_seam() -> void:
	var t := BrejoTrack.new()
	assert_true(t.closed_middle(), "sem platô: só a passarela")
	assert_true(Array(t.bends).min() < -0.02 and Array(t.bends).max() > 0.02, "curvas para os dois lados")
	var step := 0.5
	var s := 0.0
	var prev := t.to_world(0.0, 0.0)
	while s < t.length():
		s += step
		var p := t.to_world(s, 0.0)
		assert_true(p.distance_to(prev) < step * 1.2, "sem saltos no traçado (s=%.1f)" % s)
		prev = p
	assert_true(t.length() > 700.0 and t.length() < 800.0, "volta de %.0f m" % t.length())


func test_puddles_slow_and_slip() -> void:
	var t := BrejoTrack.new()
	assert_eq(t.puddles.size(), 6)
	var r: Rect2 = t.puddles[0]
	var sim := BikeSim.new(BikeStats.new(), t)
	sim.s = r.position.x + r.size.x * 0.5
	sim.x = r.position.y + r.size.y * 0.5
	sim.speed = 40.0
	assert_true(t.in_puddle(sim.s, sim.x), "dentro da poça")
	assert_true(t.apply_water(sim, 0.5), "molhou")
	assert_true(sim.speed < 40.0, "a água segura")
	assert_true(sim.grip < 1.0, "e escorrega")
	sim.x = r.position.y - 1.5
	sim.grip = 1.0
	assert_false(t.apply_water(sim, 0.5), "fora da poça, nada")
	assert_eq(sim.grip, 1.0)


func test_arena_builds_dark_with_stars_and_lit_floor() -> void:
	var track := BrejoTrack.new()
	var arena: Node3D = BrejoArena.new()
	arena.call("build", track)
	assert_eq(arena.get_node_or_null(^"Aurora0") != null, bool(BrejoArena.SHOW_AURORA), "aurora só com a chave ligada")
	assert_true(arena.get_node_or_null(^"Stars") != null, "estrelas")
	assert_true(arena.get_node_or_null(^"Fireflies") != null, "vaga-lumes")
	var floor_node := arena.get_node_or_null(^"Floor") as MeshInstance3D
	assert_true(floor_node != null, "asfalto")
	var shader := (floor_node.material_override as ShaderMaterial).shader
	assert_false(shader.code.contains("unshaded"), "o asfalto recebe luz de verdade (faróis)")
	var meshes := 0
	for c in arena.get_children():
		if c is MeshInstance3D:
			meshes += 1
	# ADR-87: 16 são os 8 pedaços do bairro e do público, para a câmera descartar os que não vê.
	assert_true(meshes <= 34, "poucas malhas: %d" % meshes)
	for node_name: String in ["Junk", "LedScreens", "Neon", "Reflections", "LightCones"]:
		assert_true(arena.get_node_or_null(NodePath(node_name)) != null, "sucata cyberpunk: %s" % node_name)
	# Ao lado de um poste a luz pintada é bem mais forte que no meio do escuro.
	var lamp_s: float = arena.get("_lamp_s")[0]
	var near: float = arena.call("lamp_glow", track.to_world(lamp_s, track.half_width - 2.0))
	var far: float = arena.call("lamp_glow", track.to_world(lamp_s + 21.0, -track.half_width))
	assert_true(near > 0.5 and far < 0.05, "poças de luz dos postes (%.2f / %.2f)" % [near, far])
	arena.free()


func test_headlights_attach_once() -> void:
	var bike := Node3D.new()
	var h := Headlights.attach(bike, false)
	assert_true(h != null and h.get("light") is SpotLight3D, "farol aceso")
	assert_true(h.get_node_or_null(^"Glare") != null, "clarão para ver quem vem")
	assert_true(Headlights.attach(bike, false) == null, "não duplica")
	var me := Node3D.new()
	var mine := Headlights.attach(me, true)
	assert_true(mine.get_node_or_null(^"Glare") == null, "sem clarão na sua própria câmera")
	assert_true((mine.get("light") as SpotLight3D).spot_range > (h.get("light") as SpotLight3D).spot_range, "o seu ilumina mais longe")
	bike.free()
	me.free()


func test_campaign_uses_brejo_in_the_third_act() -> void:
	CampaignRun.current = CampaignRun.start_at(8)
	assert_eq(CampaignRun.map_of(8), &"brejo")
	var s: Node = load("res://src/core/campaign_session.gd").new()
	s.set("run", CampaignRun.current)
	assert_true(s.call("is_brejo"), "luta 9 no Brejo")
	assert_true(s.call("_make_track") is BrejoTrack, "traçado do Brejo")
	var arena: Node = s.call("_make_arena")
	assert_eq(arena.get_script(), BrejoArena)
	arena.free()
	s.free()
	CampaignRun.current = null


func _ride(t: BrejoTrack, mouth: int, off: float) -> BikeSim:
	var f := t.field as NetField
	var sim := BikeSim.new(BikeStats.new(), t)
	var a := f.at3(mouth)
	var b := f.at3(1 - mouth)
	sim.mode = BikeSim.Mode.FIELD
	sim.field_pos = a.lerp(b, 0.1)
	sim.yaw = BikeSim.vector_yaw(b - a) + off
	sim.speed = 20.0
	for i in 900:
		sim.step(BikeIntent.new(0.5), 1.0 / 60.0)
		if sim.events.has(&"fall") or sim.mode == BikeSim.Mode.TRACK:
			break
	return sim


## ADR-166: reto, atravessa; torto, cai na água e volta à pista.
func test_the_plank_is_a_risky_short_cut() -> void:
	var t := BrejoTrack.new()
	var f := t.field as NetField
	for mouth in 2:
		assert_almost_eq(t.project(f.at3(mouth)).y, -t.half_width, 0.02)
		assert_false(t.field.guarded(f.mouth_s(mouth)), "a boca é aberta")
		var sim := _ride(t, mouth, 0.0)
		assert_eq(sim.mode, BikeSim.Mode.TRACK, "atravessou")
		assert_true(absf(wrapf(sim.s - f.mouth_s(1 - mouth), -300.0, 300.0)) < 10.0, "e saiu do outro lado")
	var wet := _ride(t, 0, 0.4)
	assert_eq(wet.mode, BikeSim.Mode.FALLEN, "torto, cai")
	for i in 200:
		wet.step(BikeIntent.new(), 1.0 / 60.0)
	assert_eq(wet.mode, BikeSim.Mode.TRACK, "e volta à pista")
	assert_true(f.at3(0).distance_to(f.at3(1)) * 2.0 < absf(wrapf(f.mouth_s(0) - f.mouth_s(1), -t.length() * 0.5, t.length() * 0.5)), "corta mais da metade do caminho")


## Jogada para dentro por uma explosão, quem estava na pista cai no meio-fio, como no Anel: a água é só de quem
## se arrisca na passarela.
func test_blast_does_not_drown() -> void:
	var t := BrejoTrack.new()
	for s: float in [40.0, 300.0, 700.0]:
		var sim := BikeSim.new(BikeStats.new(), t)
		sim.s = s
		sim.x = -8.0
		sim.speed = 10.0
		sim.blast(t.outward(s) * -14.0 + Vector3.UP * 9.0)
		for i in 300:
			sim.step(BikeIntent.new(), 1.0 / 60.0)
			assert_true(sim.mode != BikeSim.Mode.FALLEN, "não cai na água")
		assert_eq(sim.mode, BikeSim.Mode.TRACK)
