#!/usr/bin/env bash
# Hook Stop: fala a seção 🔊 da última resposta (do último marcador até o fim).
# Só age se a voz estiver ligada (`voice on`).
# Variáveis de apoio: VOZ_FORCAR=1 ignora a flag; VOZ_SECO=1 só imprime o que falaria;
# VOZ_DEBUG=1 guarda a última entrada do hook em $ESTADO/ultimo-stop.json.
source "$(dirname "$(readlink -f "$0")")/../config.sh"
entrada=$(cat)
[ -f "$FLAG" ] || [ -n "${VOZ_FORCAR:-}" ] || exit 0
mkdir -p "$ESTADO"
[ -n "${VOZ_DEBUG:-}" ] && printf '%s' "$entrada" > "$ESTADO/ultimo-stop.json"

msg=$(printf '%s' "$entrada" | jq -r '.last_assistant_message // empty')
[ -z "$msg" ] && exit 0

# Seção falada: da última linha que começa com 🔊 até o fim da resposta.
fala=$(printf '%s\n' "$msg" | awk '/^🔊/ {buf=""; on=1; sub(/^🔊 */,"")} on {buf = buf $0 "\n"} END {printf "%s", buf}')
[ -z "$fala" ] && exit 0                       # sem seção 🔊: fica em silêncio

# Limpeza para fala: markdown, URLs, marcadores de lista; garante pontuação no fim de cada linha.
fala=$(printf '%s' "$fala" \
  | sed -e 's/```//g' -e 's/[`*#_|]//g' -e 's#https\?://[^[:space:]]*##g' \
        -e 's/^[[:space:]]*\(-\|•\)[[:space:]]*//' -e '/^[[:space:]]*$/d' \
        -e 's/\([^.!?:;,[:space:]]\)[[:space:]]*$/\1./' \
  | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g; s/^ //; s/ $//')

# Teto de tamanho: corta no fim da última frase completa dentro do limite.
if [ "${#fala}" -gt "$VOZ_MAX_CHARS" ]; then
  corte=${fala:0:$VOZ_MAX_CHARS}
  aparado=$(printf '%s' "$corte" | sed -n 's/^\(.*[.!?]\)[^.!?]*$/\1/p')
  fala=${aparado:-$corte}
fi
[ -z "$fala" ] && exit 0

if [ -n "${VOZ_SECO:-}" ]; then echo "[falaria ${#fala} caracteres] $fala"; exit 0; fi
parar_fala

if [ "$MOTOR" = "piper" ]; then
  out=$(mktemp --suffix=.wav)
  printf '%s' "$fala" | "$RAIZ/piper-venv/bin/python" -I -m piper \
      -m "$RAIZ/piper-models/$VOZ.onnx" --length-scale "$PIPER_VELOCIDADE" \
      --noise-scale "$PIPER_ENTONACAO" --noise-w-scale "$PIPER_VARIACAO" \
      --sentence-silence "$PIPER_PAUSA" -f "$out" >/dev/null 2>&1
  pw-play --volume "$PIPER_VOLUME" "$out" &
  pid=$!; echo "$pid" > "$PIDF"
  vigiar_microfone "$pid"                      # corta se o microfone abrir durante a fala
  wait "$pid" 2>/dev/null; rm -f "$out"
else
  spd-say -l pt -r "$RH_VELOCIDADE" -i "$RH_VOLUME" -- "$fala"
fi
exit 0
