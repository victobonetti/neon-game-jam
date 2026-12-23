class_name TouchTextField
extends Node
## Digitar no celular (ADR-88). O navegador só abre o teclado para um campo de verdade da página,
## tocado de verdade: a caixa de texto do jogo é só desenho. Aqui um `<input>` transparente fica
## exatamente por cima dela. Tocado, ele sobe para o topo da tela, onde o teclado não alcança, e o
## que se digita vai para a caixa. Fora do navegador, ou sem tela de toque, não faz nada.

const CREATE_JS := """(function () {
	var el = document.createElement('input');
	el.type = 'text';
	el.autocomplete = 'off';
	el.spellcheck = false;
	el.setAttribute('autocorrect', 'off');
	el.setAttribute('autocapitalize', 'characters');
	el.setAttribute('enterkeyhint', 'done');
	var base = 'position:fixed;z-index:50;margin:0;box-sizing:border-box;font:bold 20px sans-serif;text-align:center;border-radius:4px;outline:none;';
	var place = [0, 0, 0, 0], shown = false, open = false;
	function style() {
		if (open) {
			el.style.cssText = base + 'left:50%;top:max(12px,env(safe-area-inset-top));width:min(80vw,420px);height:52px;transform:translateX(-50%);background:#12152c;color:#f2ede0;border:2px solid #ffd152;';
		} else {
			el.style.cssText = base + 'opacity:0;border:0;padding:0;left:' + place[0] + 'px;top:' + place[1] + 'px;width:' + place[2] + 'px;height:' + place[3] + 'px;display:' + (shown ? 'block' : 'none');
		}
	}
	// O jogo não pode ouvir estas teclas (sairia do modo celular) nem estes toques.
	['keydown', 'keyup', 'keypress', 'touchstart', 'touchmove', 'touchend', 'mousedown', 'mouseup', 'pointerdown', 'pointerup', 'click', 'paste'].forEach(function (t) {
		el.addEventListener(t, function (e) {
			e.stopPropagation();
			if (t === 'keydown' && e.key === 'Enter' && !e.isComposing) {
				e.preventDefault();
				el.blur();
				field.notify('submit', el.value);
			}
		});
	});
	el.addEventListener('focus', function () { open = true; style(); });
	el.addEventListener('blur', function () { open = false; style(); window.scrollTo(0, 0); });
	el.addEventListener('input', function () { field.notify('text', el.value); });
	// O canvas segura o toque e o campo não perderia o foco sozinho.
	function outside(e) { if (open && e.target !== el) { el.blur(); } }
	window.addEventListener('touchstart', outside, true);
	window.addEventListener('mousedown', outside, true);
	document.body.appendChild(el);
	var field = {
		notify: function () {},
		listen: function (f) { field.notify = f; },
		setup: function (hint, longest) { el.placeholder = hint; el.setAttribute('aria-label', hint); if (longest > 0) { el.maxLength = longest; } },
		text: function (v) { if (el.value !== v) { el.value = v; } },
		move: function (x, y, w, h, on) {
			var r = document.querySelector('canvas').getBoundingClientRect();
			place = [r.left + x * r.width, r.top + y * r.height, w * r.width, h * r.height];
			shown = on;
			if (!on && open) { el.blur(); }
			style();
		},
		remove: function () {
			window.removeEventListener('touchstart', outside, true);
			window.removeEventListener('mousedown', outside, true);
			field.notify = function () {};
			open = false;
			el.remove();
		}
	};
	window.__touchField = field;
})()"""

var _edit: LineEdit
var _field: JavaScriptObject
var _callback: JavaScriptObject
var _last_text := ""
var _last_place := []


## Prende um campo nativo à caixa. Devolve null onde não é preciso.
static func attach(edit: LineEdit) -> TouchTextField:
	if not OS.has_feature("web") or not bool(JavaScriptBridge.eval("navigator.maxTouchPoints > 0", true)):
		return null
	var node := TouchTextField.new()
	node._edit = edit
	edit.add_child(node)
	return node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	JavaScriptBridge.eval(CREATE_JS, true)
	_field = JavaScriptBridge.get_interface("window").__touchField
	_callback = JavaScriptBridge.create_callback(_on_field)
	_field.listen(_callback)
	_field.setup(_edit.placeholder_text, _edit.max_length)


func _process(_delta: float) -> void:
	if _edit.text != _last_text:  # o jogo mudou a caixa (nome salvo, código do convite)
		_last_text = _edit.text
		_field.text(_last_text)
	var r := share(_edit.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _edit.size), _edit.get_viewport_rect().size)
	var size := DisplayServer.window_get_size()  # a página pode girar sem a caixa mudar de lugar
	var place := [r, _edit.is_visible_in_tree() and _edit.editable, size]
	if place != _last_place:
		_last_place = place
		_field.move(r.position.x, r.position.y, r.size.x, r.size.y, place[1])


func _exit_tree() -> void:
	if _field != null:
		_field.remove()


func _on_field(args: Array) -> void:
	receive(_edit, str(args[0]), str(args[1]))
	_last_text = _edit.text


## O que veio do campo nativo vira texto da caixa; "submit" é o Enter do teclado.
static func receive(edit: LineEdit, what: String, value: String) -> void:
	if edit.max_length > 0:
		value = value.left(edit.max_length)
	if edit.text != value:
		edit.text = value
		edit.caret_column = value.length()
		edit.text_changed.emit(value)
	if what == "submit":
		edit.text_submitted.emit(value)


## O retângulo da caixa em frações da tela: a página mede em outra unidade.
static func share(rect: Rect2, screen: Vector2) -> Rect2:
	return Rect2(rect.position / screen, rect.size / screen)
