class_name ShaderCache
extends RefCounted
## Shaders escritos no código, um só por texto (ADR-75). Criar um `Shader` novo para cada moto ou a
## cada luta faz o navegador compilar tudo de novo, mesmo sendo igual, e a tela congela.

static var _cache := {}


static func from_code(code: String) -> Shader:
	if not _cache.has(code):
		var shader := Shader.new()
		shader.code = code
		_cache[code] = shader
	return _cache[code]
