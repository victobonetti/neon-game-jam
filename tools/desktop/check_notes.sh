#!/usr/bin/env bash
# Confere se a versão que vai sair tem notas no topo de release_notes.gd (ADR-157). Uso: check_notes.sh <versão>
set -euo pipefail
FILE="$(dirname "$0")/../../game/src/boot/release_notes.gd"
TOP="$(grep -m1 -o '"v": "[^"]*"' "$FILE" | cut -d'"' -f4)"
if [ "$TOP" != "${1:?}" ]; then
	echo "A próxima versão é $1 e as notas param em $TOP. Escreva a entrada $1 em game/src/boot/release_notes.gd."
	exit 1
fi
echo "notas da $1: ok"
