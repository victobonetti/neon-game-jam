extends Control
## Tela de início (ADR-96): painel preto com o menu à esquerda e, à direita, o piloto e a moto em 3D, em
## duas tintas. Setas, controle, mouse ou toque.
## Quatro modos (ADR-123): online (ADR-77), roguelike (ADR-64), tutorial (ADR-114) e sandbox (ADR-66). E o campo de provas da
## mobilidade (ADR-179), separado deles.

const CampaignOverlay := preload("res://src/ui/campaign_overlay.gd")
const CAMPAIGN := "res://src/core/campaign_session.tscn"
const PvpLobby := preload("res://src/ui/pvp_lobby.gd")

@onready var _version_label: Label = %VersionLabel
@onready var _tutorial_button: Button = %TutorialButton
@onready var _campaign_button: Button = %CampaignButton
@onready var _sandbox_button: Button = %SandboxButton
@onready var _mobility_button: Button = %MobilityButton
@onready var _pvp_button: Button = %PvpButton
@onready var _history_button: Button = %HistoryButton
@onready var _credits_button: Button = %CreditsButton
@onready var _frame: TitleFrame = %Frame
@onready var _stage: TitleStage = %Stage
@onready var _mono: ColorRect = %Mono


func _ready() -> void:
	if Updater.apply_waiting(get_tree()):  # ADR-126
		return
	Updater.start(get_tree())
	var version: String = ProjectSettings.get_setting("application/config/version", "dev")
	if Updater.build() > 0:
		version += " (%d)" % Updater.build()
	_version_label.text = "v%s  •  NOVIDADES" % version
	_version_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_version_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_version_label.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_give_back(NotesPage.open(self, ReleaseNotes.ALL), _pvp_button))
	_credits_button.pressed.connect(func() -> void: _give_back(CreditsPage.open(self, _frame, [$Logo, $Menu, _credits_button]), _credits_button))  # ADR-162
	_credits_button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())  # discreto: só o texto acende
	for c: StringName in [&"font_focus_color", &"font_hover_color", &"font_pressed_color"]:
		_credits_button.add_theme_color_override(c, TitleLogo.CREAM)
	_credits_button.focus_entered.connect(func() -> void: _frame.point(null))
	KeyBindings.load_saved()  # ADR-133
	_campaign_button.pressed.connect(_open_campaign)
	_history_button.pressed.connect(func() -> void: _give_back(HistoryPage.open(self), _history_button))  # ADR-134
	_sandbox_button.pressed.connect(_choose_skill.bind(func() -> void: MatchLoader.go(get_tree(), "res://src/core/sandbox_session.tscn", SandboxRun.map), false, false))
	_pvp_button.pressed.connect(_open_pvp)
	_mobility_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://src/mobility/mobility_test.tscn"))  # ADR-179
	_tutorial_button.pressed.connect(func() -> void: MatchLoader.go(get_tree(), "res://src/core/tutorial_session.tscn", &"treino"))  # ADR-114
	if PvpClient.web_param("sala") != "" and not PvpLobby.link_used:
		_open_pvp.call_deferred()  # veio por um convite (ADR-77)
	(%KeyHint as Label).visible = not MobileMode.active()
	_add_corner()
	for b: Button in [_pvp_button, _campaign_button, _tutorial_button, _sandbox_button, _mobility_button, _history_button]:
		_frame.dress(b)
	if TutorialCourse.is_done():
		_campaign_button.grab_focus()
	else:
		_tutorial_button.text = "TUTORIAL: CONTINUE" if TutorialCourse.saved_step() > 0 else "TUTORIAL: COMECE AQUI"
		_tutorial_button.grab_focus()
	if PvpClient.web_param("sala") == "":
		var fresh := ReleaseNotes.take_unseen()  # ADR-157
		if not fresh.is_empty():
			_give_back(NotesPage.open(self, fresh), get_viewport().gui_get_focus_owner())
	resized.connect(_fit)
	_fit()
	_stage.ready_to_show.connect(func() -> void:
		var mono: ShaderMaterial = _mono.material
		create_tween().tween_method(func(v: float) -> void: mono.set_shader_parameter("reveal", v), 0.0, 1.0, 0.7))


## No canto de cima, a engrenagem. Sem aceleração no navegador, avisa ali mesmo (ADR-107).
func _add_corner() -> void:
	add_child(GearButton.make(_open_settings))
	if Updater.can_update():
		add_child(UpdateButton.new())
	if not RenderQuality.is_software(RenderQuality.gpu_name()):
		return
	var warn := MenuPage.label("SEM ACELERAÇÃO DE VÍDEO: VEJA A ENGRENAGEM", 9, TitleFrame.PANEL)
	warn.anchor_left = 1.0
	warn.anchor_right = 1.0
	warn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	warn.offset_left = -46.0
	warn.offset_right = -46.0
	warn.offset_top = 10.0
	add_child(warn)


func _open_settings() -> void:
	if not SettingsPanel.is_open(get_tree()):
		SettingsPanel.open(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_open_settings()


## O par fica no meio do que o painel deixa à mostra.
func _fit() -> void:
	_stage.view_x = _frame.free_center()


## Toda partida começa pela escolha da classe e das armas (ADR-97, ADR-140; o sandbox já tem todas); no online ela vem depois, no lobby.
func _choose_skill(go: Callable, ask_code: bool = false, arms: bool = true) -> void:
	var back := get_viewport().gui_get_focus_owner()
	var screen := SkillSelect.open(self, func() -> void: pass, ask_code, arms)
	screen.on_done = go.bind(screen) if ask_code else go
	_give_back(screen, back)


## Fechada a tela, o foco volta ao item do menu de onde ela veio.
func _give_back(screen: Control, back: Control) -> void:
	screen.tree_exited.connect(func() -> void:
		if is_instance_valid(back) and back.is_inside_tree():
			back.grab_focus())


## Com uma corrida guardada, pergunta se é para continuar (ADR-134).
func _open_campaign() -> void:
	var run := RunSave.read()
	if run == null:
		_choose_skill(_start_run, true)
	else:
		_give_back(RunPage.open(self, run, _resume.bind(run), _choose_skill.bind(_start_run, true)), _campaign_button)


## Volta à luta em que parou ou, se ela já foi vencida, à escolha das cartas.
func _resume(run: CampaignRun) -> void:
	CampaignRun.current = run
	if run.cards.is_empty():
		MatchLoader.go(get_tree(), CAMPAIGN, CampaignRun.map_of(run.level))
		return
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var table := CampaignOverlay.new()
	table.run = run
	layer.add_child(table)
	table.connect("cards_changed", func() -> void: RunSave.store(run))
	table.connect("continue_pressed", func() -> void:
		run.advance()
		MatchLoader.go(get_tree(), CAMPAIGN, CampaignRun.map_of(run.level)))
	table.call("show_cards")
	var out := MenuPage.button("MENU", 60.0, layer.queue_free)
	out.position = Vector2(8, 8)
	layer.add_child(out)
	layer.add_child(GearButton.make(_open_settings))


func _open_pvp() -> void:
	get_tree().change_scene_to_file("res://src/ui/pvp_lobby.tscn")


## Sons e scripts da luta entram aos poucos enquanto o menu está aberto (ADR-75, ADR-99).
func _process(_delta: float) -> void:
	if not _stage.shown:
		return
	if not Sfx.warm_next() and not MatchLoader.warm_next():
		set_process(false)


## Corrida nova ou, com um código (ADR-47, ADR-64), direto para aquela luta da mesma corrida.
func _start_run(screen: SkillSelect) -> void:
	var code := screen.code
	var run := CampaignRun.start() if code.is_empty() else CampaignRun.start_at(int(code.level), int(code.seed))
	if code.get("sahur", false):
		run.make_sahur(int(code.level))
	MatchLoader.go(get_tree(), CAMPAIGN, CampaignRun.map_of(run.level))
