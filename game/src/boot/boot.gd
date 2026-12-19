extends Control
## Cena de entrada provisória (ADR-09; resolução 640×360 pelo ADR-15).
## Existe apenas para o build web publicado mostrar que o pipeline funciona.
## Será substituída pelo fluxo real de menus quando o núcleo do jogo existir.

@onready var _version_label: Label = %VersionLabel


func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version", "dev")
	_version_label.text = "pré-produção  •  v%s  •  Godot %s" % [version, Engine.get_version_info().string]
