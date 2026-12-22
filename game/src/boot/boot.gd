extends Control
## Cena de entrada provisória (ADR-09; resolução 640×360 pelo ADR-15).
## Existe apenas para o build web publicado mostrar que o pipeline funciona.
## Será substituída pelo fluxo real de menus quando o núcleo do jogo existir.
## Só a arena com vários rivais fica no menu (ADR-38); pilotagem livre e teste de inclinação saíram.
## Modos: a arena com 3 rivais, o roguelike (ADR-64) e o sandbox de armas (ADR-66).

@onready var _version_label: Label = %VersionLabel
@onready var _joust_button: Button = %JoustButton
@onready var _campaign_button: Button = %CampaignButton
@onready var _sandbox_button: Button = %SandboxButton
@onready var _code_edit: LineEdit = %CodeEdit
@onready var _code_button: Button = %CodeButton
@onready var _code_status: Label = %CodeStatus


func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version", "dev")
	_version_label.text = "pré-produção  •  v%s  •  Godot %s" % [version, Engine.get_version_info().string]
	_joust_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://src/core/joust_session.tscn"))
	_campaign_button.pressed.connect(func() -> void:
		CampaignRun.start()
		get_tree().change_scene_to_file("res://src/core/campaign_session.tscn"))
	_sandbox_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://src/core/sandbox_session.tscn"))
	_code_button.pressed.connect(func() -> void: _try_code(_code_edit.text))
	_code_edit.text_submitted.connect(_try_code)


## Os sons são gerados aos poucos enquanto o menu está aberto (ADR-75).
func _process(_delta: float) -> void:
	if not Sfx.warm_next():
		set_process(false)


## Código de luta (ADR-47, ADR-64): pula direto para aquela luta; com o número, a mesma corrida.
func _try_code(text: String) -> void:
	var code := CampaignRun.parse_code(text)
	if code.is_empty():
		_code_status.text = "código inválido"
		_code_edit.select_all()
		_code_edit.edit()
		return
	var run := CampaignRun.start_at(int(code.level), int(code.seed))
	if code.get("sahur", false):
		run.make_sahur(int(code.level))
	get_tree().change_scene_to_file("res://src/core/campaign_session.tscn")
