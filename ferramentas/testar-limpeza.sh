#!/usr/bin/env bash
# Testes do filtro de fala (lib/limpar.py): URLs, hashes, e-mails, UUIDs e o que NÃO deve ser removido.
source "$(dirname "$(readlink -f "$0")")/../config.sh"
falhas=0
caso() { # esperado, entrada
  local obtido; obtido=$(printf '%b' "$2" | limpar_para_fala)
  if [ "$obtido" = "$1" ]; then echo "ok    $2"; else echo "FALHA $2"; echo "      esperado: $1"; echo "      obtido  : $obtido"; falhas=$((falhas+1)); fi
}
caso 'Veja um link, depois siga.'                     'Veja https://exemplo.com/x, depois siga.'
caso 'O repositório é um link.'                       'O repositório é github.com/FigueredoDev/claude-voice.'
caso 'Acesse um link agora.'                          'Acesse www.exemplo.com.br agora'
caso 'Publiquei os commits no remoto.'                'Publiquei os commits (`6daa350..6b1cae9`) no remoto.'
caso 'O commit e o foram enviados.'                   'O commit 4bb00d2 e o 6b1cae9 foram enviados.'
caso 'Hash (40 caracteres).'                          'Hash a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0 (40 caracteres)'
caso 'Fale com um e-mail hoje.'                       'Fale com jhonata@exemplo.com.br hoje'
caso 'id um identificador ok.'                        'id 550e8400-e29b-41d4-a716-446655440000 ok'
caso 'Resultado. Veja isto em um link: Trecho de código omitido. Tabela omitida. item um. item dois. Fim.' \
     '## Resultado\nVeja **isto** em https://x.com/a:\n```bash\nrm -rf /\n```\n| a | b |\n|---|---|\n| 1 | 2 |\n- item um\n1. item dois\nFim.'
caso 'variável PIPER VELOCIDADE ajustada.'            'variável PIPER_VELOCIDADE ajustada'
# o que NÃO pode ser removido:
caso 'A palavra defaced e a versão 1.2.3 em 2026-12-01 com o arquivo config.sh e README.md.' \
     'A palavra defaced e a versão 1.2.3 em 2026-12-01 com o arquivo config.sh e README.md.'
caso 'Tamanho 1234567 bytes.'                         'Tamanho 1234567 bytes'
caso 'cor abc123 ok.'                                 'cor abc123 ok'
caso 'Usei node.js e settings.json hoje.'             'Usei node.js e settings.json hoje'
[ "$falhas" -eq 0 ] && echo "todos os casos passaram" || { echo "$falhas falha(s)"; exit 1; }
