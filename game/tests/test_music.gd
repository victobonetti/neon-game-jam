extends "res://tests/test_case.gd"
## ADR-36: a trilha existe, fica em loop e a câmera lenta abafa a música.

const Music := preload("res://src/audio/music.gd")


func test_track_loads() -> void:
	var stream: AudioStreamMP3 = load("res://assets/audio/music/synthtrack.mp3")
	assert_true(stream != null, "faixa importada")
	assert_true(stream.get_length() > 30.0, "faixa inteira (%.0f s)" % stream.get_length())


func test_slow_motion_drives_the_filter() -> void:
	assert_eq(Music.slow_amount(1.0), 0.0, "tempo normal: música limpa")
	assert_almost_eq(Music.slow_amount(0.3), 1.0, 0.001, "câmera lenta: abafada")
	assert_true(Music.slow_amount(0.65) > 0.4 and Music.slow_amount(0.65) < 0.6, "meio-termo")


func test_music_is_an_autoload() -> void:
	assert_eq(ProjectSettings.get_setting("autoload/Music"), "*res://src/audio/music.gd", "autoload Music")
