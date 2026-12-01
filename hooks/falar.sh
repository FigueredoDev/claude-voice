#!/usr/bin/env bash
# Hook Stop: fala a linha 🔊 da última resposta. Só age se a voz estiver ligada (`voice on`).
# Variáveis de apoio: VOZ_FORCAR=1 ignora a flag; VOZ_SECO=1 só imprime o que falaria;
# VOZ_DEBUG=1 guarda a última entrada do hook em $ESTADO/ultimo-stop.json.
source "$(dirname "$(readlink -f "$0")")/../config.sh"
entrada=$(cat)
[ -f "$FLAG" ] || [ -n "${VOZ_FORCAR:-}" ] || exit 0
mkdir -p "$ESTADO"
[ -n "${VOZ_DEBUG:-}" ] && printf '%s' "$entrada" > "$ESTADO/ultimo-stop.json"

msg=$(printf '%s' "$entrada" | jq -r '.last_assistant_message // empty')
[ -z "$msg" ] && exit 0
fala=$(printf '%s\n' "$msg" | sed -n 's/^🔊 *//p' | tail -1)
[ -z "$fala" ] && exit 0                       # sem linha 🔊: fica em silêncio
fala=$(printf '%s' "$fala" | sed 's/[`*#_]//g')

if [ -n "${VOZ_SECO:-}" ]; then echo "[falaria] $fala"; exit 0; fi
parar_fala

if [ "$MOTOR" = "piper" ]; then
  out=$(mktemp --suffix=.wav)
  printf '%s' "$fala" | "$RAIZ/piper-venv/bin/python" -I -m piper \
      -m "$RAIZ/piper-models/$VOZ.onnx" --length-scale "$PIPER_VELOCIDADE" \
      --noise-scale "$PIPER_ENTONACAO" --noise-w-scale "$PIPER_VARIACAO" \
      --sentence-silence "$PIPER_PAUSA" -f "$out" >/dev/null 2>&1
  pw-play --volume "$PIPER_VOLUME" "$out" &
  echo $! > "$PIDF"; wait $!; rm -f "$out"
else
  spd-say -l pt -r "$RH_VELOCIDADE" -i "$RH_VOLUME" -- "$fala"
fi
exit 0
