#!/usr/bin/env bash
# Roda a demo de todos os exemplos listados em examples.tsv.
# Sai com código 1 se algum falhar, e mostra quais.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TSV="$ROOT/examples.tsv"
falhas=()

while IFS=$'\t' read -r num id titulo pagina comando; do
  [ "$num" = "numero" ] && continue
  echo "== $num · $titulo"
  if (cd "$ROOT" && bash -c "$comando"); then
    echo "   ok"
  else
    echo "   FALHOU"
    falhas+=("$num $id")
  fi
done < "$TSV"

if [ ${#falhas[@]} -gt 0 ]; then
  echo "exemplos com falha: ${falhas[*]}" >&2
  exit 1
fi
echo "todos os exemplos conferem"
