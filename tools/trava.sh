#!/bin/bash
# AS TRAVAS DA FILA DA GODOT, num lugar só (as pistas, 2026-12-24).
#
# Não roda sozinho: é lido com "source" pelo tools/com_trava.sh, pelo
# tests/run_tests.sh e pelo tools/status.sh. Há dois jeitos de rodar uma Godot:
#
#   SOZINHO (tomar_trava): capturas, medidas, a importação e todo "godot -s" à
#     mão. É a fila de sempre: um por vez, com a máquina só para ele.
#   NUMA PISTA (tomar_pista): um teste sem janela da bateria. Cabem PISTAS deles
#     ao mesmo tempo, somando todos os worktrees, cada um com o seu user://.
#
# Quem quer ficar sozinho fecha o portão (a pasta $TRAVA) e espera as pistas
# esvaziarem; com o portão fechado, ninguém entra numa pista. Assim uma captura
# espera só os testes que já começaram, e não a bateria inteira.
#
# Uma trava é uma PASTA (mkdir é atômico: só um processo consegue criá-la), fora
# do repositório e comum a todos os worktrees, com o PID do dono no arquivo
# "pid". No Git Bash esse PID é o do MSYS (o do próprio bash), e "kill -0"
# entende esse número em qualquer outro bash do Git Bash. (O PID do Windows
# seria outro número; por isso não se mistura os dois.) Se o dono não existe
# mais, a trava é velha e é tomada.
#
# GODOT_HUB_TRAVA marca "já estou sozinho" para quem roda dentro do com_trava.sh.

TRAVA="${GODOT_HUB_TRAVA_DIR:-${XDG_RUNTIME_DIR:-/tmp}/game-hub-godot.lock}"

# Quantas pistas: com 12 threads ou mais (o desktop), 6; com menos, uma para cada 3.
# GAME_HUB_PISTAS troca o número; com 1, os testes voltam a ir um por um.
MAX_PISTAS=6
THREADS=$(nproc 2>/dev/null || echo 3)
PISTAS="${GAME_HUB_PISTAS:-$((THREADS >= 12 ? 6 : THREADS / 3))}"
[ "$PISTAS" -ge 1 ] 2>/dev/null || PISTAS=1
[ "$PISTAS" -le $MAX_PISTAS ] || PISTAS=$MAX_PISTAS

# A trava $1 está com alguém vivo? Uma trava velha é apagada no caminho.
trava_ocupada() {
	local pasta="$1" velha="$1.velha.$BASHPID" dono agora
	[ -d "$pasta" ] || return 1
	dono=$(cat "$pasta/pid" 2>/dev/null)
	if [ -n "$dono" ]; then
		kill -0 "$dono" 2>/dev/null && return 0
	else
		# A pasta existe, mas o pid ainda não foi escrito (um instante). Se já faz
		# mais de 10 s, quem criou morreu no meio.
		agora=$(date +%s)
		[ $((agora - $(stat -c %Y "$pasta" 2>/dev/null || echo "$agora"))) -le 10 ] && return 0
	fi
	# O mv é atômico: de dois que viram a mesma trava velha, só um a leva. Se no
	# meio disso outro já a tinha tomado, a que veio é dele: volta para o lugar.
	mv "$pasta" "$velha" 2>/dev/null || return 0
	if [ "$(cat "$velha/pid" 2>/dev/null)" != "$dono" ]; then
		mv "$velha" "$pasta" 2>/dev/null
		return 0
	fi
	rm -rf "$velha"
	return 1
}

# Tenta pegar a trava $1 em nome do processo $2, sem esperar.
tentar_trava() {
	trava_ocupada "$1" && return 1
	mkdir "$1" 2>/dev/null || return 1
	echo "$2" >"$1/pid"
}

# Solta a trava $1, só se ela ainda é do processo $2.
soltar_trava() {
	[ "$(cat "$1/pid" 2>/dev/null)" = "$2" ] && rm -rf "$1"
	return 0
}

# Fica SOZINHO: fecha o portão e espera as pistas esvaziarem. Quem chama solta com
# soltar_trava "$TRAVA" $$.
tomar_trava() {
	local avisou=0 n
	until tentar_trava "$TRAVA" $$; do
		[ $avisou -eq 0 ] && echo "== outra Godot de teste está rodando; esperando =="
		avisou=1
		sleep 0.5
	done
	for ((n = 1; n <= MAX_PISTAS; n++)); do
		while trava_ocupada "$TRAVA.pista$n"; do
			[ $avisou -eq 0 ] && echo "== esperando os testes das pistas acabarem =="
			avisou=1
			sleep 0.3
		done
	done
}

# Pega uma PISTA livre (espera se não houver) e deixa o número em $PISTA. O portão
# só fica fechado no instante de escolher: quem quer ficar sozinho passa na frente.
tomar_pista() {
	local n
	PISTA=""
	while :; do
		for ((n = 1; n <= PISTAS; n++)); do
			trava_ocupada "$TRAVA.pista$n" && continue
			if [ -n "$GODOT_HUB_TRAVA" ]; then
				tentar_trava "$TRAVA.pista$n" $$ && PISTA=$n
			elif tentar_trava "$TRAVA" $$; then
				tentar_trava "$TRAVA.pista$n" $$ && PISTA=$n
				soltar_trava "$TRAVA" $$
			fi
			[ -n "$PISTA" ] && return 0
			break
		done
		sleep 0.2
	done
}
