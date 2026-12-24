#!/usr/bin/env bash
# Exporta o executável com o número da versão e escreve o latest.json que o jogo consulta (ADR-126).
# Uso: export.sh <godot> <número> <pasta de saída> [Windows|Linux]
set -euo pipefail
GODOT="$1"; BUILD="$2"; mkdir -p "$3"; OUT="$(cd "$3" && pwd)"; ON="${4:-Windows}"
cd "$(dirname "$0")/../../game"
TMP="$(mktemp -d)"
cp project.godot "$TMP/project.godot.keep"
trap 'cp "$TMP/project.godot.keep" project.godot' EXIT
sed -i "s/^config\/version=.*/&\nconfig\/build=${BUILD}/" project.godot
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
if [ "$ON" = Windows ]; then NAME=JustaDeNeon.exe; ZIP=JustaDeNeon.zip; else NAME=JustaDeNeon.x86_64; ZIP=JustaDeNeon-linux.zip; fi
"$GODOT" --headless --path . --export-release "$ON" "$TMP/$NAME"
test "$(stat -c %s "$TMP/$NAME")" -gt 50000000
SHA="$(sha256sum "$TMP/$NAME" | cut -d' ' -f1)"
(cd "$TMP" && zip -q -9 -m "$ZIP" "$NAME")
mv -f "$TMP/$ZIP" "$OUT/$ZIP"
printf '{"build": %d, "version": "%s", "%s": {"file": "%s", "sha256": "%s"}}\n' \
	"$BUILD" "$VERSION" "${ON,,}" "$ZIP" "$SHA" > "$OUT/latest.json"
cat "$OUT/latest.json"
