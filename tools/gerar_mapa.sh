#!/bin/bash
# Uso: bash tools/gerar_mapa.sh
# Gera docs/MAPA.md: cada .gd de autoload/, components/, player/, ui/, worlds/,
# profiles/ e tools/ com a primeira linha do comentário "##" (ou, sem ela, o
# primeiro comentário). Saída ordenada e estável: rodar duas vezes dá o mesmo arquivo.

RAIZ=$(git rev-parse --show-toplevel 2>/dev/null) || exit 1
cd "$RAIZ" || exit 1
export LC_ALL=C
SAIDA="docs/MAPA.md"

{
	echo "# Mapa dos scripts"
	echo
	echo "> gerado por tools/gerar_mapa.sh; não edite à mão."
	for pasta in autoload components player ui worlds profiles tools; do
		echo
		echo "## $pasta/"
		echo
		find "$pasta" -name '*.gd' -not -path '*/.godot/*' | sort | while IFS= read -r arq; do
			desc=$(tr -d '\r' <"$arq" | grep -m1 -E '^[[:space:]]*##' | sed -E 's/^[[:space:]]*##+[[:space:]]*//')
			if [ -z "$desc" ]; then
				desc=$(tr -d '\r' <"$arq" | grep -m1 -E '^[[:space:]]*#' | sed -E 's/^[[:space:]]*#+[[:space:]]*//')
			fi
			desc=$(printf '%s' "$desc" | sed 's/|/\\|/g')
			if [ -n "$desc" ]; then
				echo "- \`$arq\` — $desc"
			else
				echo "- \`$arq\`"
			fi
		done
	done
} >"$SAIDA.tmp" && mv "$SAIDA.tmp" "$SAIDA"
echo "Gerado $SAIDA ($(grep -c '^- `' "$SAIDA") scripts)."
