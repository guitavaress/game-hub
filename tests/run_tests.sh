#!/bin/bash
# Bateria de testes automáticos do Game Hub (roda sem abrir janela).
#
# Uso, a partir de qualquer pasta (no Windows, pelo Git Bash):
#   bash tests/run_tests.sh              # todos os testes
#   bash tests/run_tests.sh check_gates  # só os testes com esses nomes
#   bash tests/run_tests.sh --biblioteca-real [check_...]  # com a Steam deste PC
#   bash tests/run_tests.sh --matriz [check_...]  # o grupo nas 8 combinações
#
# A matriz (Fase Ambiente, E.5): --matriz (só como PRIMEIRO argumento) roda um
# GRUPO de testes em 8 combinações: qualidade (Leve e Alta) x horas de jogo
# (sem e com) x vista (1ª e 3ª pessoa). Cada combinação parte da cópia fixa
# do config.cfg com a qualidade e a vista trocadas, e da Steam de teste com ou
# sem as horas. Sem nomes, roda o GRUPO_MATRIZ (abaixo); com nomes, só esses.
# No fim sai uma tabela teste x combinação. Não entra na bateria comum: roda
# antes do merge de quem mexe em qualidade, horas, vista, montanha, casa ou
# espelho (veja tests/README.md).
#
# A Steam da bateria (Fase Ambiente, E.9): por padrão, os testes enxergam uma
# Steam de MENTIRA, fixa, em tests/fixtures/steam_bateria (jogos, horas, capas
# e tags), pela variável GAME_HUB_STEAM_ROOT, e não usam a rede para capas e
# tags. Assim a bateria dá o mesmo resultado em qualquer PC, com ou sem jogos.
# --biblioteca-real (só como PRIMEIRO argumento) volta ao jeito antigo: a Steam
# instalada neste PC (os testes que procuram jogos pedem os da fixture).
#
# A Godot padrão é a de C:\Godot; para usar outra:
#   GODOT=/caminho/da/godot bash tests/run_tests.sh
#
# Nenhum teste abre jogo de verdade (a Steam é "falsa" nos testes do launcher).
#
# O user:// da bateria (Fase Ambiente, E.4): os testes nunca leem nem gravam o
# config.cfg de quem roda. Cada teste roda num user:// só da bateria, fora do
# repositório (<git-common-dir>/game-hub-bateria-dados), e ANTES de cada teste
# o config.cfg dele volta a ser a cópia fixa tests/config_da_bateria.cfg (sem
# chave; qualidade Alta, primeira pessoa, a casa padrão). DEPOIS de cada teste,
# a bateria confere: o teste que deixou o config.cfg diferente FALHA, como
# "FALHOU (mudou o config.cfg)". Rodado fora da bateria, ele mudaria o
# config.cfg de quem roda: todo teste que grava uma opção a devolve no fim.
# O ambiente (Godot, Steam de teste, user://) mora em tests/ambiente_da_bateria.sh;
# para rodar um teste à mão nele: bash tools/godot_da_bateria.sh.

cd "$(dirname "$0")/.." || exit 1
source tests/ambiente_da_bateria.sh
achar_godot || exit 1

# Trava: uma Godot de teste por vez (a máquina e a pasta da bateria são uma só
# para todos os worktrees). Se outra Godot de teste ou captura estiver rodando,
# esta espera sozinha.
# A trava é a mesma das capturas (tools/com_trava.sh), funciona no Git Bash do
# Windows e no Linux, e se solta no fim, em erro e em Ctrl+C. Se já vier de um
# com_trava.sh (GODOT_HUB_TRAVA), não trava de novo.
if [ -z "$GODOT_HUB_TRAVA" ]; then
	exec bash tools/com_trava.sh bash "tests/$(basename "$0")" "$@"
fi

# A Steam da bateria: a de mentira (padrão) ou a deste PC (--biblioteca-real).
# A matriz liga a Steam de cada combinação mais abaixo.
MATRIZ=0
if [ "$1" = "--matriz" ]; then
	shift
	MATRIZ=1
	ligar_steam || exit 1
	echo "== matriz: qualidade x horas x vista (a Steam de teste, com e sem horas) =="
elif [ "$1" = "--biblioteca-real" ]; then
	shift
	ligar_steam real
	echo "== biblioteca: a Steam deste PC (--biblioteca-real) =="
else
	ligar_steam || exit 1
	echo "== biblioteca: a de teste (tests/fixtures/steam_bateria) =="
fi

# O GRUPO DA MATRIZ (E.5): os testes que já pegaram (ou pegariam) um erro que
# só aparece numa qualidade, com horas ou numa vista. Cada um com o motivo.
GRUPO_MATRIZ=(
	# A montanha, o mirante e a trilha mudam com as horas (19.9: com o RPG no
	# nível 3, o mirante perdia a plataforma) e com a qualidade (a encosta é
	# refeita com a quantidade de árvores da qualidade).
	check_mountain_trail         # a montanha e a trilha
	check_mountain_trail_horas   # o mesmo, com as horas falsas da FakeLibrary
	check_lookout                # o mirante: plataforma, deque e luneta
	check_lookout_horas          # o mesmo, com as horas falsas
	check_trail_content          # o que mora na trilha (lê as horas por bairro)
	# As árvores e o bioma: a 19.3 (os pinheiros ignoravam a qualidade).
	check_trees                  # a distância da troca vem da qualidade
	check_biome                  # o bioma e a quantidade por qualidade
	check_backdrop_scatter       # o fundo espalhado: quantidade por qualidade
	# A qualidade gráfica em si e o que ela liga e desliga.
	check_graphics_quality       # MSAA, escala do 3D, sombra, partindo de cada qualidade
	check_camera_finish          # o acabamento de câmera (22.4): só na Alta e na Média, nas duas vistas
	check_weather                # a chuva e a garoa: quantidade por qualidade
	# A 3ª pessoa: o jogador nasce na vista gravada no config.cfg (20.5).
	check_third_person           # a câmera de trás, partindo de cada vista
	check_player_avatar          # o corpo do jogador nas duas vistas
	# A casa e o espelho: a luz por qualidade (17.2; 23.5: o ambiente é o da
	# cidade), e o espelho vê o corpo do jogador (a vista) com a qualidade
	# dele (20.3).
	check_home                   # a casa montada e o jogador dentro
	check_home_profile           # a luz do loft por qualidade
	check_mirror                 # o espelho: a camada que ele vê e a qualidade
	# O endereço da casa (23.2): a torre olha a montanha e a cabana mora no pé
	# da trilha, que muda com as horas (a montanha cresce) e com a qualidade (a
	# montanha é refeita); o move_to leva o jogador nas duas vistas.
	check_endereco_casa          # onde a casa está e o que o jogador recebe
	check_cabana_trilha          # a cabana por fora (23.8): assentada na malha de cada qualidade
	# A luz de cinema (Fase 22): o glow largo só na Alta e na Média, e a Leve
	# igual a antes da fase.
	check_luz_de_cinema          # o glow por hora, partindo de cada qualidade
	# A janela de verdade (23.5): o vidro na Alta e na Média, o retrato na
	# Leve, a oclusão e as placas em casa, nas duas vistas e com a torre
	# virada pela montanha (que cresce com as horas).
	check_janela_de_verdade      # o vidro, a luz de dentro e o espelho
)

if [ $# -gt 0 ]; then
	TESTS="$*"
elif [ $MATRIZ -eq 1 ]; then
	TESTS="${GRUPO_MATRIZ[*]}"
else
	TESTS=$(ls tests/check_*.gd | xargs -n1 basename | sed 's/\.gd$//')
fi

# 1. Importa o projeto e procura erros de script. (A importação é do editor:
#    roda com o ambiente de sempre, sem o user:// da bateria.)
echo "== importando o projeto =="
errors=$(timeout 300 "$GODOT" --headless --path . --import 2>&1 | grep -iE "script error|parse error" | head -5)
if [ -n "$errors" ]; then
	echo "$errors"
	echo "RESULTADO GERAL: erro de script ao importar"
	exit 1
fi

# 2. O user:// da bateria (veja o topo). Se a troca não pegar, para aqui.
if ! preparar_user_da_bateria; then
	echo "RESULTADO GERAL: user:// da bateria não isolado"
	exit 1
fi
echo "== user:// da bateria: $USER_BATERIA =="

# 3. Roda cada teste. Cada um imprime "RESULTADO: TUDO OK" (ou as falhas).
#
#    Instáveis (Fase Ambiente, E.2): se um teste dá FALHOU, ele roda de novo UMA
#    vez. Se passar, conta como ok, mas aparece como "INSTÁVEL (passou na 2ª)",
#    entra na lista do fim e vira uma linha no registro
#    <git-common-dir>/game-hub-instaveis.tsv (um só para todos os worktrees, fora
#    do repositório). A conta de um teste vale desde o último commit que mudou
#    tests/<teste>.gd (consertar o teste zera a conta); na 3ª instabilidade dentro
#    dela, o teste falha de vez. ERRO DE SCRIPT nunca é repetido nem é instável.
REGISTRO="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)/game-hub-instaveis.tsv"
MAX_INSTAVEIS=3
instaveis=()

# Roda um teste uma vez, com o config.cfg fixo, e deixa o resultado em $out e
# $status.
rodar_teste() {
	local t="$1" args=() engine=()
	[ "$t" = "check_phase3_cache" ] && args=(-- --mode=cached)
	# Estes medem quadro a quadro em várias taxas, com o tempo do jogo (veja o _set_rate deles).
	[ "$t" = "check_cabeca" ] || [ "$t" = "check_maos" ] && engine=(--fixed-fps 60)
	if ! semear_config; then
		echo "RESULTADO GERAL: config.cfg da bateria não copiado (antes de $t)"
		exit 1
	fi
	out=$(timeout 240 "${GODOT_BATERIA[@]}" --headless "${engine[@]}" --path . -s "res://tests/$t.gd" "${args[@]}" 2>&1)
	if echo "$out" | grep -q "SCRIPT ERROR"; then
		status="ERRO DE SCRIPT"
	elif echo "$out" | grep -q "RESULTADO: TUDO OK"; then
		status="ok"
	elif [ "$t" = "check_phase3_cache" ] && echo "$out" | grep -q "pronta"; then
		status="ok"
	elif [ "$t" = "check_portal_regression" ] && echo "$out" | grep -q "ok:" && ! echo "$out" | grep -q "FALHOU"; then
		status="ok"
	else
		status="FALHOU"
	fi
}

# Quantas vezes o teste foi instável desde o último commit que mudou o .gd dele
# (datas em UTC no formato ISO, que se comparam como texto).
contar_instaveis() {
	local t="$1" desde="" ct
	ct=$(git log -1 --format=%ct -- "tests/$t.gd" 2>/dev/null)
	[ -n "$ct" ] && desde=$(date -u -d "@$ct" +%Y-%m-%dT%H:%M:%SZ)
	[ -f "$REGISTRO" ] || { echo 0; return; }
	awk -F'\t' -v t="$t" -v d="$desde" '$2 == t && $1 >= d { n++ } END { print n + 0 }' "$REGISTRO"
}

# Roda um teste com a regra dos instáveis e a conferência do config.cfg, e deixa
# o resultado final em $status, $out e $mudou. $ROTULO (a combinação da matriz,
# ou nada) vai junto do nome na lista dos instáveis.
rodar_com_repeticao() {
	local t="$1" primeira vezes
	rodar_teste "$t"
	if [ "$status" = "FALHOU" ]; then
		primeira="$out"
		rodar_teste "$t"
		if [ "$status" = "ok" ]; then
			printf '%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$t" \
				"$(git rev-parse --abbrev-ref HEAD 2>/dev/null)" \
				"$(git rev-parse --short HEAD 2>/dev/null)" >>"$REGISTRO"
			vezes=$(contar_instaveis "$t")
			if [ "$vezes" -ge "$MAX_INSTAVEIS" ]; then
				status="FALHOU (instável pela ${vezes}ª vez: vira correção)"
			else
				status="INSTÁVEL (passou na 2ª)"
				instaveis+=("$t$ROTULO")
			fi
			out="$primeira"
		fi
	fi
	# O teste deixou o config.cfg diferente da cópia fixa? (Vale a última
	# rodada; não repete: quem muda, muda nas duas.) Se passou, vira falha.
	mudou=""
	if config_mudou; then
		mudou=" (mudou o config.cfg)"
		# (O instável acabou de entrar na lista: sai dela, porque agora falha.)
		[ "$status" = "INSTÁVEL (passou na 2ª)" ] && unset 'instaveis[-1]'
		if [ "$status" = "ok" ] || [ "$status" = "INSTÁVEL (passou na 2ª)" ]; then
			status="FALHOU"
			out="o teste passou, mas não devolveu o config.cfg (compare com tests/config_da_bateria.cfg)"
		fi
	fi
}

# Mostra a linha de um teste da bateria comum e conta as falhas.
mostrar_resultado() {
	local t="$1"
	if [ "$status" = "INSTÁVEL (passou na 2ª)" ]; then
		echo "$t: $status"
	elif [ "$status" != "ok" ]; then
		failed=$((failed + 1))
		echo "$t: $status$mudou"
		echo "$out" | grep -E "FALHOU|SCRIPT ERROR|RESULTADO|config.cfg" | head -8 | sed 's/^/    /'
	else
		echo "$t: ok"
	fi
}

# Por que um teste é pulado numa combinação da matriz (vazio = roda). $1 = o
# teste, $2 = a qualidade, $3 = as horas ("sem"/"com"), $4 = a vista.
# Só se pula o que daria a MESMA rodada de outra combinação.
motivo_para_pular() {
	case "$1:$3" in
		check_mountain_trail:com | check_lookout:com)
			echo "força as horas desconhecidas; o par _horas cobre esta" ;;
		check_mountain_trail_horas:sem | check_lookout_horas:sem)
			echo "força as horas falsas; o par sem _horas cobre esta" ;;
	esac
}

# Uma célula da tabela da matriz a partir do $status de uma rodada.
celula() {
	case "$1" in
		ok) echo "ok" ;;
		"INSTÁVEL (passou na 2ª)") echo "INSTÁVEL" ;;
		pulado) echo "-" ;;
		*) echo "FALHOU" ;;
	esac
}

failed=0
if [ $MATRIZ -eq 0 ]; then
	ROTULO=""
	for t in $TESTS; do
		rodar_com_repeticao "$t"
		mostrar_resultado "$t"
	done
else
	# 3m. A MATRIZ (E.5): as 8 combinações, uma depois da outra; dentro de cada
	#     uma, os testes do grupo. Cada combinação troca a cópia fixa do
	#     config.cfg (qualidade e vista) e a Steam de teste (com ou sem horas).
	#     A variável GAME_HUB_MATRIZ_HORAS ("sem"/"com") fica à mão de um teste
	#     que monte a própria biblioteca e queira seguir a combinação.
	inicio_matriz=$SECONDS
	COMBOS=()
	declare -A RESULTADO MOTIVO
	detalhes=""
	for q in leve alta; do
		for h in sem com; do
			for v in first third; do
				combo="$q/$h/$v"
				COMBOS+=("$combo")
				if [ "$h" = "sem" ]; then ligar_steam sem_horas || exit 1; else ligar_steam || exit 1; fi
				export GAME_HUB_MATRIZ_HORAS="$h"
				config_da_matriz "$q" "$v" || exit 1
				ROTULO=" [$combo]"
				echo "== combinação $combo (qualidade $q, $h horas, vista $v) =="
				for t in $TESTS; do
					motivo=$(motivo_para_pular "$t" "$q" "$h" "$v")
					if [ -n "$motivo" ]; then
						RESULTADO["$t|$combo"]="pulado"
						MOTIVO["$t"]="pulado $h horas: $motivo"
						echo "$t: pulado ($motivo)"
						continue
					fi
					t0=$SECONDS
					rodar_com_repeticao "$t"
					RESULTADO["$t|$combo"]="$status"
					echo "$t: $status$mudou ($((SECONDS - t0)) s)"
					if [ "$status" != "ok" ] && [ "$status" != "INSTÁVEL (passou na 2ª)" ]; then
						failed=$((failed + 1))
						detalhes+="$t [$combo]: $status$mudou"$'\n'
						detalhes+="$(echo "$out" | grep -E "FALHOU|SCRIPT ERROR|RESULTADO|config.cfg" | head -8 | sed 's/^/    /')"$'\n'
					fi
				done
			done
		done
	done
	CONFIG_BATERIA="tests/config_da_bateria.cfg"
	unset GAME_HUB_MATRIZ_HORAS

	# A tabela: uma linha por teste, uma coluna por combinação.
	echo
	echo "== a matriz: L/A = Leve/Alta; s/c = sem/com horas; 1/3 = 1ª/3ª pessoa =="
	largura=0
	for t in $TESTS; do [ ${#t} -gt $largura ] && largura=${#t}; done
	printf "%-${largura}s" "teste"
	for combo in "${COMBOS[@]}"; do
		IFS=/ read -r q h v <<<"$combo"
		[ "$q" = "leve" ] && q=L || q=A
		[ "$v" = "first" ] && v=1 || v=3
		printf " %-9s" "$q${h:0:1}$v"
	done
	echo
	for t in $TESTS; do
		printf "%-${largura}s" "$t"
		for combo in "${COMBOS[@]}"; do
			printf " %-9s" "$(celula "${RESULTADO[$t|$combo]}")"
		done
		echo
	done
	for t in $TESTS; do
		[ -n "${MOTIVO[$t]}" ] && echo "  - $t: ${MOTIVO[$t]}"
	done
	if [ -n "$detalhes" ]; then
		echo
		echo "O que falhou:"
		printf '%s' "$detalhes"
	fi
	tempo=$((SECONDS - inicio_matriz))
	echo
	echo "Tempo da matriz: $((tempo / 60)) min $((tempo % 60)) s"
fi

# 4. O compositor nativo (Fase 14, parte 2): os testes do Rust e as licenças
#    dos crates. Só na bateria inteira, no Linux, com o Rust instalado e depois
#    de compilar uma vez (o --offline garante que a bateria nunca baixa nada).
if [ $# -eq 0 ] && [ $MATRIZ -eq 0 ]; then
	if [ "$(uname -s)" != "Linux" ] || ! command -v cargo >/dev/null 2>&1; then
		echo "cargo test: pulado (sem Rust ou fora do Linux)"
	elif [ ! -d native/compositor/target ]; then
		echo "cargo test: pulado (rode antes bash tools/linux/compilar_compositor.sh)"
	else
		if out=$(cargo test --offline --locked --manifest-path native/compositor/Cargo.toml 2>&1); then
			echo "cargo test: ok ($(echo "$out" | grep -oE '[0-9]+ passed' | head -1))"
		else
			failed=$((failed + 1))
			echo "cargo test: FALHOU"
			echo "$out" | grep -E "FAILED|panicked|^error" | head -8 | sed 's/^/    /'
		fi
		if out=$(bash tools/linux/checar_licencas.sh 2>&1); then
			echo "$out" | tail -1
		else
			failed=$((failed + 1))
			echo "$out" | tail -9 | sed 's/^/    /'
		fi
	fi
fi

echo
if [ ${#instaveis[@]} -gt 0 ]; then
	echo "Instáveis desta rodada (passaram na 2ª; registro em $REGISTRO):"
	for t in "${instaveis[@]}"; do echo "    $t"; done
fi
if [ $failed -eq 0 ]; then
	echo "RESULTADO GERAL: TUDO OK"
else
	echo "RESULTADO GERAL: $failed teste(s) com problema"
	exit 1
fi
