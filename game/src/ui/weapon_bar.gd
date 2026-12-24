extends Control
## Barra de armas (ADR-54), no canto de baixo à direita: os coldres, com a tecla
## (1 primária, 2 secundária, 3 pesada), o nome, munição da pistola e o tanque do fogo. A arma na mão fica acesa e
## emoldurada; as outras, apagadas. Pisca quando troca. No celular (ADR-56) vira a coluna de
## botões grandes da direita, nos lugares que os controles de toque escutam.

const INK := Color(0.93, 0.92, 0.88)
const FONT_SIZE := 9
const ROW_H := 13.0
const WIDTH := 92.0
const MOBILE_FONT_SIZE := 13
const TouchControls := preload("res://src/controls/touch_controls.gd")

var bike: Node3D  ## bike.gd (loadout, gun)
var referee: Node  ## joust_referee.gd (tanque do fogo), opcional
var _flash := 0.0
var _plate := 0.0  ## couraça da arma na mão (ADR-109): a conta é a mesma do árbitro, para valer também no online
var _last_active: StringName = &""
var _last_usec := 0
var _until_draw := 0.0
var _drawn: StringName = &""
const STEEL := Color(0.62, 0.85, 1.0)
const OPEN := Color(1.0, 0.36, 0.26)
const REDRAW := 0.066  ## s: texto e barras não precisam de todo quadro (ADR-99)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_usec) / 1_000_000.0, 0.1)
	_last_usec = now
	var loadout: Loadout = bike.get("loadout") if bike != null else null
	visible = loadout != null
	if not visible:
		return
	if loadout.active != _last_active:
		_flash = 1.0 if _last_active != &"" else 0.0
		_last_active = loadout.active
	_flash = maxf(0.0, _flash - dt * 3.0)
	_plate = 0.0 if bool(bike.get("boosting")) else Armor.step(_plate, loadout.active, dt * Engine.time_scale)
	_until_draw -= dt
	if _until_draw <= 0.0 or loadout.active != _drawn:
		_until_draw = REDRAW
		_drawn = loadout.active
		queue_redraw()


## Retículo mirando (F) com a bazuca (ADR-72): o centro da luneta com marcas de queda. O da
## metralhadora fica em `joust_hud.gd` (ADR-80).
func _draw_reticle(loadout: Loadout) -> void:
	if not bool(bike.get("aiming")):
		return
	var c := size * 0.5
	if loadout.holding(WeaponCatalog.BAZOOKA):
		var col := Color(1.0, 0.3, 0.25, 0.9)
		for side: float in [-1.0, 1.0]:
			draw_line(c + Vector2(side * 10.0, 0), c + Vector2(side * 34.0, 0), col, 1.5)
		draw_line(c + Vector2(0, 8), c + Vector2(0, 40), col, 1.0)
		for k in 3:
			var y := 14.0 + k * 9.0
			draw_line(c + Vector2(-5.0 + k, y), c + Vector2(5.0 - k, y), col, 1.0)
		draw_polyline(PackedVector2Array([c + Vector2(-5, -9), c + Vector2(0, -3), c + Vector2(5, -9)]), col, 1.5)
		draw_arc(c, 46.0, 0.0, TAU, 32, Color(col, 0.35), 1.0)


## O que a arma na mão faz com o dano que chega: escudo que enche (primária) ou rachado (pesada).
func _draw_armor(rect: Rect2, held: StringName, mobile: bool) -> void:
	var slot := WeaponCatalog.slot_of(held)
	if slot == WeaponCatalog.LIGHT or bool(bike.get("boosting")):
		return
	var k := 1.5 if mobile else 1.0
	var c := Vector2(rect.position.x - 9.0 * k, rect.get_center().y) if mobile else rect.position + Vector2(8, -9)
	if not mobile:  # em cima da lista, com o nome
		draw_string(ThemeDB.fallback_font, c + Vector2(9, 3), "DESCOBERTO" if slot == WeaponCatalog.HEAVY else "COURAÇA", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				OPEN if slot == WeaponCatalog.HEAVY else Color(STEEL, 1.0 if _plate >= 1.0 else 0.5))
	var shape := PackedVector2Array([Vector2(-5, -5), Vector2(0, -6.5), Vector2(5, -5), Vector2(4.5, 1.5), Vector2(0, 6.5), Vector2(-4.5, 1.5)])
	for i in shape.size():
		shape[i] = c + shape[i] * k
	var ring := shape.duplicate()
	ring.append(shape[0])
	draw_colored_polygon(shape, Color(0, 0, 0, 0.55))
	if slot == WeaponCatalog.HEAVY:
		draw_polyline(ring, OPEN, 1.0)
		draw_polyline(PackedVector2Array([c + Vector2(1, -6) * k, c + Vector2(-1.5, -1) * k, c + Vector2(1.5, 1) * k, c + Vector2(-0.5, 6) * k]), OPEN, 1.5)
		return
	if _plate > 0.05:
		var fill := PackedVector2Array()
		for p in shape:
			fill.append(c + (p - c) * _plate)
		draw_colored_polygon(fill, Color(STEEL, 0.95 if _plate >= 1.0 else 0.5))
	draw_polyline(ring, STEEL, 1.0)


func _draw() -> void:
	var loadout: Loadout = bike.get("loadout")
	var font := ThemeDB.fallback_font
	_draw_reticle(loadout)
	var list := loadout.order()
	var view := size
	var mobile := MobileMode.active()
	var fs := MOBILE_FONT_SIZE if mobile else FONT_SIZE
	var x := view.x - WIDTH - 8.0
	var y := view.y - 8.0 - list.size() * ROW_H
	for i in list.size():
		var id: StringName = list[i]
		var on := loadout.active == id
		var color := WeaponCatalog.color_of(id)
		var rect := TouchControls.weapon_rect(i, list.size(), view) if mobile else Rect2(x, y + i * ROW_H, WIDTH, ROW_H - 2.0)
		draw_rect(rect, Color(0, 0, 0, 0.55 if on else 0.3))
		if on:
			draw_rect(rect, Color(color, 0.25 + 0.5 * _flash))
			draw_rect(rect, color, false, 2.0 if mobile else 1.0)
			_draw_armor(rect if mobile else Rect2(x, y, WIDTH, ROW_H), id, mobile)
		elif mobile:
			draw_rect(rect, Color(color, 0.5), false, 1.0)
		var alpha := 1.0 if on else (0.7 if mobile else 0.45)
		var baseline := rect.position.y + rect.size.y * 0.5 + fs * 0.36
		var name_x := rect.position.x + 6.0
		if not mobile:
			draw_string(font, Vector2(rect.position.x + 3.0, baseline), str(Loadout.key_of(id) + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(color, alpha))
			name_x = rect.position.x + 14.0
		draw_string(font, Vector2(name_x, baseline), WeaponCatalog.short_of(id), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, alpha))
		var right := rect.end.x - 3.0
		match id:
			WeaponCatalog.GUN:
				var gun: GunState = bike.get("gun")
				var text := "%d" % gun.ammo if gun.reload_left <= 0.0 else "..."
				var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, Vector2(right - w, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, alpha))
			WeaponCatalog.SHOTGUN:
				# Cartuchos (ADR-91); no malabarismo, a barra enche.
				var sg: ShotgunState = bike.get("shotgun")
				var rules: JoustRules = bike.call("rules_of", id)
				for k in rules.sg_ammo:
					var r := Rect2(right - (rules.sg_ammo - k) * 6.0, rect.position.y + rect.size.y * 0.5 - 4.0, 4.0, 8.0)
					draw_rect(r, Color(color, alpha) if k < sg.ammo else Color(1, 1, 1, 0.18 * alpha))
				if sg.reload_left > 0.0:
					draw_rect(Rect2(rect.position.x + 14.0, rect.end.y - 2.0, (rect.size.x - 17.0) * sg.reload_progress(rules), 2.0), Color(color, alpha))
			WeaponCatalog.NUKE:
				var nuke: NukeState = bike.get("nuke")
				var most: int = (bike.call("rules_of", id) as JoustRules).nuke_max
				for k in most:
					var c := Vector2(right - 4.0 - (most - 1 - k) * 10.0, rect.position.y + rect.size.y * 0.5)
					draw_circle(c, 3.5, Color(color, alpha) if k < nuke.charges else Color(1, 1, 1, 0.18 * alpha))
			WeaponCatalog.BAZOOKA:
				# Foguete no tubo (losango cheio ou vazio), reserva e a barra da recarga.
				var baz: BazookaState = bike.get("bazooka")
				var rules: JoustRules = bike.call("rules_of", id)
				var text := "+%d" % baz.reserve
				var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, Vector2(right - w, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, alpha * (1.0 if baz.reserve > 0 else 0.5)))
				var c := Vector2(right - w - 8.0, rect.position.y + rect.size.y * 0.5 - 1.0)
				var pts := PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)])
				if baz.loaded:
					draw_colored_polygon(pts, Color(color, alpha))
				else:
					pts.append(pts[0])
					draw_polyline(pts, Color(color, alpha * 0.7), 1.0)
					var p := baz.reload_progress(rules)
					if p > 0.0:
						var bar := Rect2(rect.position.x + 14.0, rect.end.y - 2.0, (rect.size.x - 17.0) * p, 2.0)
						draw_rect(bar, Color(color, alpha))
			WeaponCatalog.MACHINE_GUN:
				# Pente da metralhadora (ADR-72) e os de reserva (ADR-73); recarregando, a barra enche.
				var mg: MachineGunState = bike.get("machine_gun")
				var rules: JoustRules = bike.call("rules_of", id)
				var text := "%s +%d" % [str(mg.ammo) if mg.reload_left <= 0.0 else "...", mg.reserve]
				var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, Vector2(right - w, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.35, 0.3) if mg.is_dry() else Color(INK, alpha))
				var fill := mg.reload_progress(rules) if mg.reload_left > 0.0 else float(mg.ammo) / float(rules.mg_ammo)
				draw_rect(Rect2(rect.position.x + 14.0, rect.end.y - 2.0, (rect.size.x - 17.0) * fill, 2.0), Color(color, alpha * 0.8))
			WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE:
				# Carga da lâmina (ADR-63): enche raspando; cheia, pisca.
				var sw: SwordState = bike.get("sword")
				var bar := Rect2(right - 26.0, rect.position.y + rect.size.y * 0.5 - 2.0, 26.0, 4.0)
				draw_rect(bar, Color(0, 0, 0, 0.6))
				var full := sw.charge >= 1.0
				var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02) if full else 1.0
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * sw.charge, bar.size.y)), Color(color.lerp(Color.WHITE, 0.4 if full else 0.0), alpha * blink))
			WeaponCatalog.LANCE:
				# Quebrado, a barra enche até ele se refazer (ADR-102), mesmo com outra arma na mão.
				if (bike.get("lance_state") as LanceState).broken and referee != null and referee.has_method("lance_regen_part"):
					draw_rect(Rect2(rect.position.x + 2.0, rect.end.y - 2.0, rect.size.x - 4.0, 2.0), Color(0, 0, 0, 0.6))
					draw_rect(Rect2(rect.position.x + 2.0, rect.end.y - 2.0, (rect.size.x - 4.0) * float(referee.call("lance_regen_part", 0)), 2.0), color)
			WeaponCatalog.FIRE:
				var fuel := 1.0
				if referee != null and not (referee.get("fighters") as Array).is_empty():
					fuel = float(referee.get("fighters")[0].get("fuel"))
				var bar := Rect2(right - 26.0, rect.position.y + rect.size.y * 0.5 - 2.0, 26.0, 4.0)
				draw_rect(bar, Color(0, 0, 0, 0.6))
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(fuel, 0.0, 1.0), bar.size.y)), Color(color, alpha))
