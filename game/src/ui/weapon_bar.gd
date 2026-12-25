extends Control
## Barra de armas (ADR-54), no canto de baixo à direita: os coldres, com a tecla (1 primária, 2 secundária,
## 3 pesada), a silhueta da arma (ADR-117), a munição e, no pé, a carga ou a recarga. A arma na mão fica acesa
## e emoldurada; as outras, apagadas. Pisca quando troca. No celular (ADR-56) vira a coluna de
## botões grandes da direita, nos lugares que os controles de toque escutam.

const INK := Color(0.93, 0.92, 0.88)
const FONT_SIZE := 9
const ROW_H := 21.0
const ROW_H_MANY := 17.0  ## a arena livre leva o arsenal inteiro
const WIDTH := 76.0
const MOBILE_FONT_SIZE := 11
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
	var k := 1.5 if mobile else 1.1
	var c := Vector2(rect.position.x - 8.0 * k, rect.get_center().y)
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
	var row := ROW_H if list.size() <= 4 else ROW_H_MANY
	var top := view.y - 8.0 - list.size() * row
	for i in list.size():
		var id: StringName = list[i]
		var on := loadout.active == id
		var color := WeaponCatalog.color_of(id)
		var rect := TouchControls.weapon_rect(i, list.size(), view) if mobile else Rect2(view.x - WIDTH - 8.0, top + i * row, WIDTH, row - 2.0)
		draw_rect(rect, Color(0, 0, 0, 0.55 if on else 0.3))
		if on:
			draw_rect(rect, Color(color, 0.25 + 0.5 * _flash))
			draw_rect(rect, color, false, 2.0 if mobile else 1.0)
			_draw_armor(rect, id, mobile)
		elif mobile:
			draw_rect(rect, Color(color, 0.5), false, 1.0)
		var alpha := 1.0 if on else (0.75 if mobile else 0.5)
		var mid := rect.get_center().y
		if not mobile:
			draw_string(font, Vector2(rect.position.x + 3.0, rect.position.y + 7.5), str(Loadout.key_of(id) + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(color, alpha))
		var wide := minf(48.0 if mobile else 38.0, (rect.size.y - 2.0) * 2.17)
		WeaponIcon.paint(self, id, Vector2(rect.position.x + (32.0 if mobile else 29.0), mid - 0.5), wide, Color(color.lerp(Color.WHITE, 0.55 if on else 0.25), alpha))
		_draw_state(id, rect, font, fs, Color(color, alpha), Color(INK, alpha))


## O que resta na arma: número ou pontos à direita, e no pé a barra de carga, pente ou recarga.
func _draw_state(id: StringName, rect: Rect2, font: Font, fs: int, color: Color, ink: Color) -> void:
	var right := rect.end.x - 4.0
	var mid := rect.get_center().y
	var none := Color(1, 1, 1, 0.18 * ink.a)
	var rules: JoustRules = bike.call("rules_of", id)
	match id:
		WeaponCatalog.GUN:
			var gun: GunState = bike.get("gun")
			if gun.reload_left > 0.0:
				_bar(rect, gun.reload_progress(rules), color)
			else:
				_number(font, right, mid, str(gun.ammo), fs, ink)
		WeaponCatalog.SHOTGUN:
			# Cartuchos (ADR-91); no malabarismo, a barra enche.
			var sg: ShotgunState = bike.get("shotgun")
			for k in rules.sg_ammo:
				draw_rect(Rect2(right - (rules.sg_ammo - k) * 6.0 + 2.0, mid - 4.0, 4.0, 8.0), color if k < sg.ammo else none)
			if sg.reload_left > 0.0:
				_bar(rect, sg.reload_progress(rules), color)
		WeaponCatalog.NUKE:
			var nuke: NukeState = bike.get("nuke")
			for k in rules.nuke_max:
				draw_circle(Vector2(right - 3.0 - (rules.nuke_max - 1 - k) * 9.0, mid), 3.0, color if k < nuke.charges else none)
		WeaponCatalog.FLASH:
			var cans: FlashState = bike.get("flash")
			for k in rules.flash_ammo:
				draw_circle(Vector2(right - 3.0 - (rules.flash_ammo - 1 - k) * 8.0, mid), 3.0, color if k < cans.ammo else none)
			if cans.ammo < rules.flash_ammo:
				_bar(rect, cans.progress(rules), color)
		WeaponCatalog.CROSSBOW:
			var xb: CrossbowState = bike.get("crossbow")
			_diamond(Vector2(right - 6.0, mid), 4.0, color if xb.cooldown <= 0.0 else none)
			if xb.cooldown > 0.0 or xb.charge > 0.0:
				_bar(rect, xb.charge if xb.cooldown <= 0.0 else xb.progress(rules), color)
		WeaponCatalog.DRONE:
			var ready: DroneState = bike.get("drone")
			for k in rules.drone_max:
				_diamond(Vector2(right - 4.0 - (rules.drone_max - 1 - k) * 10.0, mid), 4.0, color if k < ready.charges else none)
			if referee != null:  # quanto resta do que está no ar
				for d: Dictionary in (referee.call("gadgets") as Gadgets).drones:
					if int(d.owner) == 0 and int(d.target) >= 0:
						_bar(rect, 1.0 - fposmod(float(d.age), rules.drone_time) / rules.drone_time if bool(referee.get("_mirror")) else float(d.left) / rules.drone_time, color)
		WeaponCatalog.BAZOOKA:
			# O foguete no tubo e um losango por foguete de reserva.
			var baz: BazookaState = bike.get("bazooka")
			var many := baz.reserve > 2
			_diamond(Vector2(right - 20.0, mid), 5.0, color if baz.loaded else none)
			if many:
				_number(font, right, mid, "+%d" % baz.reserve, fs, ink)
			else:
				for k in 2:
					_diamond(Vector2(right - 3.0 - (1 - k) * 8.0, mid), 3.0, color if k < baz.reserve else none)
			if not baz.loaded:
				_bar(rect, baz.reload_progress(rules), color)
		WeaponCatalog.MACHINE_GUN:
			# Balas no pente (ADR-72) e um ponto por pente de reserva (ADR-73).
			var mg: MachineGunState = bike.get("machine_gun")
			if mg.reload_left <= 0.0:
				_number(font, right, mid, str(mg.ammo), fs, Color(1.0, 0.35, 0.3) if mg.is_dry() else ink)
			for k in mini(mg.reserve, 5):
				draw_rect(Rect2(right - 3.0 - k * 5.0, mid + 4.5, 3.0, 2.0), color)
			_bar(rect, mg.reload_progress(rules) if mg.reload_left > 0.0 else float(mg.ammo) / float(rules.mg_ammo), color)
		WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE:
			# Carga da lâmina (ADR-63): enche raspando; cheia, pisca.
			var sw: SwordState = bike.get("sword")
			var full := sw.charge >= 1.0
			_bar(rect, sw.charge, Color(color.lerp(Color.WHITE, 0.4 if full else 0.0), color.a * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02) if full else 1.0)))
		WeaponCatalog.SHIELD:
			# A reserva do escudo (ADR-136); sem o mínimo para abrir, vermelha.
			var kept: ShieldState = bike.get("guard")
			if kept.away:
				_diamond(Vector2(right - 6.0, mid), 4.0, Color(color, 0.4 + 0.4 * sin(Time.get_ticks_msec() * 0.015)))
			_bar(rect, kept.reserve, Color(color, 0.35) if kept.away else color if kept.reserve >= ShieldState.MIN_OPEN else Color(1.0, 0.35, 0.3))
		WeaponCatalog.LANCE:
			# Quebrado, a barra enche até ele se refazer (ADR-102), mesmo com outra arma na mão.
			if (bike.get("lance_state") as LanceState).broken and referee != null and referee.has_method("lance_regen_part"):
				_bar(rect, float(referee.call("lance_regen_part", 0)), color)
		WeaponCatalog.FIRE:
			var fuel := 1.0
			if referee != null and not (referee.get("fighters") as Array).is_empty():
				fuel = float(referee.get("fighters")[0].get("fuel"))
			_bar(rect, fuel, color)


func _number(font: Font, right: float, mid: float, text: String, fs: int, ink: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(right - w, mid + fs * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


func _bar(rect: Rect2, part: float, color: Color) -> void:
	var at := Rect2(rect.position.x + 2.0, rect.end.y - 3.0, rect.size.x - 4.0, 2.0)
	draw_rect(at, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at.position, Vector2(at.size.x * clampf(part, 0.0, 1.0), at.size.y)), color)


func _diamond(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)
