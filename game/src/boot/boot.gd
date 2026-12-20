extends Control
## Cena de entrada provisória (ADR-09; resolução 640×360 pelo ADR-15).
## Existe apenas para o build web publicado mostrar que o pipeline funciona.
## Será substituída pelo fluxo real de menus quando o núcleo do jogo existir.
## Só a arena com vários rivais fica no menu (ADR-38); pilotagem livre e teste de inclinação saíram.

@onready var _version_label: Label = %VersionLabel
@onready var _joust_button: Button = %JoustButton


func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version", "dev")
	_version_label.text = "pré-produção  •  v%s  •  Godot %s" % [version, Engine.get_version_info().string]
	_joust_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://src/core/joust_session.tscn"))
