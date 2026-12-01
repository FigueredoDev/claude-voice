#!/usr/bin/env bash
# Hook UserPromptSubmit: corta a fala em andamento e, se a voz estiver ligada,
# injeta a instrução da linha 🔊 como contexto. Desligada, não injeta nada (zero tokens).
source "$(dirname "$(readlink -f "$0")")/../config.sh"
cat >/dev/null
parar_fala
[ -f "$FLAG" ] || exit 0
jq -n --arg t "$(cat "$RAIZ/instrucao.txt")" \
  '{hookSpecificOutput:{hookEventName:"UserPromptSubmit",additionalContext:$t}}'
