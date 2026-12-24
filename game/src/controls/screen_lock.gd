class_name ScreenLock
extends RefCounted
## No navegador do celular, tela cheia e paisagem travada a partir do primeiro toque (ADR-18 R-06).
## Android (Chrome): a trava só funciona em tela cheia. iOS não oferece a trava.

const JS := """
(function () {
	if (!('ontouchstart' in window) || window.__orientationLock) return;
	window.__orientationLock = 'tentando';
	var lock = function () {
		var o = screen.orientation;
		var el = document.documentElement;
		var full = document.fullscreenElement ? Promise.resolve()
			: (el.requestFullscreen ? el.requestFullscreen({ navigationUI: 'hide' }) : Promise.reject('sem tela cheia'));
		full.then(function () { return o && o.lock ? o.lock('landscape') : Promise.reject('sem trava'); })
			.then(function () { window.__orientationLock = 'travada'; })
			.catch(function (e) { window.__orientationLock = 'indisponível'; });
	};
	document.addEventListener('touchend', lock, { once: true });
	document.addEventListener('fullscreenchange', function () {
		if (!document.fullscreenElement) {
			window.__orientationLock = 'solta';
			document.addEventListener('touchend', lock, { once: true });
		}
	});
})();
"""


static func start() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(JS, true)
