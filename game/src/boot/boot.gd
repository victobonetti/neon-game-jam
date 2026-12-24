extends Control
## Tela de início (ADR-96): painel preto com o menu à esquerda e, à direita, o piloto e a moto em 3D, em
## duas tintas. Setas, controle, mouse ou toque.
## Só a arena com vários rivais fica no menu (ADR-38); pilotagem livre e teste de inclinação saíram.
## Modos: a arena com 3 rivais, o roguelike (ADR-64) o duelo online (ADR-77) e o sandbox de
## armas (ADR-66).

const PvpLobby := preload("res://src/ui/pvp_lobby.gd")

@onready var _version_label: Label = %VersionLabel
@onready var _tutorial_button: Button = %TutorialButton
@onready var _joust_button: Button = %JoustButton
@onready var _campaign_button: Button = %CampaignButton
@onready var _sandbox_button: Button = %SandboxButton
@onready var _pvp_button: Button = %PvpButton
@onready var _code_edit: LineEdit = %CodeEdit
@onready var _code_button: Button = %CodeButton
@onready var _code_status: Label = %CodeStatus
@onready var _frame: TitleFrame = %Frame
@onready var _stage: TitleStage = %Stage
@onready var _mono: ColorRect = %Mono


func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version", "dev")
	_version_label.text = "pré-produção  •  v%s  •  Godot %s" % [version, Engine.get_version_info().string]
	_joust_button.pressed.connect(_choose_skill.bind(func() -> void: MatchLoader.go(get_tree(), "res://src/core/joust_session.tscn", &"anel")))
	_campaign_button.pressed.connect(_choose_skill.bind(func() -> void:
		CampaignRun.start()
		MatchLoader.go(get_tree(), "res://src/core/campaign_session.tscn", CampaignRun.map_of(CampaignRun.current.level))))
	_sandbox_button.pressed.connect(_choose_skill.bind(func() -> void: MatchLoader.go(get_tree(), "res://src/core/sandbox_session.tscn", &"anel")))
	_pvp_button.pressed.connect(_open_pvp)
	_tutorial_button.pressed.connect(func() -> void: MatchLoader.go(get_tree(), "res://src/core/tutorial_session.tscn", &"treino"))  # ADR-114
	if PvpClient.web_param("sala") != "" and not PvpLobby.link_used:
		_open_pvp.call_deferred()  # veio por um convite (ADR-77)
	_code_button.pressed.connect(func() -> void: _try_code(_code_edit.text))
	_code_edit.text_submitted.connect(_try_code)
	TouchTextField.attach(_code_edit)  # no celular (ADR-88)
	(%KeyHint as Label).visible = not MobileMode.active()
	_add_video_buttons()
	for b: Button in [_tutorial_button, _campaign_button, _pvp_button, _joust_button, _sandbox_button]:
		_dress(b)
	if TutorialCourse.is_done():
		_campaign_button.grab_focus()
	else:
		_tutorial_button.text = "TUTORIAL: CONTINUE" if TutorialCourse.saved_step() > 0 else "TUTORIAL: COMECE AQUI"
		_tutorial_button.grab_focus()
	resized.connect(_fit)
	_fit()
	_stage.ready_to_show.connect(func() -> void:
		var mono: ShaderMaterial = _mono.material
		create_tween().tween_method(func(v: float) -> void: mono.set_shader_parameter("reveal", v), 0.0, 1.0, 0.7))


## Item do menu: só o texto; a barra vermelha da moldura marca o apontado.
func _dress(b: Button) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
		var empty := StyleBoxEmpty.new()
		empty.content_margin_top = 2.0
		empty.content_margin_bottom = 2.0
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_color_override(&"font_color", TitleLogo.CREAM)
	b.add_theme_color_override(&"font_hover_color", TitleLogo.CREAM)
	b.add_theme_color_override(&"font_focus_color", TitleFrame.PANEL)
	b.add_theme_color_override(&"font_pressed_color", TitleFrame.PANEL)
	b.add_theme_color_override(&"font_hover_pressed_color", TitleFrame.PANEL)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void:
		b.add_theme_color_override(&"font_hover_color", TitleFrame.PANEL)
		_frame.target = b)
	b.focus_exited.connect(func() -> void: b.add_theme_color_override(&"font_hover_color", TitleLogo.CREAM))


## No canto de cima: vídeo e tela cheia (ADR-107). Sem aceleração no navegador, avisa ali mesmo.
func _add_video_buttons() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -10.0
	row.offset_top = 8.0
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	if RenderQuality.is_software(RenderQuality.gpu_name()):
		var warn := Label.new()
		warn.text = "SEM ACELERAÇÃO: abra CONFIGURAÇÕES"
		warn.add_theme_font_size_override("font_size", 9)
		warn.add_theme_color_override("font_color", TitleFrame.PANEL)
		warn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		warn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		warn.offset_right = -12.0
		warn.offset_top = 34.0
		add_child(warn)
	for item: Array in [["TELA CHEIA", SettingsPanel.toggle_full], ["CONFIGURAÇÕES", func() -> void: SettingsPanel.open(self)]]:
		if item[0] == "TELA CHEIA" and not SettingsPanel.can_fill():
			continue
		var b := Button.new()
		b.text = item[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 10)
		b.pressed.connect(item[1])
		row.add_child(b)


## O par fica no meio do que o painel deixa à mostra.
func _fit() -> void:
	_stage.view_x = clampf((_frame.cut(size.y * 0.6) / maxf(1.0, size.x) + 1.0) * 0.5 - 0.04, 0.5, 0.9)


## Toda partida começa pela escolha da skill (ADR-97); no online ela vem depois, no lobby.
func _choose_skill(go: Callable) -> void:
	var back := get_viewport().gui_get_focus_owner()
	var screen := SkillSelect.open(self, go)
	screen.tree_exited.connect(func() -> void:
		if is_instance_valid(back) and back.is_inside_tree():
			back.grab_focus())


func _open_pvp() -> void:
	get_tree().change_scene_to_file("res://src/ui/pvp_lobby.tscn")


## Sons e scripts da luta entram aos poucos enquanto o menu está aberto (ADR-75, ADR-99).
func _process(_delta: float) -> void:
	if not _stage.shown:
		return
	if not Sfx.warm_next() and not MatchLoader.warm_next():
		set_process(false)


## Código de luta (ADR-47, ADR-64): pula direto para aquela luta; com o número, a mesma corrida.
func _try_code(text: String) -> void:
	var code := CampaignRun.parse_code(text)
	if code.is_empty():
		_code_status.text = "código inválido"
		_code_edit.select_all()
		_code_edit.edit()
		return
	_choose_skill(func() -> void:
		var run := CampaignRun.start_at(int(code.level), int(code.seed))
		if code.get("sahur", false):
			run.make_sahur(int(code.level))
		MatchLoader.go(get_tree(), "res://src/core/campaign_session.tscn", CampaignRun.map_of(run.level)))
