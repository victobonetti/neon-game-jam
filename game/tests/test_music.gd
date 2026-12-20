extends "res://tests/test_case.gd"
## ADR-36: a trilha existe, fica em loop e a câmera lenta abafa a música.

const Music := preload("res://src/audio/music.gd")


func test_track_loads() -> void:
	var stream: AudioStreamMP3 = load("res://assets/audio/music/synthtrack.mp3")
	assert_true(stream != null, "faixa importada")
	assert_true(stream.get_length() > 30.0, "faixa inteira (%.0f s)" % stream.get_length())


func test_only_the_players_slow_motion_muffles() -> void:
	assert_eq(Music.slow_target(true, 0.15), 1.0, "Espaço: abafada")
	assert_eq(Music.slow_target(false, 0.05), 0.0, "hit-stop ou fim de batalha: música limpa")


func test_music_is_an_autoload() -> void:
	assert_eq(ProjectSettings.get_setting("autoload/Music"), "*res://src/audio/music.gd", "autoload Music")
