# Configuração compartilhada por todos os scripts. Ajuste voz e velocidade aqui.
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ESTADO="${XDG_STATE_HOME:-$HOME/.local/state}/claude-voice"
FLAG="$ESTADO/ativo"          # existe = voz ligada (padrão: desligada)
PIDF="$ESTADO/falando.pid"    # pid do leitor em andamento (líder do seu grupo de processos)
# Arquivos temporários (última resposta, trechos de áudio): pasta privada (700) e volátil.
TEMPO="${CLAUDE_VOICE_TEMPO:-${XDG_RUNTIME_DIR:-/tmp}/claude-voice-$(id -u)}"

MOTOR=piper                   # piper | rhvoice (rhvoice usa o speech-dispatcher; sem pausa)
VOZ=pt_BR-faber-medium
PIPER_VELOCIDADE=1.05         # length-scale: <1 mais rápido, >1 mais lento (padrão do modelo: 1.0)
PIPER_VELOCIDADE_LER=0.85     # velocidade do `voice ler` (resposta inteira): um pouco mais rápida que a do resumo
PIPER_ENTONACAO=0.85          # noise-scale: maior = mais variação de entonação (padrão 0.667)
PIPER_VARIACAO=0.95           # noise-w-scale: variação no ritmo das sílabas (padrão 0.8)
PIPER_PAUSA=0.2               # segundos de silêncio entre frases
: "${PIPER_VOLUME:=0.6}"      # 0 a 1.0
VOZ_MAX_CHARS=950             # teto da fala resumida (≈140 palavras); corta no fim de uma frase
: "${BLOCO_CHARS:=400}"       # tamanho de cada trecho sintetizado (o próximo é gerado enquanto o atual toca)
RH_VELOCIDADE=-20             # -100..100
RH_VOLUME=-25                 # -100..100

# O que fazer quando um programa abre o microfone durante a fala (ex.: push-to-talk do /voice):
#   pausar = pausa e retoma quando o microfone fecha | cortar = interrompe de vez | nada = ignora
: "${AO_GRAVAR:=pausar}"

preparar_tempo() {
  mkdir -p -m 700 "$TEMPO" 2>/dev/null
  if [ ! -O "$TEMPO" ] || [ -L "$TEMPO" ]; then echo "pasta temporária insegura: $TEMPO" >&2; return 1; fi
  chmod 700 "$TEMPO"
}

# Interrompe a leitura em andamento (leitor + player + guardião) e descarta o que faltava.
parar_fala() {
  local g
  if [ -f "$PIDF" ]; then
    g=$(cat "$PIDF" 2>/dev/null)
    # só mexe se o pid ainda for mesmo um leitor nosso (evita atingir um pid reaproveitado)
    if [ -n "$g" ] && tr '\0' ' ' < "/proc/$g/cmdline" 2>/dev/null | grep -q 'falar-texto'; then
      kill -CONT -- "-$g" 2>/dev/null   # um processo pausado só reage ao TERM depois de retomado
      kill -TERM -- "-$g" 2>/dev/null
    fi
    rm -f "$PIDF"
  fi
  [ "$MOTOR" = "rhvoice" ] && spd-say -C 2>/dev/null
  return 0
}

# Quantidade de gravações ativas (microfone realmente em uso, não em pausa).
gravacoes_abertas() { LC_ALL=C pactl list source-outputs 2>/dev/null | grep -c 'Corked: no'; }

# Texto de resposta (markdown) -> uma linha limpa para ser falada.
# Código vira "Trecho de código omitido.", tabelas viram "Tabela omitida."; URLs e marcações somem.
limpar_para_fala() {
  awk '
    /^[[:space:]]*```/ { if (!cerca) { print "Trecho de código omitido."; cerca=1 } else { cerca=0 } ; next }
    cerca { next }
    /^[[:space:]]*\|/ { if (!tabela) { print "Tabela omitida."; tabela=1 } ; next }
    { tabela=0 }
    /^[[:space:]]*(---+|\*\*\*+)[[:space:]]*$/ { next }
    { print }
  ' | sed -e 's#https\?://[^[:space:]]*##g' -e 's/[`*#_]//g' \
        -e 's/^[[:space:]]*\(-\|•\)[[:space:]]\+//' -e 's/^[[:space:]]*[0-9]\+\.[[:space:]]\+//' \
        -e '/^[[:space:]]*$/d' -e 's/\([^.!?:;,[:space:]]\)[[:space:]]*$/\1./' \
    | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g; s/^ //; s/ $//'
}
