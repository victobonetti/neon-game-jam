extends "res://tests/test_case.gd"
## ADR-37: efeitos sintetizados existem, têm duração de efeito e não estouram.


func test_every_sound_is_generated() -> void:
	for sound: StringName in Sfx.NAMES:
		var samples := Sfx.generate(sound)
		var seconds := samples.size() / float(Sfx.RATE)
		assert_true(seconds > 0.1 and seconds < 2.0, "%s dura %.2f s" % [sound, seconds])
		var peak := 0.0
		for v in samples:
			peak = maxf(peak, absf(v))
		assert_true(peak > 0.2, "%s é audível (pico %.2f)" % [sound, peak])


func test_streams_are_cached_wavs() -> void:
	var a := Sfx.stream(&"crash")
	assert_true(a is AudioStreamWAV, "WAV gerado")
	assert_true(a == Sfx.stream(&"crash"), "gerado uma vez só")


func test_strike_is_fast() -> void:
	var rules := JoustRules.new()
	assert_true(rules.free_lower_time <= 0.08, "baixa em %.2f s" % rules.free_lower_time)
	var thrust := rules.thrust_out + rules.thrust_hold + rules.thrust_back
	assert_true(thrust <= 0.25, "estocada inteira em %.2f s" % thrust)
	assert_true(rules.focus_time_scale <= 0.15, "câmera lenta bem lenta")


func test_effects_sit_well_below_the_music() -> void:
	# ADR-40: o barramento dos efeitos fica bem abaixo da música e nenhum som 3D passa de 0 dB.
	var music_db: float = load("res://src/audio/music.gd").VOLUME_DB
	assert_true(Sfx.BUS_DB <= music_db - 10.0, "efeitos a %.0f dB, música a %.0f dB" % [Sfx.BUS_DB, music_db])
	assert_true(Sfx.MAX_DB <= 0.0, "teto 3D acima de 0 dB")
	var bus := Sfx._bus()
	var idx := AudioServer.get_bus_index(bus)
	assert_true(is_equal_approx(AudioServer.get_bus_volume_db(idx), Sfx.BUS_DB), "barramento sem o volume")
