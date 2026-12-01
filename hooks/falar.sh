#!/usr/bin/env bash
# Hook Stop: guarda a resposta (temporário) e fala a seção 🔊 (do último marcador até o fim).
# Só age se a voz estiver ligada (`voice on`). Volta na hora: quem fala é um processo separado.
# Variáveis de apoio: VOZ_FORCAR=1 ignora a flag; VOZ_SECO=1 só imprime o que falaria;
# VOZ_DEBUG=1 guarda a última entrada do hook em $ESTADO/ultimo-stop.json.
source "$(dirname "$(readlink -f "$0")")/../config.sh"
umask 077
entrada=$(cat)
[ -f "$FLAG" ] || [ -n "${VOZ_FORCAR:-}" ] || exit 0
mkdir -p "$ESTADO"; preparar_tempo || exit 0
[ -n "${VOZ_DEBUG:-}" ] && printf '%s' "$entrada" > "$ESTADO/ultimo-stop.json"

msg=$(printf '%s' "$entrada" | jq -r '.last_assistant_message // empty')
[ -z "$msg" ] && exit 0

# Resposta inteira, só na pasta temporária, para `voice ler`.
printf '%s' "$msg" > "$TEMPO/ultima.txt.tmp" && mv "$TEMPO/ultima.txt.tmp" "$TEMPO/ultima.txt"

# Seção falada: da última linha que começa com 🔊 até o fim da resposta.
secao=$(printf '%s\n' "$msg" | awk '/^🔊/ {buf=""; on=1; sub(/^🔊 */,"")} on {buf = buf $0 "\n"} END {printf "%s", buf}')
[ -z "$secao" ] && exit 0                      # sem seção 🔊: fica em silêncio
fala=$(printf '%s' "$secao" | limpar_para_fala)

# Teto de tamanho: corta no fim da última frase completa dentro do limite.
if [ "${#fala}" -gt "$VOZ_MAX_CHARS" ]; then
  corte=${fala:0:$VOZ_MAX_CHARS}
  aparado=$(printf '%s' "$corte" | sed -n 's/^\(.*[.!?]\)[^.!?]*$/\1/p')
  fala=${aparado:-$corte}
fi
[ -z "$fala" ] && exit 0

if [ -n "${VOZ_SECO:-}" ]; then echo "[falaria ${#fala} caracteres] $fala"; exit 0; fi
printf '%s' "$fala" > "$TEMPO/fala.txt"
setsid -f "$RAIZ/lib/falar-texto.sh" "$TEMPO/fala.txt" </dev/null >/dev/null 2>&1
exit 0
