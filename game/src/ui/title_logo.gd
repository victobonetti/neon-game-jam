@tool
class_name TitleLogo
extends Control
## O nome do jogo em letras cortadas e inclinadas (ADR-96), desenhadas em polígonos: nítidas em
## qualquer tela e sem carregar fonte. Cada letra é uma lista de traços numa grade de 4 × 6.

const LETTERS := {
	"J": [[2.6, 0, 4, 0, 4, 5, 3, 6, 0.6, 6, 0, 5.3, 0, 3.8, 1.4, 3.8, 1.4, 4.7, 2.6, 4.7]],
	"U": [[0, 0, 1.4, 0, 1.4, 4.7, 2.6, 4.7, 2.6, 0, 4, 0, 4, 5, 3, 6, 0.6, 6, 0, 5.3]],
	"S": [[0.9, 0, 4, 0, 3.6, 1.3, 1.4, 1.3, 1.4, 2.3, 3.4, 2.3, 4, 3, 4, 5.1, 3.1, 6, 0, 6, 0.4, 4.7, 2.6, 4.7, 2.6, 3.6, 0.6, 3.6, 0, 2.9, 0, 0.9]],
	"T": [[0, 0, 4.2, 0, 3.8, 1.3, 2.75, 1.3, 2.75, 6, 1.35, 6, 1.35, 1.3, 0, 1.3]],
	"A": [[1, 0, 3.2, 0, 4, 0.9, 4, 6, 2.6, 6, 2.6, 4.4, 1.4, 4.4, 1.4, 6, 0, 6, 0, 1, 1.4, 1.3, 1.4, 3.1, 2.6, 3.1, 2.6, 1.3, 1.4, 1.3, 0, 1]],
	"D": [[0, 0, 3, 0, 4, 1, 4, 5, 3, 6, 0, 6, 0, 1.3, 1.4, 1.3, 1.4, 4.7, 2.6, 4.7, 2.6, 1.3, 0, 1.3]],
	"E": [[0, 0, 4, 0, 3.6, 1.3, 1.4, 1.3, 1.4, 2.35, 3.4, 2.35, 3.05, 3.6, 1.4, 3.6, 1.4, 4.7, 3.9, 4.7, 3.5, 6, 0, 6]],
	"N": [[0, 0, 1.5, 0, 2.7, 3, 2.7, 0, 4.1, 0, 4.1, 6, 2.7, 6, 1.4, 2.9, 1.4, 6, 0, 6]],
	"O": [[1, 0, 3.1, 0, 4, 0.9, 4, 5, 3, 6, 0.9, 6, 0, 5.1, 0, 1, 1.4, 1.3, 1.4, 4.7, 2.6, 4.7, 2.6, 1.3, 1.4, 1.3, 0, 1]],
}
const EXTRA := {  # só nos títulos das outras telas
	"L": [[0, 0, 1.4, 0, 1.4, 4.7, 3.9, 4.7, 3.5, 6, 0, 6]],
	"I": [[0, 0, 1.4, 0, 1.4, 6, 0, 6]],
	"É": [[0, 0, 4, 0, 3.6, 1.3, 1.4, 1.3, 1.4, 2.35, 3.4, 2.35, 3.05, 3.6, 1.4, 3.6, 1.4, 4.7, 3.9, 4.7, 3.5, 6, 0, 6],
		[1.7, -0.5, 2.6, -1.7, 4.0, -1.7, 2.8, -0.5]],
	"C": [[0.9, 0, 4, 0, 3.6, 1.3, 1.4, 1.3, 1.4, 4.7, 3.9, 4.7, 3.5, 6, 0.9, 6, 0, 5.1, 0, 0.9]],
	"R": [[0, 0, 1.4, 0, 1.4, 6, 0, 6],
		[1.4, 0, 3, 0, 4, 0.9, 4, 3, 3.1, 3.8, 1.4, 3.8, 1.4, 2.6, 2.6, 2.6, 2.6, 1.2, 1.4, 1.2],
		[1.7, 3.8, 3.1, 3.8, 4.2, 6, 2.7, 6]],
	"B": [[0, 0, 1.4, 0, 1.4, 6, 0, 6],
		[1.4, 0, 3, 0, 3.8, 0.8, 3.8, 2.4, 3.3, 2.95, 1.4, 2.95, 1.4, 2.3, 2.5, 2.3, 2.5, 1.2, 1.4, 1.2],
		[1.4, 2.95, 3.3, 2.95, 4.1, 3.7, 4.1, 5.1, 3.2, 6, 1.4, 6, 1.4, 4.8, 2.7, 4.8, 2.7, 3.7, 1.4, 3.7]],
	"V": [[0, 0, 1.5, 0, 2.1, 3.9, 2.7, 0, 4.2, 0, 2.9, 6, 1.3, 6]],
	"M": [[0, 0, 1.6, 0, 2.6, 2.6, 3.6, 0, 5.2, 0, 5.2, 6, 3.8, 6, 3.8, 3.1, 2.9, 5, 2.3, 5, 1.4, 3.1, 1.4, 6, 0, 6]],
}
const NARROW := {"I": 2.15, "L": 4.3, "M": 5.95}  ## quanto a letra anda, se não for 4,75
const CREAM := Color(0.93, 0.87, 0.8)
const RED := Color(0.92, 0.1, 0.15)
const LEAN := -0.3  ## quanto a letra deita
const RISE := -0.075  ## a linha sobe para a direita

var text := ""  ## vazio = o nome do jogo; senão, uma palavra só, em vermelho
var lines: Array[Array] = []  ## [palavra, posição, tamanho, cor]: no lugar do nome do jogo


func _draw() -> void:
	if not lines.is_empty():
		for l: Array in lines:
			_word(l[0], l[1], l[2], l[3], -1, -1)
		return
	if text != "":
		_word(text, Vector2(14, 28), 8.6, RED, 0, -1)
		return
	_word("JUSTA DE", Vector2(20, 26), 6.0, CREAM, -1, -1)
	_word("NEON", Vector2(58, 68), 8.6, RED, 0, 3)


## `tail_first` e `tail_last`: a letra cuja perna desce em ponta, como um corte.
func _word(word: String, at: Vector2, size_px: float, color: Color, tail_first: int, tail_last: int) -> void:
	var x := 0.0
	for i in word.length():
		if word[i] == " ":
			x += 2.0
			continue
		for stroke: Array in LETTERS.get(word[i], EXTRA.get(word[i], [])):
			var points := PackedVector2Array()
			for k in range(0, stroke.size(), 2):
				var g := Vector2(x + float(stroke[k]), float(stroke[k + 1]))
				if i == tail_first and g == Vector2(x, 6):
					g += Vector2(-1.1, 1.7)
				elif i == tail_last and g == Vector2(x + 4.1, 0):
					g += Vector2(1.2, -1.4)
				points.append(at + Vector2(g.x + g.y * LEAN, g.y + g.x * RISE) * size_px)
			draw_colored_polygon(points, color)
		x += NARROW.get(word[i], 4.75)
