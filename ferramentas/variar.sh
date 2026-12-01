#!/usr/bin/env bash
# Toca a mesma frase com variações dos parâmetros do Piper, para ajustar de ouvido.
source "$(dirname "$(readlink -f "$0")")/../config.sh"
M="$RAIZ/piper-models/$VOZ.onnx"
T="${1:-A fila dá resiliência e tenta de novo sozinha, mas a resposta fica assíncrona. A chamada direta é mais simples, só que acopla os dois lados. Você precisa da resposta na hora, ou aceita assíncrono?}"
tocar() { # nome velocidade entonação variação pausa
  echo "$1  (velocidade $2, entonação $3, variação $4, pausa $5)"
  printf '%s' "$T" | "$RAIZ/piper-venv/bin/python" -I -m piper -m "$M" --length-scale "$2" \
      --noise-scale "$3" --noise-w-scale "$4" --sentence-silence "$5" -f /tmp/variar.wav >/dev/null 2>&1
  pw-play --volume "$PIPER_VOLUME" /tmp/variar.wav; sleep 1
}
tocar "A atual           " "$PIPER_VELOCIDADE" "$PIPER_ENTONACAO" "$PIPER_VARIACAO" "$PIPER_PAUSA"
tocar "B mais lenta      " 1.25 "$PIPER_ENTONACAO" "$PIPER_VARIACAO" "$PIPER_PAUSA"
tocar "C mais expressiva " "$PIPER_VELOCIDADE" 0.95 1.05 "$PIPER_PAUSA"
tocar "D pausas longas   " "$PIPER_VELOCIDADE" "$PIPER_ENTONACAO" "$PIPER_VARIACAO" 0.5
rm -f /tmp/variar.wav
