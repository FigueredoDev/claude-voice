#!/usr/bin/env bash
# Leitor: sintetiza e toca um arquivo de texto, em trechos (gera o próximo enquanto toca o atual).
# Deve ser iniciado com `setsid -f` para ser líder do próprio grupo de processos e sobreviver ao hook.
# Enquanto toca, um "guardião" observa o microfone (AO_GRAVAR): pausa/retoma ou corta.
source "$(dirname "$(readlink -f "$0")")/../config.sh"
umask 077
arq=${1:?uso: falar-texto.sh arquivo-de-texto [velocidade]}
vel=${2:-$PIPER_VELOCIDADE}                  # length-scale; o `voice ler` passa uma velocidade própria
mkdir -p "$ESTADO"; preparar_tempo || exit 1
[ -s "$arq" ] || exit 0

if [ "$MOTOR" != "piper" ]; then
  spd-say -l pt -r "$RH_VELOCIDADE" -i "$RH_VOLUME" -- "$(cat "$arq")"; exit 0
fi

parar_fala                                   # interrompe a leitura anterior
echo $$ > "$PIDF"
d=$(mktemp -d -p "$TEMPO" run.XXXXXX)
guardiao_pid=""
limpar() {
  [ -n "$guardiao_pid" ] && kill "$guardiao_pid" 2>/dev/null
  rm -rf "$d"
  [ "$(cat "$PIDF" 2>/dev/null)" = "$$" ] && rm -f "$PIDF"
}
trap limpar EXIT
trap 'exit 143' TERM INT

# Divide em trechos de até BLOCO_CHARS, sempre no fim de uma frase.
n=$(python3 -I - "$arq" "$BLOCO_CHARS" "$d" <<'PY'
import re, sys
txt = open(sys.argv[1], encoding="utf-8").read().strip()
lim, out = int(sys.argv[2]), sys.argv[3]
chunks, cur = [], ""
for f in re.split(r'(?<=[.!?])\s+', txt):
    if cur and len(cur) + 1 + len(f) > lim:
        chunks.append(cur); cur = f
    else:
        cur = (cur + " " + f).strip()
if cur: chunks.append(cur)
for i, c in enumerate(chunks):
    open(f"{out}/{i}.txt", "w", encoding="utf-8").write(c)
print(len(chunks))
PY
)
[ "${n:-0}" -ge 1 ] || exit 0

sintetizar() {  # $1 = texto, $2 = wav de saída
  "$RAIZ/piper-venv/bin/python" -I -m piper -m "$RAIZ/piper-models/$VOZ.onnx" \
    --length-scale "$vel" --noise-scale "$PIPER_ENTONACAO" \
    --noise-w-scale "$PIPER_VARIACAO" --sentence-silence "$PIPER_PAUSA" -f "$2" < "$1" >/dev/null 2>&1
}

guardiao() {
  [ "$AO_GRAVAR" = "nada" ] && return 0
  command -v pactl >/dev/null || return 0
  local base paused=0 p
  base=$(gravacoes_abertas)                  # gravações que já existiam não contam
  while sleep 0.15; do
    p=$(cat "$d/player.pid" 2>/dev/null)
    if [ "$(gravacoes_abertas)" -gt "$base" ]; then
      if [ "$AO_GRAVAR" = "cortar" ]; then
        kill -CONT -- "-$$" 2>/dev/null; kill -TERM -- "-$$" 2>/dev/null; return 0
      fi
      [ -n "$p" ] && kill -STOP "$p" 2>/dev/null   # repetir é inofensivo: cobre o trecho seguinte também
      paused=1
    elif [ "$paused" = 1 ]; then
      [ -n "$p" ] && kill -CONT "$p" 2>/dev/null
      paused=0
    fi
  done
}
guardiao & guardiao_pid=$!

sintetizar "$d/0.txt" "$d/0.wav"
for ((i = 0; i < n; i++)); do
  s=""
  if ((i + 1 < n)); then sintetizar "$d/$((i + 1)).txt" "$d/$((i + 1)).wav" & s=$!; fi
  pw-play --volume "$PIPER_VOLUME" "$d/$i.wav" 2>/dev/null & p=$!
  echo "$p" > "$d/player.pid"
  wait "$p"
  [ -n "$s" ] && wait "$s"
  rm -f "$d/$i.wav"
done
