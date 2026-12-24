extends Control
## Tela de início (ADR-96): painel preto com o menu à esquerda e, à direita, o piloto e a moto em 3D, em
## duas tintas. Setas, controle, mouse ou toque.
## Quatro modos (ADR-123): online (ADR-77), roguelike (ADR-64), tutorial (ADR-114) e sandbox (ADR-66).

const PvpLobby := preload("res://src/ui/pvp_lobby.gd")

@onready var _version_label: Label = %VersionLabel
@onready var _tutorial_button: Button = %TutorialButton
@onready var _campaign_button: Button = %CampaignButton
@onready var _sandbox_button: Button = %SandboxButton
@onready var _pvp_button: Button = %PvpButton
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
	_version_label.text = "pré-produção  •  v%s  •  Godot %s" % [version, Engine.get_version_info().string]
	_campaign_button.pressed.connect(_choose_skill.bind(_start_run, true))
	_sandbox_button.pressed.connect(_choose_skill.bind(func() -> void: MatchLoader.go(get_tree(), "res://src/core/sandbox_session.tscn", &"anel")))
	_pvp_button.pressed.connect(_open_pvp)
	_tutorial_button.pressed.connect(func() -> void: MatchLoader.go(get_tree(), "res://src/core/tutorial_session.tscn", &"treino"))  # ADR-114
	if PvpClient.web_param("sala") != "" and not PvpLobby.link_used:
		_open_pvp.call_deferred()  # veio por um convite (ADR-77)
	(%KeyHint as Label).visible = not MobileMode.active()
	_add_corner()
	for b: Button in [_pvp_button, _campaign_button, _tutorial_button, _sandbox_button]:
		_frame.dress(b)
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


## Toda partida começa pela escolha da skill (ADR-97); no online ela vem depois, no lobby.
func _choose_skill(go: Callable, ask_code: bool = false) -> void:
	var back := get_viewport().gui_get_focus_owner()
	var screen := SkillSelect.open(self, func() -> void: pass, ask_code)
	screen.on_done = go.bind(screen) if ask_code else go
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


## Corrida nova ou, com um código (ADR-47, ADR-64), direto para aquela luta da mesma corrida.
func _start_run(screen: SkillSelect) -> void:
	var code := screen.code
	var run := CampaignRun.start() if code.is_empty() else CampaignRun.start_at(int(code.level), int(code.seed))
	if code.get("sahur", false):
		run.make_sahur(int(code.level))
	MatchLoader.go(get_tree(), "res://src/core/campaign_session.tscn", CampaignRun.map_of(run.level))
