class_name ArenaTextures
extends RefCounted
## Texturas do coliseu desenhadas em código, em baixa resolução (ADR-15, ADR-30): estandartes do
## leão (Ren) e do sol (Aoi), letreiros em katakana, relógio, vitrines, janelas da cidade, alambrado.
## Pixel a pixel, filtro nearest: a "pintura" é grossa de propósito.

## Traços de cada katakana numa grade 4×4 (y para baixo). "゛" = dakuten.
const GLYPHS := {
	"ー": [[0.4, 2.0, 3.6, 2.0]],
	"ヤ": [[0.3, 1.7, 3.6, 1.2], [3.6, 1.2, 3.0, 2.3], [1.4, 0.3, 2.1, 3.8]],
	"キ": [[0.6, 1.2, 3.4, 0.9], [0.3, 2.4, 3.7, 2.0], [1.7, 0.2, 2.3, 3.8]],
	"ト": [[1.5, 0.2, 1.5, 3.8], [1.5, 1.6, 3.1, 2.5]],
	"リ": [[1.0, 0.6, 1.0, 2.4], [3.0, 0.4, 3.0, 2.2], [3.0, 2.2, 1.7, 3.8]],
	"メ": [[2.9, 0.3, 0.9, 3.7], [1.0, 1.4, 3.4, 3.2]],
	"シ": [[0.5, 0.7, 1.5, 1.3], [0.3, 1.9, 1.3, 2.5], [0.8, 3.7, 3.7, 0.9]],
	"オ": [[0.4, 1.2, 3.6, 1.2], [2.4, 0.2, 2.4, 3.8], [2.4, 3.8, 1.7, 3.3], [2.4, 1.3, 0.4, 3.3]],
	"テ": [[0.8, 0.5, 3.2, 0.5], [0.3, 1.6, 3.7, 1.6], [2.0, 1.6, 1.3, 3.8]],
	"ン": [[0.5, 0.8, 1.5, 1.6], [0.8, 3.7, 3.7, 1.0]],
	"サ": [[0.3, 1.3, 3.7, 1.3], [1.2, 0.3, 1.2, 2.5], [2.8, 0.3, 2.8, 2.2], [2.8, 2.2, 1.7, 3.8]],
	"カ": [[0.6, 1.2, 3.4, 1.2], [3.4, 1.2, 3.0, 3.8], [3.0, 3.8, 2.3, 3.3], [1.9, 0.3, 0.6, 3.8]],
	"ハ": [[1.4, 1.0, 0.3, 3.5], [2.6, 1.0, 3.7, 3.5]],
	"ソ": [[0.7, 0.8, 1.4, 2.1], [3.3, 0.6, 1.4, 3.8]],
	"ラ": [[0.9, 0.5, 3.1, 0.5], [0.5, 1.5, 3.5, 1.5], [3.5, 1.5, 1.6, 3.8]],
	"レ": [[1.0, 0.4, 1.0, 3.6], [1.0, 3.6, 3.7, 1.9]],
	"ョ": [[1.1, 1.8, 2.9, 1.8], [2.9, 1.8, 2.9, 3.7], [1.1, 2.7, 2.9, 2.7], [1.1, 3.7, 2.9, 3.7]],
	"゛": [[3.2, 0.0, 3.5, 0.6], [3.7, -0.1, 4.0, 0.5]],
}
const DAKUTEN := {"デ": "テ", "バ": "ハ", "ギ": "キ", "ザ": "サ"}

## Letreiros: texto, vertical?, estilo ("neon" = fundo escuro e letra acesa; "box" = caixa de luz).
const SIGNS := [
	["ヤキトリ", false, "neon", Color(1.0, 0.35, 0.72)],
	["メシ", true, "box", Color(0.75, 0.1, 0.1)],
	["サカバ", false, "neon", Color(1.0, 0.4, 0.8)],
	["オデン", true, "neon", Color(0.35, 1.0, 0.9)],
	["ラーメン", false, "box", Color(0.8, 0.12, 0.1)],
	["ギョーザ", true, "box", Color(0.7, 0.1, 0.1)],
	["カレー", true, "neon", Color(1.0, 0.45, 0.85)],
	["ヤキソバ", false, "neon", Color(1.0, 0.85, 0.55)],
	["サケ", true, "neon", Color(0.4, 0.9, 1.0)],
]
const CELL := 12

const GOLD := Color(0.95, 0.72, 0.22)
const GOLD_DARK := Color(0.62, 0.42, 0.1)


## Atlas com todos os letreiros. Devolve {texture, rects: Array[Rect2] em UV, sizes: Array[Vector2i] em px}.
static func sign_atlas() -> Dictionary:
	var width := 256
	var height := 128
	var img := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rects: Array[Rect2] = []
	var sizes: Array[Vector2i] = []
	var cursor := Vector2i(1, 1)
	var row_h := 0
	for sign: Array in SIGNS:
		var text: String = sign[0]
		var vertical: bool = sign[1]
		var n := text.length()
		var size := Vector2i(CELL + 8, n * CELL + 8) if vertical else Vector2i(n * CELL + 8, CELL + 8)
		if cursor.x + size.x > width:
			cursor = Vector2i(1, cursor.y + row_h + 1)
			row_h = 0
		_draw_sign(img, Rect2i(cursor, size), text, vertical, sign[2], sign[3])
		rects.append(Rect2(Vector2(cursor) / Vector2(width, height), Vector2(size) / Vector2(width, height)))
		sizes.append(size)
		cursor.x += size.x + 1
		row_h = maxi(row_h, size.y)
	return {"texture": _texture(img), "rects": rects, "sizes": sizes}


static func _draw_sign(img: Image, r: Rect2i, text: String, vertical: bool, style: String, color: Color) -> void:
	var neon := style == "neon"
	var bg := Color(0.07, 0.03, 0.08) if neon else Color(1.0, 0.94, 0.82)
	var ink := color
	for y in r.size.y:
		for x in r.size.x:
			img.set_pixel(r.position.x + x, r.position.y + y, bg)
	# Moldura: tubo de neon ou borda escura da caixa de luz.
	var frame := color.lerp(Color.WHITE, 0.2) if neon else Color(0.25, 0.08, 0.06)
	for x in r.size.x:
		img.set_pixel(r.position.x + x, r.position.y + 1, frame)
		img.set_pixel(r.position.x + x, r.end.y - 2, frame)
	for y in r.size.y:
		img.set_pixel(r.position.x + 1, r.position.y + y, frame)
		img.set_pixel(r.end.x - 2, r.position.y + y, frame)
	for i in text.length():
		var ch := text[i]
		var origin := Vector2(r.position) + (Vector2(4, 4 + i * CELL) if vertical else Vector2(4 + i * CELL, 4))
		var strokes: Array = []
		if DAKUTEN.has(ch):
			strokes.append_array(GLYPHS[DAKUTEN[ch]])
			strokes.append_array(GLYPHS["゛"])
		elif GLYPHS.has(ch):
			strokes = GLYPHS[ch]
		for st: Array in strokes:
			var scale := float(CELL - 2) / 4.0
			_line(img, origin + Vector2(st[0], st[1]) * scale, origin + Vector2(st[2], st[3]) * scale, ink, 1.6, r)


## Estandartes: leão dourado no vermelho (Ren) à esquerda, sol dourado no azul (Aoi) à direita.
## Ponta de baixo em "V" (transparente fora) e franja dourada. Atlas 96×96: cada um 48×96.
static func banner_atlas() -> ImageTexture:
	var img := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_banner(img, 0, Color(0.62, 0.08, 0.08), true)
	_banner(img, 48, Color(0.13, 0.22, 0.58), false)
	return _texture(img)


static func _banner(img: Image, ox: int, cloth: Color, lion: bool) -> void:
	var w := 48
	var h := 96
	var lion_poly := PackedVector2Array([
		Vector2(0.30, 0.18), Vector2(0.42, 0.13), Vector2(0.53, 0.19), Vector2(0.56, 0.30), Vector2(0.64, 0.35),
		Vector2(0.71, 0.46), Vector2(0.72, 0.58), Vector2(0.81, 0.66), Vector2(0.79, 0.79), Vector2(0.87, 0.85),
		Vector2(0.70, 0.86), Vector2(0.66, 0.73), Vector2(0.58, 0.68), Vector2(0.52, 0.79), Vector2(0.57, 0.87),
		Vector2(0.41, 0.87), Vector2(0.46, 0.71), Vector2(0.44, 0.58), Vector2(0.36, 0.50), Vector2(0.21, 0.47),
		Vector2(0.13, 0.41), Vector2(0.20, 0.38), Vector2(0.31, 0.41), Vector2(0.27, 0.35), Vector2(0.11, 0.30),
		Vector2(0.17, 0.25), Vector2(0.29, 0.29), Vector2(0.21, 0.24), Vector2(0.26, 0.20)])
	var tail_poly := PackedVector2Array([
		Vector2(0.71, 0.55), Vector2(0.84, 0.47), Vector2(0.85, 0.33), Vector2(0.91, 0.29), Vector2(0.90, 0.40),
		Vector2(0.87, 0.51), Vector2(0.74, 0.62)])
	for y in h:
		for x in w:
			var u := (x + 0.5) / w
			var v := (y + 0.5) / h * 1.12  # o corpo vai até 0,8 e a ponta até 1,12
			# Ponta em V: abaixo de 0,8 só o miolo.
			var tip := 0.8 + 0.32 * (1.0 - absf(u - 0.5) * 2.0)
			if v > tip:
				continue
			var c := cloth
			var border := u < 0.07 or u > 0.93 or v < 0.04 or v > tip - 0.05
			if border:
				c = GOLD
			elif v > tip - 0.09:
				c = GOLD_DARK if (x + y) % 2 == 0 else cloth  # franja
			else:
				if lion:
					var q := Vector2(u, (v - 0.04) / 0.82)
					if Geometry2D.is_point_in_polygon(q, lion_poly) or Geometry2D.is_point_in_polygon(q, tail_poly):
						c = GOLD if (y / 3) % 4 != 0 else GOLD_DARK
				else:
					var center := Vector2(0.5, 0.5)
					var d := Vector2(u - center.x, (v - center.y) * 0.5)
					var ang := atan2(-d.y, d.x)
					if v > 0.5 and v < 0.74:
						c = cloth.darkened(0.35) if (y % 4 != 0) else cloth.lightened(0.15)  # mar
					elif v <= 0.5:
						var dist := d.length()
						if dist < 0.16:
							c = GOLD
						elif dist < 0.4 and ang > 0.05 and ang < PI - 0.05 and fposmod(ang * 13.0 / PI, 2.0) < 0.9:
							c = GOLD if dist < 0.33 else GOLD_DARK
			# Sombreado de dobra do pano.
			c = c.darkened(0.12 * (0.5 + 0.5 * sin(u * 18.0)))
			img.set_pixel(ox + x, y, c)


## Mostrador do relógio da ponte (fundo transparente).
static func clock_face() -> ImageTexture:
	var s := 48
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s, s) * 0.5
	for y in s:
		for x in s:
			var d := (Vector2(x + 0.5, y + 0.5) - c).length() / (s * 0.5)
			if d > 1.0:
				continue
			var col := Color(0.98, 0.92, 0.78)
			if d > 0.86:
				col = GOLD if (x + y) % 3 != 0 else GOLD_DARK
			elif d > 0.8:
				col = Color(0.25, 0.15, 0.1)
			img.set_pixel(x, y, col)
	for h in 12:
		var a := TAU * h / 12.0
		var dir := Vector2(sin(a), -cos(a))
		_line(img, c + dir * s * 0.33, c + dir * s * (0.27 if h % 3 else 0.22), Color(0.15, 0.1, 0.08), 1.2, Rect2i(0, 0, s, s))
	_line(img, c, c + Vector2(sin(-1.0), -cos(-1.0)) * s * 0.2, Color(0.1, 0.06, 0.05), 1.6, Rect2i(0, 0, s, s))
	_line(img, c, c + Vector2(sin(1.05), -cos(1.05)) * s * 0.3, Color(0.1, 0.06, 0.05), 1.2, Rect2i(0, 0, s, s))
	return _texture(img)


## Vitrines das barracas: interior quente, caixilhos, silhuetas e lanternas. Repete na horizontal.
static func shopfront(seed_value: int = 3) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := 64
	var h := 32
	var img := Image.create_empty(w, h, true, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var t := float(y) / h
			var warm := Color(1.0, 0.72, 0.38).lerp(Color(0.7, 0.32, 0.14), t)
			img.set_pixel(x, y, warm)
	# Prateleiras e silhuetas.
	for i in 9:
		var px := rng.randi_range(0, w - 6)
		var ph := rng.randi_range(8, 14)
		for y in range(h - ph, h):
			for x in range(px, px + rng.randi_range(3, 5)):
				img.set_pixel(x % w, y, Color(0.18, 0.08, 0.06))
		for y in range(h - ph - 3, h - ph):
			for x in range(px + 1, px + 3):
				img.set_pixel(x % w, y, Color(0.18, 0.08, 0.06))
	# Caixilhos e marquise.
	for y in h:
		for x in w:
			if x % 16 == 0 or y < 3 or y == h - 1:
				img.set_pixel(x, y, Color(0.12, 0.07, 0.07))
	for i in 4:
		var lx := 8 + i * 16
		for y in range(4, 7):
			for x in range(lx - 1, lx + 2):
				img.set_pixel(x, y, Color(1.0, 0.25, 0.15))
	img.generate_mipmaps()
	return _texture(img)


## Janelas dos prédios da cidade: grade com algumas acesas (quente, azul-petróleo ou rosa).
static func windows(seed_value: int = 11) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := 64
	var img := Image.create_empty(s, s, true, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.035, 0.06))
	for wy in 16:
		for wx in 16:
			var roll := rng.randf()
			var col := Color(0.06, 0.07, 0.1)
			if roll < 0.16:
				col = Color(1.0, 0.78, 0.45)
			elif roll < 0.26:
				col = Color(0.4, 0.95, 1.0)
			elif roll < 0.29:
				col = Color(1.0, 0.45, 0.75)
			elif roll < 0.4:
				col = Color(0.45, 0.36, 0.28)
			for y in range(wy * 4 + 1, wy * 4 + 3):
				for x in range(wx * 4 + 1, wx * 4 + 3):
					img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return _texture(img)


## Alambrado: losangos de arame com fundo transparente.
static func fence() -> ImageTexture:
	var s := 16
	var img := Image.create_empty(s, s, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in s:
		var wire := Color(0.62, 0.64, 0.7)
		img.set_pixel(i, i, wire)
		img.set_pixel(s - 1 - i, i, wire)
	img.generate_mipmaps()
	return _texture(img)


## Halo radial para o neon (mistura aditiva, ADR-15: neon sem bloom).
static func halo() -> ImageTexture:
	var s := 32
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := (Vector2(x + 0.5, y + 0.5) - Vector2(s, s) * 0.5).length() / (s * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(a, a, a, 1.0))
	return _texture(img)


## Ruído para o asfalto molhado (poças e ondulação).
static func asphalt_noise() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	var img := noise.get_seamless_image(64, 64)
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return _texture(img)


static func _texture(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


static func _line(img: Image, a: Vector2, b: Vector2, color: Color, thickness: float, clip: Rect2i) -> void:
	var steps := int(ceil((b - a).length() * 2.0)) + 1
	var r := thickness * 0.5
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		for y in range(int(floor(p.y - r)), int(ceil(p.y + r))):
			for x in range(int(floor(p.x - r)), int(ceil(p.x + r))):
				if clip.has_point(Vector2i(x, y)) and Vector2(x + 0.5, y + 0.5).distance_to(p) <= r + 0.2:
					img.set_pixel(x, y, color)
