class_name Updater
extends Node
## Atualização automática do executável (ADR-126). No menu, pergunta ao site qual é a versão publicada; se
## for mais nova, baixa em segundo plano, confere o hash e guarda. Ela entra ao clicar em ATUALIZAR ou, sem
## clicar, na próxima vez que o jogo abrir: o executável troca a si mesmo e abre de novo.
## Na web não faz nada: a página já é sempre a última.

const URL := "https://victobonetti.github.io/neon-game-jam/desktop/latest.json"
const DIR := "user://update"
const READY := DIR + "/ready.json"
const FILE := DIR + "/ready.bin"
const ZIP := DIR + "/download.zip"
const LAST := DIR + "/last.json"
const EXECUTABLE := 493  ## 755 em octal: no Linux o arquivo novo precisa poder rodar
const AGAIN := 60.0  ## s entre duas perguntas ao site, com o menu aberto
const GOOD_NEWS := 5.0  ## s mostrando que a versão está em dia

enum State { IDLE, CHECKING, DOWNLOADING, UNPACKING, READY_TO_GO, BLOCKED, FAILED }

static var one: Updater

var state := State.IDLE
var found := {}  ## {build, version, file, sha256}
var _http: HTTPRequest
var _checked := -INF
var _quiet := false  ## pergunta de rotina: só fala se achar versão nova
var _fine_until := -INF
var _worker: Thread


## Número da versão publicada; 0 = aberto pelo editor ou exportado à mão: esses não se atualizam.
static func build() -> int:
	return int(ProjectSettings.get_setting("application/config/build", 0))


static func can_update() -> bool:
	return build() > 0 and OS.has_feature("template") and platform() != ""


static func platform() -> String:
	if OS.has_feature("web") or not OS.has_feature("x86_64"):
		return ""
	return {"Windows": "windows", "Linux": "linux"}.get(OS.get_name(), "")


## Chamado sempre que o menu abre. Fica na raiz: a descarga continua durante a luta.
static func start(tree: SceneTree) -> void:
	if not can_update():
		return
	if not is_instance_valid(one):
		one = Updater.new()
		one.name = "Updater"
		one.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(one)
	one._check.call_deferred()


## Endereço do site; o teste do CI troca pelo servidor dele.
static func source() -> String:
	var other := OS.get_environment("NEON_UPDATE_URL")
	return other if other != "" else URL


## O que o site publicou para esta plataforma, se for mais novo que `mine`; vazio = nada a fazer.
static func newer(manifest: Variant, mine: int, on: String) -> Dictionary:
	if not manifest is Dictionary or not (manifest as Dictionary).get(on) is Dictionary:
		return {}
	var item: Dictionary = manifest[on]
	var number := int(manifest.get("build", 0))
	var file := str(item.get("file", ""))
	var sha := str(item.get("sha256", ""))
	if number <= mine or file == "" or file.contains("/") or sha.length() != 64:
		return {}
	return {"build": number, "version": str(manifest.get("version", "")), "file": file, "sha256": sha}


static func _now() -> float:
	return Time.get_ticks_msec() * 0.001


## O menu chama a cada quadro: com ele parado, a pergunta se repete a cada `AGAIN`.
func poll() -> void:
	_check()


func _check() -> void:
	if not state in [State.IDLE, State.FAILED] or _now() - _checked < AGAIN:
		return
	_quiet = state == State.IDLE and _checked > -INF
	_checked = _now()
	DirAccess.make_dir_recursive_absolute(DIR)
	state = State.CHECKING
	found = {}
	# O horário no endereço evita a resposta guardada: o site a repete por até 10 min.
	var body: PackedByteArray = await _fetch("%s?t=%d" % [source(), int(Time.get_unix_time_from_system())], "")
	var manifest: Variant = JSON.parse_string(body.get_string_from_utf8()) if not body.is_empty() else null
	if not manifest is Dictionary:
		state = State.IDLE if _quiet else State.FAILED
		return
	found = newer(manifest, build(), platform())
	if found.is_empty():
		state = State.IDLE
		if not _quiet:
			_fine_until = _now() + GOOD_NEWS
		return
	if int(_read(READY).get("build", 0)) == int(found.build) and FileAccess.file_exists(FILE):
		state = State.READY_TO_GO  # já baixada em outra vez
		return
	state = State.DOWNLOADING
	# O número no endereço evita receber do cache o arquivo de uma versão anterior.
	await _fetch("%s/%s?b=%d" % [source().get_base_dir(), found.file, found.build], ZIP)
	state = State.UNPACKING
	_worker = Thread.new()
	_worker.start(_unpack.bind(str(found.sha256)))
	while _worker.is_alive():
		await get_tree().process_frame
	var fine: bool = _worker.wait_to_finish()
	_worker = null
	DirAccess.remove_absolute(ZIP)
	if fine:
		_write(READY, found)
	state = State.READY_TO_GO if fine else State.FAILED


func _fetch(url: String, to_file: String) -> PackedByteArray:
	_http = HTTPRequest.new()
	_http.download_file = to_file
	_http.timeout = 0.0 if to_file != "" else 15.0
	add_child(_http)
	var body := PackedByteArray()
	if _http.request(url, ["Cache-Control: no-cache"]) == OK:
		var got: Array = await _http.request_completed
		if got[0] == HTTPRequest.RESULT_SUCCESS and got[1] == 200:
			body = got[3]
		elif to_file != "":
			DirAccess.remove_absolute(to_file)
	_http.queue_free()
	_http = null
	return body


## Numa thread: são mais de 100 MB.
static func _unpack(sha: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(ZIP) != OK:
		return false
	var files := zip.get_files()
	var out := FileAccess.open(FILE, FileAccess.WRITE) if files.size() == 1 else null
	if out != null:
		out.store_buffer(zip.read_file(files[0]))
		out.close()
	zip.close()
	if out != null and FileAccess.get_sha256(FILE) == sha:
		return true
	DirAccess.remove_absolute(FILE)
	return false


func _exit_tree() -> void:
	if _worker != null:
		_worker.wait_to_finish()


## 0 a 1.
func progress() -> float:
	if state != State.DOWNLOADING or _http == null or _http.get_body_size() <= 0:
		return 0.0
	return float(_http.get_downloaded_bytes()) / _http.get_body_size()


func text() -> String:
	match state:
		State.IDLE:
			return "VERSÃO EM DIA" if _now() < _fine_until else ""
		State.CHECKING:
			return "" if _quiet else "PROCURANDO ATUALIZAÇÃO"
		State.DOWNLOADING:
			return "BAIXANDO ATUALIZAÇÃO  %d%%" % int(progress() * 100.0)
		State.UNPACKING:
			return "PREPARANDO ATUALIZAÇÃO"
		State.READY_TO_GO:
			return "ATUALIZAR PARA %s E REINICIAR" % found.get("version", "")
		State.BLOCKED:
			return "SEM PERMISSÃO NESTA PASTA: BAIXAR DO SITE"
		State.FAILED:
			return "SEM RESPOSTA DO SITE: TENTAR DE NOVO" if found.is_empty() else "A ATUALIZAÇÃO FALHOU: TENTAR DE NOVO"
	return ""


func press() -> void:
	if state == State.FAILED:
		_checked = -INF
		_check()
	elif state == State.BLOCKED:
		OS.shell_open(URL.get_base_dir() + "/JustaDeNeon.zip")
	elif state == State.READY_TO_GO and not apply(get_tree()):
		state = State.BLOCKED


## Ao abrir o jogo: tem uma versão guardada? Troca e reabre. Verdadeiro = este processo vai fechar.
static func apply_waiting(tree: SceneTree) -> bool:
	if not can_update():
		return false
	var exe := OS.get_executable_path()
	DirAccess.remove_absolute(exe + ".old")  # sobra da última troca
	var last := _read(LAST)
	if int(last.get("build", 0)) != build():
		DirAccess.make_dir_recursive_absolute(DIR)
		_write(LAST, {"build": build()})
	var ready := _read(READY)
	if ready.is_empty():
		return false
	if int(ready.get("build", 0)) <= build():
		_forget()
		return false
	return apply(tree)


static func apply(tree: SceneTree) -> bool:
	var ready := _read(READY)
	if ready.is_empty() or FileAccess.get_sha256(FILE) != str(ready.get("sha256", "")):
		_forget()
		return false
	var exe := OS.get_executable_path()
	if not swap(FILE, exe):
		return false
	_forget()  # antes de reabrir: se algo der errado, não fica reabrindo para sempre
	var args := OS.get_cmdline_args()
	if DisplayServer.get_name() == "headless":  # o teste do CI roda sem tela
		args.append("--headless")
	OS.create_process(exe, args)
	tree.quit()
	return true


## Põe `fresh` no lugar de `exe`. O sistema deixa renomear um programa aberto, mas não escrever nele: o atual
## vira ".old". Se a troca falhar no meio, o atual volta.
static func swap(fresh: String, exe: String) -> bool:
	var next := exe + ".new"
	if not FileAccess.file_exists(fresh):
		return false
	if DirAccess.copy_absolute(fresh, next, EXECUTABLE) != OK:
		DirAccess.remove_absolute(next)
		return false
	DirAccess.remove_absolute(exe + ".old")
	if DirAccess.rename_absolute(exe, exe + ".old") != OK:
		DirAccess.remove_absolute(next)
		return false
	if DirAccess.rename_absolute(next, exe) != OK:
		DirAccess.rename_absolute(exe + ".old", exe)
		DirAccess.remove_absolute(next)
		return false
	return true


static func _forget() -> void:
	DirAccess.remove_absolute(READY)
	DirAccess.remove_absolute(FILE)


static func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}


static func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
