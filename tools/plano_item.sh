#!/bin/bash
# Uso: bash tools/plano_item.sh <id> [plano.md]      ex.: 19.12, 21.8, E.2
# Imprime só o bloco daquela subetapa (até a próxima subetapa) e, depois, as
# linhas de "Decisões tomadas durante a fase" que citam o id. Sem o plano,
# procura em docs/plans/*.md.

if [ $# -lt 1 ]; then
	echo "Uso: bash tools/plano_item.sh <id> [plano.md]"
	exit 2
fi
ID="$1"
RAIZ=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
if [ -n "$2" ]; then PLANOS=("$2"); else PLANOS=("$RAIZ"/docs/plans/*.md); fi

achou=0
for plano in "${PLANOS[@]}"; do
	[ -f "$plano" ] || continue
	bloco=$(awk -v id="$ID" '
		BEGIN { dentro = 0; ini = "- [ ] **" id " " ; ini2 = "- [x] **" id " " }
		/^- \[[ x]\] \*\*/ {
			if (dentro) exit
			if (index($0, ini) == 1 || index($0, ini2) == 1) dentro = 1
		}
		/^## |^### |^\*\*/ { if (dentro) exit }
		dentro { print }
	' "$plano" | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}')
	[ -z "$bloco" ] && continue
	achou=1
	echo "== $plano =="
	echo "$bloco"
	# Linhas das decisões que citam o id (sem confundir 21.8 com 21.8.1 ou 121.8).
	ID_RE=$(printf '%s' "$ID" | sed 's/\./\\./g')
	decisoes=$(awk '/^## Decisões tomadas durante a fase/{d=1;next} /^## /{d=0} d' "$plano" |
		grep -E -- "(^|[^0-9A-Za-z.])$ID_RE(\$|[^0-9A-Za-z.]|\.(\$|[^0-9A-Za-z]))" || true)
	if [ -n "$decisoes" ]; then
		echo
		echo "-- Decisões que citam $ID --"
		echo "$decisoes"
	fi
	echo
done
if [ $achou -eq 0 ]; then
	echo "Subetapa '$ID' não encontrada."
	exit 1
fi
