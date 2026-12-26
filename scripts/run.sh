#!/usr/bin/env bash
# Roda a demo de um exemplo. Sem argumento, lista os exemplos.
#   scripts/run.sh          lista
#   scripts/run.sh 2        roda o 02
#   scripts/run.sh rust     roda pelo id
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TSV="$ROOT/examples.tsv"

if [ $# -eq 0 ]; then
  awk -F'\t' 'NR>1 {printf "%s  %-11s %s\n", $1, $2, $3}' "$TSV"
  exit 0
fi

query="$1"
row="$(awk -F'\t' -v q="$query" 'NR>1 && ($1==q || $2==q) {print; exit}' "$TSV")"
if [ -z "$row" ]; then
  echo "exemplo desconhecido: $query" >&2
  exit 2
fi

IFS=$'\t' read -r num id titulo pagina comando <<< "$row"
echo "== $num · $titulo"
cd "$ROOT"
bash -c "$comando"
