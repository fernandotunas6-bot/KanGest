#!/usr/bin/env sh
# Gera os pares de chaves RSA do produtor do KanGest numa pasta FORA do repositório (docs/CERTIFICACAO-AGT.md).
#
#   sh scripts/gerar-chaves-produtor.sh [pasta]        (por omissão: ~/.kangest-produtor)
#
# - agt-documentos.pem: assina os documentos (hash do SAF-T). 1024 bits, como pedem as regras da AGT
#   (assinatura de 172 caracteres, o tamanho do campo Hash do SAF-T). Mude com KANGEST_BITS_DOCUMENTOS.
# - fe-software.pem: chave de software da Facturação Electrónica. 2048 bits no mínimo (KANGEST_BITS_FE).
# As públicas (*.pub.pem) entregam-se à AGT no Portal do Parceiro. As privadas nunca saem desta máquina: não vão
# para o repositório, nem para emails ou conversas.
set -eu
umask 077
DESTINO="${1:-$HOME/.kangest-produtor}"
BITS_DOC="${KANGEST_BITS_DOCUMENTOS:-1024}"
BITS_FE="${KANGEST_BITS_FE:-2048}"
[ "$BITS_FE" -ge 2048 ] || { echo "A chave da Facturação Electrónica tem de ter pelo menos 2048 bits." >&2; exit 1; }

mkdir -p "$DESTINO"
chmod 700 "$DESTINO"
if git -C "$DESTINO" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  rmdir "$DESTINO" 2>/dev/null || true
  echo "A pasta $DESTINO está dentro de um repositório git. Escolha uma pasta fora dele." >&2
  exit 1
fi

gerar() { # nome bits
  if [ -e "$DESTINO/$1.pem" ]; then
    echo "$DESTINO/$1.pem já existe: não o substituo (mudar de chave obriga a entregar a pública nova à AGT)." >&2
    exit 1
  fi
  openssl genpkey -algorithm RSA -pkeyopt "rsa_keygen_bits:$2" -out "$DESTINO/$1.pem" 2>/dev/null
  openssl pkey -in "$DESTINO/$1.pem" -pubout -out "$DESTINO/$1.pub.pem"
  chmod 600 "$DESTINO/$1.pem"
  chmod 644 "$DESTINO/$1.pub.pem"
}

gerar agt-documentos "$BITS_DOC"
gerar fe-software "$BITS_FE"

cat <<FIM
Chaves geradas em $DESTINO:
  agt-documentos.pem / agt-documentos.pub.pem  ($BITS_DOC bits, assinatura dos documentos)
  fe-software.pem    / fe-software.pub.pem     ($BITS_FE bits, Facturação Electrónica)

1. Entregue à AGT só as públicas (*.pub.pem), no registo do software no Portal do Parceiro.
2. Compile a versão oficial nesta máquina com as privadas lidas daqui:
     KANGEST_AGT_CHAVE_FICHEIRO="$DESTINO/agt-documentos.pem" \\
     KANGEST_FE_CHAVE_SOFTWARE_FICHEIRO="$DESTINO/fe-software.pem" \\
     KANGEST_AGT_CERTIFICADO=<n.º da AGT> npm run tauri build
3. Guarde uma cópia das privadas num sítio seguro e desligado (por exemplo, uma pen cifrada).
FIM
