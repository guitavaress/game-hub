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
# comum a todos os worktrees e estável entre rodadas. São duas para as
# capas e tags baixadas da rede numa rodada com a Steam de verdade nunca
# aparecerem numa rodada com a Steam de teste. Cada PISTA da bateria (tools/trava.sh)
# tem a sua, com "-p1" a "-p4" no fim: dois testes ao mesmo tempo nunca dividem um
# config.cfg.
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

# A pasta comum a todos os worktrees (o .git de cima), onde ficam as coisas da
# bateria que não vão para o repositório.
pasta_comum() {
	local base
	base="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
	[ -d "$base" ] || base="${TMPDIR:-/tmp}"
	echo "$base"
}

# A Steam da bateria. $1 = "real" para a Steam deste PC; "sem_horas" para a de
# mentira sem as horas jogadas (a matriz, E.5); qualquer outra coisa (ou nada) =
# a de mentira, que tem horas. Define BIBLIOTECA ("teste" ou "real").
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
	[ "$1" = "sem_horas" ] && steam_sem_horas
	return 0
}

# A Steam de teste SEM horas (a matriz, E.5): uma cópia da fixture, fora do
# repositório (na pasta da rodada, $RODADA), sem a pasta userdata/ (onde mora o
# localconfig.vdf com as horas). Sem ele, a Steam responde "horas desconhecidas"
# (-1) para todo jogo, como num PC sem usuário logado; é o mesmo "sem horas" da
# FakeLibrary (19.9). Os jogos, as capas e as tags são os mesmos.
steam_sem_horas() {
	local destino="$RODADA/steam-sem-horas"
	if ! cp -r tests/fixtures/steam_bateria "$destino" || ! rm -rf "$destino/userdata"; then
		echo "Não consegui montar a Steam de teste sem horas em $destino."
		return 1
	fi
	GAME_HUB_STEAM_ROOT="$(caminho_absoluto "$destino")"
	export GAME_HUB_STEAM_ROOT
}

# Prepara o user:// da bateria (depois de achar_godot e ligar_steam). $1 = a
# pista ("" para quem roda sozinho, ou de 1 a 6). Define
# DADOS_BATERIA (a pasta trocada), GODOT_BATERIA (o comando da Godot com a
# troca) e USER_BATERIA (o user:// de verdade, que a própria Godot informa).
# Para se a troca não pegou: aí o user:// seria o do dono, e a bateria não roda.
#
# A sonda (revisão da E.4, M1): quem pergunta à Godot onde ficou o user:// é
# um projeto VAZIO, criado dentro da pasta da bateria, com o mesmo nome do hub
# (o nome decide o caminho do user://) e sem autoloads. Assim nenhum código do
# hub roda antes da conferência: se a troca falhar, nada lê a chave nem grava
# no config.cfg de verdade.
preparar_user_da_bateria() {
	local base sufixo="" linha nome sonda
	base="$(pasta_comum)"
	[ "$BIBLIOTECA" = "real" ] && sufixo="-real"
	[ -n "$1" ] && sufixo="$sufixo-p$1"
	mkdir -p "$base/game-hub-bateria-dados$sufixo" || return 1
	DADOS_BATERIA="$(caminho_absoluto "$base/game-hub-bateria-dados$sufixo")"
	# Pasta vazia faria a conferência lá embaixo aceitar qualquer caminho (L1).
	if [ -z "$DADOS_BATERIA" ]; then
		echo "Não achei a pasta da bateria."
		return 1
	fi
	# Com o APPDATA trocado, a lista de apps do Windows procura o Menu Iniciar
	# do usuário aqui dentro: uma pasta vazia evita um ERROR em todo teste.
	mkdir -p "$DADOS_BATERIA/Microsoft/Windows/Start Menu/Programs"
	# A Godot com o user:// trocado (só os processos de teste a usam). As duas
	# variáveis vão sempre: cada sistema só olha a sua. Uso:
	#   timeout 240 "${GODOT_BATERIA[@]}" --headless --path . -s ...
	GODOT_BATERIA=(env "APPDATA=$DADOS_BATERIA" "XDG_DATA_HOME=$DADOS_BATERIA" "$GODOT")
	# O projeto vazio da sonda: o config/name copiado do project.godot do hub.
	nome=$(grep -m1 '^config/name=' project.godot | tr -d '\r')
	if [ -z "$nome" ]; then
		echo "O project.godot não tem config/name: a sonda daria outro user://."
		return 1
	fi
	sonda="$DADOS_BATERIA/sonda"
	mkdir -p "$sonda" || return 1
	printf 'config_version=5\n\n[application]\n\n%s\n' "$nome" >"$sonda/project.godot"
	printf 'extends SceneTree\n\nfunc _initialize() -> void:\n\tprint("USER_DIR=", OS.get_user_data_dir())\n\tquit(0)\n' \
		>"$sonda/sonda.gd"
	linha=$(timeout 120 "${GODOT_BATERIA[@]}" --headless --path "$sonda" -s res://sonda.gd 2>&1 \
		| tr -d '\r' | grep '^USER_DIR=' | head -1)
	USER_BATERIA="${linha#USER_DIR=}"
	# A conferência que protege o dono: o user:// tem que estar dentro da pasta.
	# (Sem diferença de maiúsculas: no Windows a letra do disco pode vir trocada.)
	case "$(echo "$USER_BATERIA" | tr '[:upper:]' '[:lower:]')" in
		"")
			echo "A Godot não disse onde fica o user:// da bateria."
			return 1
			;;
		"$(echo "$DADOS_BATERIA" | tr '[:upper:]' '[:lower:]')"/*) ;;
		*)
			echo "O user:// da bateria não ficou isolado (a Godot respondeu: '${USER_BATERIA:-nada}')."
			echo "A bateria não roda, para não tocar no config.cfg de verdade."
			return 1
			;;
	esac
	mkdir -p "$USER_BATERIA"
}

# A cópia fixa que vale agora: a tests/config_da_bateria.cfg, ou a variante de
# uma combinação da matriz (E.5; veja config_da_matriz).
CONFIG_BATERIA="${CONFIG_BATERIA:-tests/config_da_bateria.cfg}"

# O config.cfg fixo da bateria, copiado por cima do que estiver lá. Se a cópia
# falhar (L6: arquivo preso por outro processo no Windows), avisa e devolve 1:
# quem chama para, em vez de rodar o teste no config.cfg do teste anterior.
semear_config() {
	if ! cp "$CONFIG_BATERIA" "$USER_BATERIA/config.cfg"; then
		echo "Não consegui copiar $CONFIG_BATERIA para o user:// da bateria."
		return 1
	fi
	# A janela que um teste deixou gravada: sem isto, a captura e a medida abrem do tamanho dela.
	rm -f "$USER_BATERIA/window.cfg"
	# Os moradores da vila que outro teste decidiu (26.8): cada teste começa com a vila nova.
	rm -f "$USER_BATERIA/village.json" "$USER_BATERIA/village.json.novo"
}

# true se o config.cfg do user:// da bateria não é mais a cópia fixa.
config_mudou() {
	! cmp -s "$CONFIG_BATERIA" "$USER_BATERIA/config.cfg"
}

# A configuração inicial de uma combinação da matriz (E.5): a cópia fixa com a
# qualidade ($1: "leve", "media" ou "alta") e a vista ($2: "first" ou "third")
# trocadas, e mais nada. Ela é escrita na pasta da rodada ($RODADA, fora do
# repositório) e passa a ser a CONFIG_BATERIA. Para se a troca não pegar.
config_da_matriz() {
	local arquivo="$RODADA/config_${1}_${2}.cfg"
	sed -e "s/^quality=\"[a-z]*\"/quality=\"$1\"/" -e "s/^view=\"[a-z]*\"/view=\"$2\"/" \
		tests/config_da_bateria.cfg >"$arquivo" || return 1
	if ! grep -q "^quality=\"$1\"" "$arquivo" || ! grep -q "^view=\"$2\"" "$arquivo"; then
		echo "A configuração da matriz não trocou a qualidade ou a vista ($arquivo)."
		return 1
	fi
	CONFIG_BATERIA="$arquivo"
}
