#!/bin/bash
# O AMBIENTE DA BATERIA, num lugar só (Fase Ambiente, E.4).
#
# Não roda sozinho: é lido com "source" pelo tests/run_tests.sh e pelo
# tools/godot_da_bateria.sh (que a triagem, tools/jev/, também usa). Assim um
# teste rodado de novo fora da bateria enxerga exatamente o mesmo mundo:
#   - a Godot (a de C:\Godot, a do PATH ou a da variável GODOT);
#   - a Steam de mentira (tests/fixtures/steam_bateria), pela GAME_HUB_STEAM_ROOT;
#   - um user:// só da bateria, fora do repositório, com um config.cfg fixo
#     (tests/config_da_bateria.cfg, sem chave) copiado antes de cada teste.
#
# O user:// da bateria: a Godot monta o user:// a partir de APPDATA (Windows)
# ou de XDG_DATA_HOME (Linux). Só os processos de teste recebem essas
# variáveis trocadas (pelo comando GODOT_BATERIA); o resto (git, a
# importação do projeto) continua com as de sempre. A pasta é
#   <git-common-dir>/game-hub-bateria-dados        (a Steam de teste)
#   <git-common-dir>/game-hub-bateria-dados-real   (--biblioteca-real)
# uma só para todos os worktrees e estável entre rodadas. São duas para as
# capas e tags baixadas da rede numa rodada com a Steam de verdade nunca
# aparecerem numa rodada com a Steam de teste.
#
# Todas as funções esperam estar na raiz do projeto.

# Acha a Godot (se a variável GODOT não veio): C:\Godot no Windows, depois o
# PATH, depois ~/.local/bin/godot.
achar_godot() {
	if [ -z "$GODOT" ]; then
		if [ -x "/c/Godot/Godot_v4.7.2-stable_win64_console.exe" ]; then
			GODOT="/c/Godot/Godot_v4.7.2-stable_win64_console.exe"
		elif command -v godot >/dev/null 2>&1; then
			GODOT="$(command -v godot)"
		else
			GODOT="$HOME/.local/bin/godot"
		fi
	fi
	if [ ! -x "$GODOT" ]; then
		echo "Godot não encontrada em $GODOT (use a variável GODOT)."
		return 1
	fi
}

# Caminho absoluto no formato que a Godot entende (no Git Bash, "pwd -W" dá
# C:/...; no Linux, o pwd). A pasta tem que existir.
caminho_absoluto() {
	(cd "$1" && (pwd -W 2>/dev/null || pwd))
}

# A Steam da bateria. $1 = "real" para a Steam deste PC; qualquer outra coisa
# (ou nada) = a de mentira. Define BIBLIOTECA ("teste" ou "real").
ligar_steam() {
	if [ "$1" = "real" ]; then
		unset GAME_HUB_STEAM_ROOT
		BIBLIOTECA="real"
		return 0
	fi
	BIBLIOTECA="teste"
	GAME_HUB_STEAM_ROOT="$(caminho_absoluto .)/tests/fixtures/steam_bateria"
	export GAME_HUB_STEAM_ROOT
	if [ ! -d "$GAME_HUB_STEAM_ROOT/steamapps" ]; then
		echo "A Steam de teste não está em $GAME_HUB_STEAM_ROOT (rode tools/gerar_steam_bateria.gd)."
		return 1
	fi
}

# Prepara o user:// da bateria (depois de achar_godot e ligar_steam). Define
# DADOS_BATERIA (a pasta trocada), GODOT_BATERIA (o comando da Godot com a
# troca) e USER_BATERIA (o user:// de verdade, que a própria Godot informa).
# Para se a troca não pegou: aí o user:// seria o do dono, e a bateria não roda.
preparar_user_da_bateria() {
	local base sufixo="" linha
	base="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
	[ -d "$base" ] || base="${TMPDIR:-/tmp}"
	[ "$BIBLIOTECA" = "real" ] && sufixo="-real"
	mkdir -p "$base/game-hub-bateria-dados$sufixo" || return 1
	DADOS_BATERIA="$(caminho_absoluto "$base/game-hub-bateria-dados$sufixo")"
	# Com o APPDATA trocado, a lista de apps do Windows procura o Menu Iniciar
	# do usuário aqui dentro: uma pasta vazia evita um ERROR em todo teste.
	mkdir -p "$DADOS_BATERIA/Microsoft/Windows/Start Menu/Programs"
	# A Godot com o user:// trocado (só os processos de teste a usam). As duas
	# variáveis vão sempre: cada sistema só olha a sua. Uso:
	#   timeout 240 "${GODOT_BATERIA[@]}" --headless --path . -s ...
	GODOT_BATERIA=(env "APPDATA=$DADOS_BATERIA" "XDG_DATA_HOME=$DADOS_BATERIA" "$GODOT")
	linha=$(timeout 120 "${GODOT_BATERIA[@]}" --headless --path . -s res://tests/pasta_da_bateria.gd 2>&1 \
		| tr -d '\r' | grep '^USER_DIR=' | head -1)
	USER_BATERIA="${linha#USER_DIR=}"
	# A conferência que protege o dono: o user:// tem que estar dentro da pasta.
	# (Sem diferença de maiúsculas: no Windows a letra do disco pode vir trocada.)
	case "$(echo "$USER_BATERIA" | tr '[:upper:]' '[:lower:]')" in
		"$(echo "$DADOS_BATERIA" | tr '[:upper:]' '[:lower:]')"/*) ;;
		*)
			echo "O user:// da bateria não ficou isolado (a Godot respondeu: '${USER_BATERIA:-nada}')."
			echo "A bateria não roda, para não tocar no config.cfg de verdade."
			return 1
			;;
	esac
	mkdir -p "$USER_BATERIA"
}

# O config.cfg fixo da bateria, copiado por cima do que estiver lá.
semear_config() {
	cp tests/config_da_bateria.cfg "$USER_BATERIA/config.cfg"
}

# true se o config.cfg do user:// da bateria não é mais a cópia fixa.
config_mudou() {
	! cmp -s tests/config_da_bateria.cfg "$USER_BATERIA/config.cfg"
}
