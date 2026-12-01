#!/usr/bin/env bash
# Instala o ambiente de voz local (Piper) e o comando `voice`. Pode ser rodado de novo sem problema.
#
# Uso:  ./setup.sh [--registrar-hooks [arquivo-de-settings]]
#
# Sem argumentos, NÃO altera nenhuma configuração do Claude Code: só prepara o ambiente
# e gera settings.teste.json para uso com `claude --settings settings.teste.json`.
# Com --registrar-hooks, acrescenta os hooks ao arquivo (padrão: ~/.claude/settings.json),
# sem remover os existentes e guardando backup em <arquivo>.bak-voice.
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/config.sh"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
PIPER_PACOTE="piper-tts==1.8.0"

REGISTRAR=""; ALVO="$HOME/.claude/settings.json"
while [ $# -gt 0 ]; do
  case "$1" in
    --registrar-hooks) REGISTRAR=1; if [ $# -gt 1 ] && [[ "$2" != --* ]]; then ALVO="$2"; shift; fi ;;
    *) echo "argumento desconhecido: $1" >&2; exit 1 ;;
  esac
  shift
done

faltando=()
for c in uv jq pw-play; do command -v "$c" >/dev/null || faltando+=("$c"); done
if [ ${#faltando[@]} -gt 0 ]; then
  echo "faltam dependências: ${faltando[*]}" >&2
  echo "  uv: https://docs.astral.sh/uv/  |  jq e pw-play (pipewire): pacote da sua distro" >&2
  exit 1
fi

PY="$RAIZ/piper-venv/bin/python"
if ! "$PY" -I -c "import piper" 2>/dev/null; then
  echo "==> criando ambiente do Piper"
  rm -rf "$RAIZ/piper-venv"
  uv venv --python 3.12 "$RAIZ/piper-venv"
  uv pip install --python "$PY" "$PIPER_PACOTE"
else
  echo "==> ambiente do Piper já existe"
fi

if [ ! -f "$RAIZ/piper-models/$VOZ.onnx" ]; then
  echo "==> baixando a voz $VOZ (≈61 MB)"
  mkdir -p "$RAIZ/piper-models"
  "$PY" -I -m piper.download_voices "$VOZ" --download-dir "$RAIZ/piper-models"
else
  echo "==> voz $VOZ já existe"
fi

mkdir -p "$BIN_DIR" "$ESTADO"
ln -sf "$RAIZ/bin/voice" "$BIN_DIR/voice"
echo "==> comando instalado: $BIN_DIR/voice"

HOOKS_TESTE=$(jq -n --arg s "$RAIZ/hooks/falar.sh" --arg p "$RAIZ/hooks/prompt.sh" '{hooks:{
  Stop:[{hooks:[{type:"command",command:$s,async:true,timeout:30}]}],
  UserPromptSubmit:[{hooks:[{type:"command",command:$p,timeout:10}]}]}}')
printf '%s\n' "$HOOKS_TESTE" > "$RAIZ/settings.teste.json"
echo "==> gerado settings.teste.json (uso: claude --settings $RAIZ/settings.teste.json)"

if [ -n "$REGISTRAR" ]; then
  [ -f "$ALVO" ] || echo '{}' > "$ALVO"
  jq empty "$ALVO"                                   # aborta se o JSON atual já estiver inválido
  [ -f "$ALVO.bak-voice" ] || cp -p "$ALVO" "$ALVO.bak-voice"
  jq --arg s "$RAIZ/hooks/falar.sh" --arg p "$RAIZ/hooks/prompt.sh" '
    def tem($ev; $cmd): ((.hooks[$ev] // []) | any(.[]; any(.hooks[]?; .command == $cmd)));
    (if tem("Stop"; $s) then . else .hooks.Stop += [{hooks:[{type:"command",command:$s,async:true,timeout:30}]}] end)
    | (if tem("UserPromptSubmit"; $p) then . else .hooks.UserPromptSubmit += [{hooks:[{type:"command",command:$p,timeout:10}]}] end)
  ' "$ALVO" > "$ALVO.tmp"
  jq empty "$ALVO.tmp"
  chmod --reference="$ALVO" "$ALVO.tmp"
  mv "$ALVO.tmp" "$ALVO"
  echo "==> hooks registrados em $ALVO (backup: $ALVO.bak-voice). Abra uma sessão nova do Claude Code."
fi

echo
echo "Pronto. A voz começa DESLIGADA. Dentro do Claude Code:  ! voice on   |   ! voice off"
echo "Teste rápido de áudio fora do Claude:  voice test"
