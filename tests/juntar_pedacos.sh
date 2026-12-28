#!/bin/bash
# Junta os pedaços da bateria do GitHub Actions num resultado só (o job final do
# .github/workflows/bateria.yml).
#
# Uso: bash tests/juntar_pedacos.sh <pasta> [bateria|bateria+matriz]
#
# <pasta> tem, em qualquer subpasta, os resultados.tsv que cada pedaço gravou
# (GAME_HUB_RESULTADOS do run_tests.sh): teste, combinação, resultado, segundos.
#
# Ele não acredita nos pedaços: a lista do que tinha que rodar sai DAQUI, dos
# tests/check_*.gd da branch (na matriz, do "run_tests.sh --matriz --listar"), e
# cada item dela precisa de um resultado, e só um. Teste que sumiu, que veio duas
# vezes, que ninguém pediu ou que não disse "ok" é falha. A variável JOBS traz o
# fim de cada job de antes ("success success"): qualquer outra palavra é falha,
# mesmo com todos os testes ok. Sem a variável, também.
#
# A tabela vai para o log e para o resumo do job (GITHUB_STEP_SUMMARY), e os
# tempos medidos, no formato do tests/tempos.txt, para <pasta>/tempos.txt.

# Os que não têm como rodar lá, cada um com o motivo. Aparecem na tabela como "só no
# PC", e não como "ok". Qualquer outro que se pule inteiro é falha.
SO_NO_PC=" check_exported_build "  # abre o .pck do Release, que o GitHub não tem

cd "$(dirname "$0")/.." || exit 1
PASTA="$1"
MODO="${2:-bateria}"
[ -d "$PASTA" ] || { echo "RESULTADO GERAL: os pedaços não deixaram nenhum resultado"; exit 1; }
ESPERADOS="$(mktemp)"
LINHAS="$(mktemp)"
TABELA="$(mktemp)"
trap 'rm -f "$ESPERADOS" "$LINHAS" "$TABELA"' EXIT

for arquivo in tests/check_*.gd; do echo "$(basename "$arquivo" .gd) - roda"; done >"$ESPERADOS"
case "$MODO" in
	bateria) ;;
	bateria+matriz) bash tests/run_tests.sh --matriz --listar >>"$ESPERADOS" || exit 1 ;;
	*) echo "Modo desconhecido: '$MODO'."; exit 2 ;;
esac
[ "$(grep -c '^check_' "$ESPERADOS")" -gt 0 ] || { echo "RESULTADO GERAL: não achei a lista de testes"; exit 1; }
find "$PASTA" -name resultados.tsv -exec cat {} + | tr -d '\r' >"$LINHAS"

# Uma linha por item esperado: "ordem|teste|combinação|resultado|segundos", com a ordem 0
# para falha, 1 para instável e 2 para o resto. Os que ninguém pediu entram como falha.
LC_ALL=C awk -v so_no_pc="$SO_NO_PC" '
	NR == FNR { if ($1 != "") { chave = $1 "|" $2; lista[++n] = chave; pedido[chave] = $3 }; next }
	{ split($0, c, "\t"); chave = c[1] "|" c[2]; vezes[chave]++; res[chave] = c[3]; seg[chave] = c[4] }
	END {
		for (i = 1; i <= n; i++) {
			k = lista[i]; r = res[k]; ordem = 0
			if (!(k in vezes)) r = "SEM RESULTADO"
			else if (vezes[k] > 1) r = "VEIO " vezes[k] " VEZES"
			else if (pedido[k] == "roda" && r == "ok") ordem = 2
			else if (pedido[k] == "roda" && r == "INSTÁVEL (passou na 2ª)") ordem = 1
			else if (r == "só no PC" && index(so_no_pc, " " substr(k, 1, index(k, "|") - 1) " ")) ordem = 2
			else if (pedido[k] == "pulado" && r == "pulado") ordem = 2
			else if (r == "ok" || r == "pulado") r = r ", mas a lista dizia \"" pedido[k] "\""
			print ordem "|" k "|" r "|" seg[k] + 0
		}
		for (k in vezes) if (!(k in pedido)) print "0|" k "|FORA DA LISTA|" seg[k] + 0
	}' "$ESPERADOS" "$LINHAS" | LC_ALL=C sort -t'|' -k1,1n -k5,5nr -k2,3 >"$TABELA"

falhas=$(grep -c '^0|' "$TABELA")
instaveis=$(grep -c '^1|' "$TABELA")
fora=$(grep -c '|só no PC|' "$TABELA")
pulados=$(grep -c '^2|.*|pulado|' "$TABELA")
esperados=$(wc -l <"$ESPERADOS")
certos=$(grep -c '^[12]|' "$TABELA")
problemas_jobs=""
[ -n "$JOBS" ] || problemas_jobs="não informado"
for fim in $JOBS; do [ "$fim" = "success" ] || problemas_jobs+="$fim "; done

conta="$MODO: de $esperados, $((certos - fora - pulados)) passaram ($instaveis na 2ª vez), $fora só no PC, $pulados pulados na matriz, $falhas com problema"
echo "== $conta =="
awk -F'|' '{ printf "%-42s %-18s %5s s  %s\n", $2, $3, $5, $4 }' "$TABELA"
awk -F'|' '$3 == "-" { print $2, $5 }' "$TABELA" | LC_ALL=C sort >"$PASTA/tempos.txt"

if [ "$falhas" -eq 0 ] && [ -z "$problemas_jobs" ] && [ "$certos" -eq "$esperados" ]; then
	geral="RESULTADO GERAL: TUDO OK"
elif [ "$falhas" -gt 0 ]; then
	geral="RESULTADO GERAL: $falhas teste(s) com problema"
else
	geral="RESULTADO GERAL: um job não chegou ao fim (${problemas_jobs% })"
fi

if [ -n "$GITHUB_STEP_SUMMARY" ]; then
	{
		echo "## $geral"
		echo
		echo "$conta."
		echo
		echo "| Teste | Combinação | Resultado | Segundos |"
		echo "|---|---|---|---:|"
		awk -F'|' '{ m = ($1 == 0) ? "❌ " : ($1 == 1) ? "⚠️ " : ""; print "| " $2 " | " $3 " | " m $4 " | " $5 " |" }' "$TABELA"
	} >>"$GITHUB_STEP_SUMMARY"
fi

echo
if [ "$instaveis" -gt 0 ]; then
	echo "Instáveis (passaram na 2ª):"
	awk -F'|' '$1 == 1 { print "    " $2, $3 }' "$TABELA"
fi
if [ "$fora" -gt 0 ]; then
	echo "Não rodaram aqui (só no PC):"
	awk -F'|' '$4 == "só no PC" { print "    " $2 }' "$TABELA"
fi
echo "$geral"
[ "$geral" = "RESULTADO GERAL: TUDO OK" ]
