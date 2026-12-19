# Ambiente local

## Requisitos
- **Godot 4.8 estável** (versão padrão, não a .NET). Download em https://godotengine.org/download (decisão em ADR-03).
- Git.

## Abrir o projeto
1. Clone o repositório.
2. No Godot, use **Importar** e selecione `game/project.godot`.
3. F5 roda o jogo. Hoje ele abre só a cena provisória de boot (ADR-09).

## Rodar em headless (linha de comando)
```bash
godot --headless --path game --import
```

## Rodar os testes
```bash
godot --headless --path game --script res://tests/run_all.gd
```

## Exportar para Web localmente
1. Instale os export templates 4.8: *Editor → Gerenciar modelos de exportação*.
2. Exporte:
```bash
godot --headless --path game --export-release "Web" ../build/web/index.html
```
3. Sirva a pasta com um servidor HTTP. Abrir o arquivo direto (`file://`) não funciona.
```bash
python3 -m http.server 8000 --directory build/web
```
4. Abra http://localhost:8000.

## Rodar o legado (referência)
Importe `Legado/project.godot` no mesmo Godot 4.8. Testes do legado:
```bash
godot --headless --path Legado --script res://testes/pilotagem.gd
```
```bash
godot --headless --path Legado --script res://testes/combate.gd
```
