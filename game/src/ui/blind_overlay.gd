class_name BlindOverlay
extends ColorRect
## A cegueira da granada de luz (ADR-142): a tela inteira toma a cor de uma vez e volta aos poucos. Um clarão
## só, sem piscar; com CLARÃO ESCURO ligado ela escurece em vez de clarear. Cobre também a HUD, menos a vida.

const LIGHT := Color(1.0, 0.985, 0.94)
const DARK := Color(0.05, 0.045, 0.06)
const HOLD := 0.42  ## parte do tempo com a tela toda tomada

var referee: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	visible = false


## Quanto a tela está tomada com `left` s de `total` pela frente. Cegueira curta já começa fraca.
static func cover(left: float, total: float) -> float:
	if left <= 0.0 or total <= 0.0:
		return 0.0
	var strength := clampf(0.45 + total * 0.55, 0.0, 1.0)
	return strength * (1.0 - smoothstep(HOLD, 1.0, 1.0 - left / total))


func _process(_delta: float) -> void:
	if referee == null:
		return
	var f: Object = referee.call("player")
	var left := float(f.get("blind_until")) - float(referee.get("clock"))
	var k := cover(left, float(f.get("blind_total"))) if not bool(f.get("down")) else 0.0
	visible = k > 0.004
	color = Color(DARK if ViewMode.dark_flash else LIGHT, k)
