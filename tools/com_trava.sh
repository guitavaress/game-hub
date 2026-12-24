#!/bin/bash
# Roda um comando SOZINHO na "fila da Godot" (Windows/Git Bash e Linux).
#
# Uso:
#   bash tools/com_trava.sh <comando...>
#   bash tools/com_trava.sh "$GODOT" --path . -s tools/capturar_pontos.gd -- ...
#
# Por quê: o user:// (config.cfg, cache) é um só para todos os worktrees, e uma
# captura ou medida precisa da máquina só para ela. Quem chega com a vez ocupada
# avisa uma vez e espera sozinho. Os testes da bateria rodam em pistas, na mesma
# fila: com este comando na vez, nenhum teste começa. Como as travas funcionam:
# tools/trava.sh.
#
# A trava se solta no fim normal, em erro, em Ctrl+C e em kill (trap).

if [ $# -eq 0 ]; then
	echo "Uso: bash tools/com_trava.sh <comando...>"
	exit 2
fi

# Já tenho a trava (veio de um com_trava.sh de cima): só roda.
if [ -n "$GODOT_HUB_TRAVA" ]; then
	exec "$@"
fi

source "$(dirname "$0")/trava.sh"

filho=""
parar() {
	# Ctrl+C ou kill: derruba o comando e sai com o código de sinal.
	if [ -n "$filho" ]; then
		kill "$filho" 2>/dev/null
		sleep 0.3
		kill -9 "$filho" 2>/dev/null
	fi
	exit "$1"
}
trap 'soltar_trava "$TRAVA" $$' EXIT
trap 'parar 130' INT
trap 'parar 143' TERM
tomar_trava

export GODOT_HUB_TRAVA=1
# Em segundo plano + wait: assim o bash atende o sinal na hora (em primeiro
# plano, ele só atenderia depois que o comando terminasse).
"$@" &
filho=$!
wait "$filho"
codigo=$?
filho=""
exit $codigo
