class_name LoadCover
extends ColorRect
## Capa das cargas (ADR-99): título, dica e uma barra que anda. O carregador e o aquecimento usam a mesma,
## então a troca de um para o outro não aparece.

const TIPS: Array[String] = [
	"Esterçar fora da mira de um rival é a melhor defesa.",
	"Mirando perto de um rival, a arma procura o peito dele.",
	"Capacete vale o dobro com a lança.",
	"Golpe forte pede velocidade: venha embalado.",
	"Aparar na hora certa devolve o golpe e enche a skill.",
	"Metralhadora: rajadas curtas espalham menos.",
	"Escopeta: chegue perto. O clique no ar também conta.",
	"Drift com freio e curva vira a moto de uma vez.",
]

static var progress := 0.0  ## 0 a 1; segue da carga para o aquecimento
static var tip := ""


func _ready() -> void:
	color = TitleFrame.PANEL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if tip == "":
		tip = TIPS[randi() % TIPS.size()]


func advance(to: float) -> void:
	progress = maxf(progress, to)
	queue_redraw()


static func reset() -> void:
	progress = 0.0
	tip = ""


func _draw() -> void:
	var font := get_theme_default_font()
	var y := size.y * 0.5
	var w := minf(300.0, size.x * 0.7)
	var x := (size.x - w) * 0.5
	draw_string(font, Vector2(0, y - 16.0), "LIGANDO OS MOTORES", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, TitleLogo.CREAM)
	draw_rect(Rect2(x, y, w, 5.0), Color(TitleLogo.CREAM, 0.15))
	draw_rect(Rect2(x, y, w * clampf(progress, 0.0, 1.0), 5.0), Color(0.85, 0.12, 0.14))
	draw_string(font, Vector2(0, y + 30.0), tip, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(TitleLogo.CREAM, 0.7))
