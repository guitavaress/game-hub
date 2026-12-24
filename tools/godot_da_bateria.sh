#!/bin/bash
# Roda a Godot À MÃO no ambiente da bateria (Fase Ambiente, E.4): a Steam de
# teste, o user:// só da bateria e o config.cfg fixo (tests/config_da_bateria.cfg)
# copiado antes. É o mesmo ambiente do tests/run_tests.sh (os dois leem o
# tests/ambiente_da_bateria.sh), e entra na mesma fila da Godot (tools/trava.sh):
# com --headless, numa pista; com janela, sozinho.
#
# Uso (a partir de qualquer pasta; os argumentos vão direto para a Godot):
#   bash tools/godot_da_bateria.sh --headless --path . -s res://tests/check_home.gd
#   bash tools/godot_da_bateria.sh --biblioteca-real --headless --path . -s res://tests/check_gates.gd
#
# --biblioteca-real (só como PRIMEIRO argumento) usa a Steam deste PC, como na
# bateria. O código de saída é o da Godot. Este script não importa o projeto:
# rode a bateria (ou a Godot com --import) antes, se mudou algum recurso.
#
# Para capturas e medidas no SEU user:// (o config.cfg de verdade), continue
# usando bash tools/com_trava.sh <godot> ...

cd "$(dirname "$0")/.." || exit 1

source tools/trava.sh
PISTA=""
if [ -z "$GODOT_HUB_TRAVA" ]; then
	[[ " $* " == *" --headless "* ]] || exec bash tools/com_trava.sh bash "tools/$(basename "$0")" "$@"
	tomar_pista
	trap 'soltar_trava "$TRAVA.pista$PISTA" $$' EXIT
	# Ctrl+C ou kill: a pista só é solta quando a Godot sai (ela usa a pasta de dados).
	trap 'exit 130' INT
	trap 'exit 143' TERM
fi

source tests/ambiente_da_bateria.sh
achar_godot || exit 1
if [ "$1" = "--biblioteca-real" ]; then
	shift
	ligar_steam real
else
	ligar_steam || exit 1
fi
preparar_user_da_bateria "$PISTA" || exit 1
semear_config || exit 1
# Numa pista, no máximo 10 minutos: uma Godot pendurada seguraria a pista, e quem quer
# ficar sozinho espera por ela. (Os testes da bateria têm 4 minutos.)
limite=()
[ -n "$PISTA" ] && limite=(timeout -k 10 "${GAME_HUB_LIMITE:-600}")
"${limite[@]}" "${GODOT_BATERIA[@]}" "$@"
