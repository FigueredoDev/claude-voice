# Configuração compartilhada por todos os scripts. Ajuste voz e velocidade aqui.
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ESTADO="${XDG_STATE_HOME:-$HOME/.local/state}/claude-voice"
FLAG="$ESTADO/ativo"          # existe = voz ligada (padrão: desligada)
PIDF="$ESTADO/falando.pid"

MOTOR=piper                   # piper | rhvoice (rhvoice usa o speech-dispatcher do sistema)
VOZ=pt_BR-faber-medium
PIPER_VELOCIDADE=1.05         # length-scale: <1 mais rápido, >1 mais lento (padrão do modelo: 1.0)
PIPER_ENTONACAO=0.85          # noise-scale: maior = mais variação de entonação (padrão 0.667)
PIPER_VARIACAO=0.95           # noise-w-scale: variação no ritmo das sílabas (padrão 0.8)
PIPER_PAUSA=0.2               # segundos de silêncio entre frases
PIPER_VOLUME=0.6              # 0 a 1.0
VOZ_MAX_CHARS=950             # teto da fala (≈140 palavras, ≈48 s); corta no fim de uma frase
RH_VELOCIDADE=-20             # -100..100
RH_VOLUME=-25                 # -100..100

# Interrompe a fala em andamento, se houver.
parar_fala() {
  if [ -f "$PIDF" ]; then kill "$(cat "$PIDF")" 2>/dev/null; rm -f "$PIDF"; fi
  [ "$MOTOR" = "rhvoice" ] && spd-say -C 2>/dev/null
  return 0
}

# ---- corte ao falar (barge-in) ----
CORTAR_AO_GRAVAR=1            # 1 = corta a fala quando algum programa abre o microfone (ex.: /voice)

# Quantidade de gravações ativas (microfone realmente em uso, não em pausa).
gravacoes_abertas() { LC_ALL=C pactl list source-outputs 2>/dev/null | grep -c 'Corked: no'; }

# O processo existe e não é zumbi?
processo_vivo() { local s; s=$(ps -o stat= -p "$1" 2>/dev/null); [ -n "$s" ] && [ "${s:0:1}" != "Z" ]; }

# Espera a fala (pid $1) terminar. Se, durante ela, surgir uma gravação nova no microfone,
# corta a fala na hora. Gravações que já existiam quando a fala começou são ignoradas.
vigiar_microfone() {
  local pid=$1 base
  [ "$CORTAR_AO_GRAVAR" = "1" ] && command -v pactl >/dev/null || return 0
  base=$(gravacoes_abertas)
  while processo_vivo "$pid"; do
    if [ "$(gravacoes_abertas)" -gt "$base" ]; then kill "$pid" 2>/dev/null; return 0; fi
    sleep 0.15
  done
}
