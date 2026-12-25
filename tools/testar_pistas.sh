#!/bin/bash
# Prova as travas da fila da Godot (tools/trava.sh) sem abrir a Godot: comandos de
# mentira, numa trava só deste teste. Rode ao mexer no trava.sh, no com_trava.sh ou
# nas pistas do tests/run_tests.sh. Leva uns 20 s.
#
# Uso: bash tools/testar_pistas.sh

cd "$(dirname "$0")/.." || exit 1
PASTA=$(mktemp -d)
trap 'rm -rf "$PASTA"' EXIT
export GODOT_HUB_TRAVA_DIR="$PASTA/fila.lock" GAME_HUB_PISTAS=4
unset GODOT_HUB_TRAVA
DIARIO="$PASTA/diario"
falhas=0
conferir() {
	if [ "$2" = "$3" ]; then echo "  [ok] $1"; else
		echo "  [FALHOU] $1: esperava $2, veio $3"
		falhas=$((falhas + 1))
	fi
}

# Um "worktree": lança $1 testes de mentira nas pistas. Cada um escreve + ao entrar e
# - ao sair.
cat >"$PASTA/bateria.sh" <<'FIM'
source tools/trava.sh
for ((i = 0; i < $1; i++)); do
	tomar_pista
	(
		trap 'soltar_trava "$TRAVA.pista$PISTA" $BASHPID' EXIT
		echo $BASHPID >"$TRAVA.pista$PISTA/pid"
		echo "+ pista$PISTA" >>"$2"
		sleep 0.$((RANDOM % 5 + 3))
		echo "- pista$PISTA" >>"$2"
	) &
done
wait
FIM
# Lê o diário: o máximo de testes juntos, quantas vezes a mesma pista foi dada a dois,
# e quantos testes estavam rodando junto com alguém "sozinho" (S entra, F sai).
ler_diario() {
	awk '
		$1 == "+" { n++; if (n > max) max = n; if (dono[$2]++) dupla++; if (so) invasao++ }
		$1 == "-" { n--; dono[$2]-- }
		$1 == "S" { if (n || so) invasao++; so++ }
		$1 == "F" { so-- }
		END { print max + 0, dupla + 0, invasao + 0 }' "$DIARIO"
}

echo "== duas baterias e três capturas ao mesmo tempo =="
bash "$PASTA/bateria.sh" 14 "$DIARIO" &
bash "$PASTA/bateria.sh" 14 "$DIARIO" &
for i in 1 2 3; do
	sleep 0.7
	bash tools/com_trava.sh bash -c "echo 'S x' >>'$DIARIO'; sleep 0.4; echo 'F x' >>'$DIARIO'" >/dev/null &
done
wait
read -r max dupla invasao <<<"$(ler_diario)"
conferir "todos os testes rodaram" 28 "$(grep -c '^+' "$DIARIO")"
conferir "as três capturas rodaram" 3 "$(grep -c '^S' "$DIARIO")"
conferir "as 4 pistas foram usadas, e nunca mais que isso" 4 "$max"
conferir "uma pista nunca teve dois donos" 0 "$dupla"
conferir "ninguém rodou junto com uma captura" 0 "$invasao"
ultima=$(grep -n '^S' "$DIARIO" | tail -1 | cut -d: -f1)
conferir "a captura não espera a bateria acabar" 1 "$([ "$ultima" -lt "$(wc -l <"$DIARIO")" ] && echo 1)"
conferir "nenhuma trava sobrou" 0 "$(ls -d "$GODOT_HUB_TRAVA_DIR"* 2>/dev/null | wc -l)"

echo "== travas de quem morreu =="
bash -c 'exit 0' & morto=$!
wait $morto
for t in "$GODOT_HUB_TRAVA_DIR" "$GODOT_HUB_TRAVA_DIR".pista{1,2,3,4}; do mkdir "$t"; echo $morto >"$t/pid"; done
: >"$DIARIO"
timeout 20 bash "$PASTA/bateria.sh" 5 "$DIARIO"
conferir "as pistas velhas são tomadas" 5 "$(grep -c '^-' "$DIARIO")"
mkdir "$GODOT_HUB_TRAVA_DIR"; echo $morto >"$GODOT_HUB_TRAVA_DIR/pid"
conferir "o portão velho é tomado" "vez" "$(timeout 20 bash tools/com_trava.sh echo vez)"

echo "== o com_trava.sh =="
bash tools/com_trava.sh bash -c 'exit 7'
conferir "devolve a saída do comando" 7 $?
conferir "dentro dele, não trava de novo" "vez" "$(timeout 20 bash tools/com_trava.sh bash tools/com_trava.sh echo vez)"
bash tools/com_trava.sh sleep 30 & quem=$!
sleep 1
kill $quem
wait $quem
conferir "derrubado, sai com o código do sinal" 143 $?
conferir "e solta a trava" 0 "$(ls -d "$GODOT_HUB_TRAVA_DIR"* 2>/dev/null | wc -l)"

echo
if [ $falhas -eq 0 ]; then echo "RESULTADO: TUDO OK"; else
	echo "RESULTADO: $falhas FALHA(S)"
	exit 1
fi
