#!/usr/bin/env python3
"""Limpa o markdown de uma resposta para ser falado. Lê stdin e escreve UMA linha em stdout.

- código em bloco  -> "Trecho de código omitido."      - tabela -> "Tabela omitida."
- URLs (com ou sem http), domínios com caminho -> "um link"
- e-mails -> "um e-mail"     - UUIDs -> "um identificador"
- hashes de commit (7 a 40 caracteres hexadecimais, com número e letra) e intervalos a..b -> removidos
"""
import re
import sys

TLD = r"(?:com|org|net|io|dev|app|ai|co|me|tech|info|gov|edu|br|us|uk|pt|ly)"
FIM_URL = r"[^\s.,;:!?)\]>\"'`]"          # uma URL não termina em pontuação

EMAIL = re.compile(r"[\w.%+-]+@[\w-]+(?:\.[\w-]+)+")
URL_PROTOCOLO = re.compile(
    rf"(?:https?|ftp|ssh|git)://[^\s)>\]]*{FIM_URL}|www\.[^\s)>\]]*{FIM_URL}", re.I)
DOMINIO = re.compile(
    r"(?<![\w@./-])(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+" + TLD +
    rf"(?:\.[a-z]{{2}})?(?::\d+)?(?:/[^\s)>\]]*{FIM_URL})?(?![\w-])", re.I)
UUID = re.compile(r"\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b", re.I)
_HASH = r"(?=[0-9a-f]*\d)(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}"
HASH = re.compile(rf"(?<![\w-]){_HASH}(?:\.{{2,3}}{_HASH})?(?![\w-])", re.I)


def limpar(texto: str) -> str:
    saida, cerca, tabela = [], False, False
    for linha in texto.splitlines():
        if re.match(r"\s*```", linha):
            if not cerca:
                saida.append("Trecho de código omitido.")
            cerca, tabela = not cerca, False
            continue
        if cerca:
            continue
        if re.match(r"\s*\|", linha):
            if not tabela:
                saida.append("Tabela omitida.")
                tabela = True
            continue
        tabela = False
        if re.fullmatch(r"\s*(-{3,}|\*{3,})\s*", linha):
            continue
        l = EMAIL.sub("um e-mail", linha)
        l = URL_PROTOCOLO.sub("um link", l)
        l = DOMINIO.sub("um link", l)
        l = UUID.sub("um identificador", l)
        l = HASH.sub("", l)
        l = re.sub(r"^\s*>+\s?", "", l)                       # citação
        l = re.sub(r"^\s*(?:[-•]|\d+\.)\s+", "", l)           # marcador de lista
        l = re.sub(r"[`*#]", "", l).replace("_", " ")
        l = re.sub(r"\(\s*\)|\[\s*\]", "", l)                 # parênteses vazios que sobraram
        l = re.sub(r"\s+([.,;:!?])", r"\1", l)
        l = re.sub(r"\s+", " ", l).strip()
        l = re.sub(r"^[,;:]\s*", "", l)
        if not l:
            continue
        if not re.search(r"[.!?:;,]$", l):
            l += "."
        saida.append(l)
    return " ".join(saida)


if __name__ == "__main__":
    sys.stdout.write(limpar(sys.stdin.read()))
