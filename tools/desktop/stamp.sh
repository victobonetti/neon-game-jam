#!/usr/bin/env bash
# Escreve no project.godot a versão desta publicação (ADR-127). Uso: stamp.sh <número do build>
# Maior e menor vêm do project.godot, mudados à mão. O último número é contado: quantos merges entraram na
# main depois do que mudou aquela linha. Precisa do histórico inteiro do git.
set -euo pipefail
cd "$(dirname "$0")/../../game"
BASE="$(sed -n 's/^config\/version="\([0-9]*\.[0-9]*\).*"/\1/p' project.godot)"
test -n "$BASE"
SINCE="$(git log -1 --format=%H -G'^config/version=' -- project.godot)"
test -n "$SINCE"
COUNT="$(git rev-list --count --first-parent "$SINCE..HEAD")"
PATCH=$((COUNT > 0 ? COUNT - 1 : 0))  # o merge que mudou a linha é o .0
sed -i -e '/^config\/build=/d' -e "s/^config\/version=.*/config\/version=\"${BASE}.${PATCH}\"\nconfig\/build=${1:?}/" project.godot
echo "${BASE}.${PATCH}"
