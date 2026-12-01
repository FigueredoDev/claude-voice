# claude-voice

Resposta falada, 100% local, para o Claude Code. Você usa o `/voice` nativo (ditado) para falar,
e um hook faz uma voz local (Piper, pt-BR) ler uma versão falada e resumida de cada resposta.
Nada sai da máquina: não há chamada de API de voz, só o download único do modelo da voz.

## Como funciona

- O Claude termina cada resposta com uma **seção falada que começa com 🔊**: o que achou, os números que
  importam, a recomendação e a decisão pendente, em português simples. O tamanho é proporcional à resposta
  (uma ou duas frases nas simples; de 60 a 110 palavras nas análises). O texto longo fica só na tela.
- O hook `Stop` (`hooks/falar.sh`) lê tudo **do último marcador 🔊 até o fim da resposta**, limpa markdown,
  listas e URLs, corta no fim de uma frase se passar de `VOZ_MAX_CHARS` (padrão 950, cerca de 48 s) e fala.
  Sem seção 🔊, fica em silêncio.
- O hook `UserPromptSubmit` (`hooks/prompt.sh`) corta a fala quando você envia um novo prompt e,
  **só com a voz ligada**, injeta a instrução da seção 🔊 (`instrucao.txt`). Desligada, não gasta token.
- **Corte ao falar:** enquanto a voz fala, o `falar.sh` observa o PipeWire (`pactl`). Se algum programa abrir o
  microfone (por exemplo o push-to-talk do `/voice`), a fala é cortada na hora. Gravações que já estavam abertas
  quando a fala começou são ignoradas. Desative com `CORTAR_AO_GRAVAR=0` no `config.sh`.
- A chave liga/desliga é um arquivo-flag em `~/.local/state/claude-voice/ativo`. Vale para todas as sessões abertas.

## Instalação

Requisitos: `uv`, `jq` e `pw-play` (PipeWire). Linux.

```bash
./setup.sh                                  # prepara venv, baixa a voz, instala o comando `voice`
./setup.sh --registrar-hooks                # idem + acrescenta os hooks ao ~/.claude/settings.json
```

Sem `--registrar-hooks`, nenhuma configuração do Claude Code é alterada. Para testar isolado:

```bash
claude --settings ./settings.teste.json
```

Com `--registrar-hooks`, os hooks são **acrescentados** (os existentes ficam), com backup em
`settings.json.bak-voice`. Hooks só são lidos no início da sessão: abra uma sessão nova.

## Uso

Dentro do Claude Code, use o prefixo `!` (roda no shell, sem gastar turno do modelo):

```
! voice on       liga
! voice off      desliga e corta a fala
! voice status
```

Fora do Claude: `voice test` toca uma frase de exemplo.

## Ajustes

Tudo em `config.sh`: voz, velocidade (`PIPER_VELOCIDADE`), entonação, pausa, volume.
`ferramentas/variar.sh` toca a mesma frase com variações para você escolher de ouvido.
`MOTOR=rhvoice` troca para a voz do speech-dispatcher do sistema.

## Privacidade

O texto falado é processado localmente. O hook lê apenas a linha 🔊 da resposta.
`VOZ_DEBUG=1` grava a última entrada do hook em `~/.local/state/claude-voice/ultimo-stop.json`
(contém a resposta inteira; use só para depurar).

## Limitações conhecidas

- A voz do Piper é neural, mas ainda soa sintética, e siglas/anglicismos saem com fonética de português.
- O corte ao falar depende de o `/voice` aparecer como gravação ativa no PipeWire e precisa do `pactl`.
  Para conferir enquanto segura o push-to-talk: `watch -n0.2 'LC_ALL=C pactl list short source-outputs'`.
- Sem fone de ouvido, o microfone pode captar a própria fala nos instantes antes do corte.
