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
#
# AS PISTAS (2026-12-24): até 6 testes rodam ao mesmo tempo, cada um com o seu
# user:// (tools/trava.sh). Por isso as linhas saem na ordem em que acabam. Quem
# falha numa pista roda de novo no fim, sozinho, antes de contar como falha: com
# o PC cheio, um teste sensível ao tempo pode falhar à toa. GAME_HUB_PISTAS=1
# volta a rodar um por um.
#
# NO GITHUB (2026-12-28): a bateria roda também no GitHub Actions, dividida em
# pedaços (.github/workflows/bateria.yml; como ler: tests/README.md). Só ele usa:
#   --so-importar        importa o projeto e para (só como PRIMEIRO argumento)
#   --pedaco 3/8         o 3º de 8 pedaços, divididos por tests/tempos.txt
#   --matriz --combinacao leve/sem/first   uma combinação só
#   --matriz --listar    o que a matriz roda ("teste combinação roda|pulado")
#   GAME_HUB_RESULTADOS=<pasta>  guarda ali o resultado e a saída de cada teste
#   GAME_HUB_LIMITE_TESTE / GAME_HUB_LIMITE_IMPORTACAO  os limites, em segundos

cd "$(dirname "$0")/.." || exit 1
source tests/ambiente_da_bateria.sh
[[ " $* " == *" --listar "* ]] || achar_godot || exit 1

source tools/trava.sh

LIMITE_TESTE="${GAME_HUB_LIMITE_TESTE:-240}"
LIMITE_IMPORTACAO="${GAME_HUB_LIMITE_IMPORTACAO:-300}"

# A pasta desta rodada (os resultados e as cópias da matriz), fora do repositório.
# As que sobraram de uma rodada derrubada saem depois de um dia.
find "$(pasta_comum)" -maxdepth 1 -name 'game-hub-rodada.*' -mmin +1440 -exec rm -rf {} + 2>/dev/null
RODADA="$(caminho_absoluto "$(mktemp -d "$(pasta_comum)/game-hub-rodada.XXXXXX")")"
[ -n "$RODADA" ] || { echo "Não consegui criar a pasta da rodada."; exit 1; }
trap 'soltar_trava "$TRAVA" $$; rm -rf "$RODADA"' EXIT
# Ctrl+C ou kill: para de lançar. O teste que já está numa pista acaba, e só então
# ela é solta (a Godot dele ainda usa a pasta de dados).
trap 'exit 130' INT
trap 'exit 143' TERM

# A Steam da bateria: a de mentira (padrão) ou a deste PC (--biblioteca-real).
# A matriz troca a Steam de cada combinação mais abaixo.
MATRIZ=0
SO_IMPORTAR=0
SO_COMBINACAO=""
LISTAR=0
PEDACO=""
if [ "$1" = "--matriz" ]; then
	shift
	MATRIZ=1
	if [ "$1" = "--combinacao" ]; then
		SO_COMBINACAO="$2"
		[[ "$SO_COMBINACAO" =~ ^(leve|alta)/(sem|com)/(first|third)$ ]] || { echo "Combinação desconhecida: '$2'."; exit 2; }
		shift 2
	elif [ "$1" = "--listar" ]; then
		LISTAR=1
		shift
	fi
	ligar_steam || exit 1
	[ $LISTAR -eq 1 ] || echo "== matriz: qualidade x horas x vista (a Steam de teste, com e sem horas) =="
elif [ "$1" = "--biblioteca-real" ]; then
	shift
	ligar_steam real
	echo "== biblioteca: a Steam deste PC (--biblioteca-real) =="
else
	if [ "$1" = "--so-importar" ]; then
		SO_IMPORTAR=1
		shift
	elif [ "$1" = "--pedaco" ]; then
		PEDACO="$2"
		if ! [[ "$PEDACO" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || [ "${PEDACO%/*}" -gt "${PEDACO#*/}" ]; then
			echo "Uso: --pedaco i/n, com i de 1 a n (veio '$2')."
			exit 2
		fi
		shift 2
	fi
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
	check_village                # a vila entre a cidade e a montanha (26.5): qualidade e horas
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
	# Os amigos vivos (27.5): as portas e os pontos de sobra da praça mudam com
	# as horas. (As contas do check_friend_crowd já passam pelas três qualidades.)
	check_friend_crowd_portas    # as fileiras nas portas, o sono e a casa que troca
)

if [ $# -gt 0 ]; then
	TESTS="$*"
elif [ $MATRIZ -eq 1 ]; then
	TESTS="${GRUPO_MATRIZ[*]}"
else
	TESTS=$(ls tests/check_*.gd | xargs -n1 basename | sed 's/\.gd$//')
fi

# O pedaço i de n: do teste mais lento ao mais rápido, cada um vai para o pedaço
# mais leve até ali. A mesma conta em toda máquina dá a mesma divisão.
if [ -n "$PEDACO" ]; then
	TESTS=$(printf '%s\n' $TESTS | LC_ALL=C awk '
		NR == FNR { if ($1 !~ /^#/) tempo[$1] = $2; next }
		{ print (($1 in tempo) ? tempo[$1] : 30), $1 }' tests/tempos.txt - |
		LC_ALL=C sort -k1,1nr -k2,2 |
		LC_ALL=C awk -v i="${PEDACO%/*}" -v n="${PEDACO#*/}" '
			{ m = 1; for (k = 2; k <= n; k++) if (soma[k] + 0 < soma[m] + 0) m = k
			  soma[m] += $1; if (m == i) print $2 }')
	echo "== pedaço $PEDACO: $(echo $TESTS | wc -w) teste(s) =="
fi

# Os que medem o tempo do PC: rodam sozinhos no fim, com as pistas vazias. (O
# check_perf_tool só confere o formato das linhas da ferramenta: vai numa pista.)
SOZINHOS=" check_mountain_measure "

# Roda um trecho com a máquina só para ele (dentro de um com_trava.sh, já está).
ficar_sozinho() { [ -n "$GODOT_HUB_TRAVA" ] || tomar_trava; }
deixar_de_ficar_sozinho() { [ -n "$GODOT_HUB_TRAVA" ] || soltar_trava "$TRAVA" $$; }

# 1. Importa o projeto e procura erros de script. (A importação é do editor:
#    roda com o ambiente de sempre, sem o user:// da bateria, e sozinha.)
importar_projeto() {
	local saida codigo errors antes=$SECONDS
	ficar_sozinho
	echo "== importando o projeto =="
	saida=$(timeout "$LIMITE_IMPORTACAO" "$GODOT" --headless --path . --import 2>&1)
	codigo=$?
	deixar_de_ficar_sozinho
	errors=$(echo "$saida" | grep -iE "script error|parse error" | head -5)
	if [ -n "$errors" ]; then
		echo "$errors"
		echo "RESULTADO GERAL: erro de script ao importar"
		exit 1
	fi
	if [ $codigo -eq 124 ]; then
		echo "RESULTADO GERAL: a importação passou do limite de $LIMITE_IMPORTACAO s"
		exit 1
	fi
	echo "== importado em $((SECONDS - antes)) s ($(echo "$saida" | grep -c 'reimport') linha(s) de reimportação) =="
	[ -z "$GAME_HUB_RESULTADOS" ] || { mkdir -p "$GAME_HUB_RESULTADOS" && echo "$saida" >"$GAME_HUB_RESULTADOS/importacao.txt"; }
}
[ $LISTAR -eq 1 ] || importar_projeto
[ $SO_IMPORTAR -eq 0 ] || exit 0

# 2. O user:// de uma pista ($1), com a conferência do ambiente_da_bateria.sh uma
#    vez por rodada. Se a troca não pegar, a bateria para: a marca "parar" avisa.
usar_pista() {
	local pronta="$RODADA/pista$1"
	if [ ! -f "$pronta" ]; then
		if ! preparar_user_da_bateria "$1"; then
			: >"$RODADA/parar"
			return 1
		fi
		declare -p DADOS_BATERIA USER_BATERIA GODOT_BATERIA | sed 's/^declare /declare -g /' >"$pronta"
	fi
	source "$pronta"
}
[ $LISTAR -eq 1 ] || echo "== $PISTAS pista(s) =="

# 3. Roda cada teste. Cada um imprime "RESULTADO: TUDO OK" (ou as falhas).
#
#    Instáveis (Fase Ambiente, E.2): se um teste dá FALHOU, ele roda de novo UMA
#    vez, sozinho, no fim. Se passar, conta como ok, mas aparece como "INSTÁVEL (passou na 2ª)",
#    entra na lista do fim e vira uma linha no registro
#    <git-common-dir>/game-hub-instaveis.tsv (um só para todos os worktrees, fora
#    do repositório). A conta de um teste vale desde o último commit que mudou
#    tests/<teste>.gd (consertar o teste zera a conta); na 3ª instabilidade dentro
#    dela, o teste falha de vez. ERRO DE SCRIPT nunca é repetido nem é instável.
REGISTRO="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)/game-hub-instaveis.tsv"
MAX_INSTAVEIS=3

# Roda um teste uma vez, com o config.cfg fixo, e deixa o resultado em $out e
# $status.
rodar_teste() {
	local t="$1" args=() engine=()
	[ "$t" = "check_phase3_cache" ] && args=(-- --mode=cached)
	# Estes medem quadro a quadro, com o tempo do jogo (veja o _set_rate do check_cabeca).
	[[ " check_cabeca check_maos check_gestos check_friend_body " == *" $t "* ]] && engine=(--fixed-fps 60)
	if ! semear_config; then
		: >"$RODADA/parar"
		status="FALHOU"
		out="RESULTADO: o config.cfg da bateria não foi copiado"
		return
	fi
	out=$(timeout "$LIMITE_TESTE" "${GODOT_BATERIA[@]}" --headless "${engine[@]}" --path . -s "res://tests/$t.gd" "${args[@]}" 2>&1)
	[ $? -ne 124 ] || out+=$'\n'"RESULTADO: passou do limite de $LIMITE_TESTE s"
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

# O teste deixou o config.cfg diferente da cópia fixa? Se passou, vira falha.
conferir_config() {
	mudou=""
	if config_mudou; then
		mudou=" (mudou o config.cfg)"
		if [ "$status" = "ok" ]; then
			status="FALHOU"
			out="o teste passou, mas não devolveu o config.cfg (compare com tests/config_da_bateria.cfg)"
			return 1
		fi
	fi
	return 0
}

# A segunda vez, sozinho, de um teste que deu FALHOU numa pista.
repetir() {
	local t="$1" primeira="$2" vezes
	rodar_teste "$t"
	conferir_config || return
	[ "$status" = "ok" ] || return
	printf '%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$t" \
		"$(git rev-parse --abbrev-ref HEAD 2>/dev/null)" \
		"$(git rev-parse --short HEAD 2>/dev/null)" >>"$REGISTRO"
	out="$primeira"
	vezes=$(contar_instaveis "$t")
	if [ "$vezes" -ge "$MAX_INSTAVEIS" ]; then
		status="FALHOU (instável pela ${vezes}ª vez: vira correção)"
	else
		status="INSTÁVEL (passou na 2ª)"
	fi
}

# Guarda o resultado de um teste ($status, $out e $mudou) e mostra a linha dele.
# $1 = o teste. Tudo sai num printf só: duas pistas não misturam as linhas.
anotar() {
	local t="$1" nota detalhe=""
	nota="$RODADA/$t${ROTULO//\//-}"
	printf '%s\n' "$status" >"$nota.status"
	if [ "$status" != "ok" ] && [ "$status" != "INSTÁVEL (passou na 2ª)" ]; then
		detalhe=$'\n'"$(echo "$out" | grep -E "FALHOU|SCRIPT ERROR|RESULTADO|config.cfg" | head -8 | sed 's/^/    /')"
		printf '%s%s: %s%s%s\n' "$t" "$ROTULO" "$status" "$mudou" "$detalhe" >"$nota.detalhe"
	fi
	guardar_resultado "$t" "$status$mudou" "$((SECONDS - T0))"
	printf '%s: %s%s%s (%s s)%s\n' "$t" "$status" "$mudou" "$ROTULO" "$((SECONDS - T0))" "$detalhe"
}

# Para o job final do GitHub (GAME_HUB_RESULTADOS): uma linha "teste, combinação,
# resultado, segundos" assim que o teste acaba, e a saída inteira dele. $1 = o teste,
# $2 = o resultado, $3 = os segundos. O teste que se pulou inteiro (disse "pulado" e não
# conferiu mais nada) não é um "ok": o resultado dele é "só no PC".
guardar_resultado() {
	local nome="$1${ROTULO//\//-}" combo="${ROTULO# [}" resultado="$2"
	[ -n "$GAME_HUB_RESULTADOS" ] || return 0
	combo="${combo%]}"
	if [ "$resultado" = "ok" ] && grep -q "pulado" <<<"$out" && ! grep -F "[ok]" <<<"$out" | grep -qv "pulado"; then
		resultado="só no PC"
	fi
	mkdir -p "$GAME_HUB_RESULTADOS/saidas"
	printf '%s\n' "$out" >"$GAME_HUB_RESULTADOS/saidas/$nome.txt"
	[ ! -f "$RODADA/$nome.primeira" ] || cp "$RODADA/$nome.primeira" "$GAME_HUB_RESULTADOS/saidas/$nome.primeira.txt"
	printf '%s\t%s\t%s\t%s\n' "$1" "${combo:--}" "$resultado" "$3" >>"$GAME_HUB_RESULTADOS/resultados.tsv"
}

# Lança um teste na primeira pista livre. $ROTULO (a combinação da matriz, ou nada)
# vai junto do nome. Quem falha fica para o fim, com a saída da primeira vez.
lancar() {
	local t="$1"
	tomar_pista
	(
		trap 'exit 130' INT
		trap 'exit 143' TERM
		trap 'soltar_trava "$TRAVA.pista$PISTA" $BASHPID' EXIT
		echo $BASHPID >"$TRAVA.pista$PISTA/pid"
		T0=$SECONDS
		usar_pista "$PISTA" || exit 1
		rodar_teste "$t"
		if [ "$status" = "FALHOU" ]; then
			printf '%s' "$out" >"$RODADA/$t${ROTULO//\//-}.primeira"
			exit 0
		fi
		conferir_config
		anotar "$t"
	) &
}

# Espera as pistas desta rodada e roda, com a máquina só para eles, os que falharam
# e os que medem tempo. $FILA: uma linha por teste, com a combinação da matriz.
FILA=()
por_na_fila() {
	FILA+=("$1|$ROTULO|$CONFIG_BATERIA|$GAME_HUB_STEAM_ROOT|$GAME_HUB_MATRIZ_HORAS")
	[[ "$SOZINHOS" == *" $1 "* ]] || lancar "$1"
}
fechar_rodada() {
	local item t primeira sozinho=0
	wait
	[ -f "$RODADA/parar" ] && { echo "RESULTADO GERAL: user:// da bateria não preparado"; exit 1; }
	for item in "${FILA[@]}"; do
		IFS='|' read -r t ROTULO CONFIG_BATERIA GAME_HUB_STEAM_ROOT GAME_HUB_MATRIZ_HORAS <<<"$item"
		primeira="$RODADA/$t${ROTULO//\//-}.primeira"
		[ -f "$primeira" ] || [[ "$SOZINHOS" == *" $t "* ]] || continue
		[ $sozinho -eq 0 ] && ficar_sozinho
		sozinho=1
		T0=$SECONDS
		usar_pista 1 || { echo "RESULTADO GERAL: user:// da bateria não preparado"; exit 1; }
		if [ ! -f "$primeira" ]; then
			rodar_teste "$t"
			[ "$status" = "FALHOU" ] || conferir_config
			printf '%s' "$out" >"$primeira"
		else
			status="FALHOU"
		fi
		[ "$status" = "FALHOU" ] && repetir "$t" "$(cat "$primeira")"
		anotar "$t"
	done
	[ $sozinho -eq 0 ] || deixar_de_ficar_sozinho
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

inicio=$SECONDS
if [ $MATRIZ -eq 0 ]; then
	ROTULO=""
	for t in $TESTS; do por_na_fila "$t"; done
	fechar_rodada
else
	# 3m. A MATRIZ (E.5): as 8 combinações do grupo, também pelas pistas. Cada
	#     combinação troca a cópia fixa do config.cfg (qualidade e vista) e a Steam
	#     de teste (com ou sem horas).
	#     A variável GAME_HUB_MATRIZ_HORAS ("sem"/"com") fica à mão de um teste
	#     que monte a própria biblioteca e queira seguir a combinação.
	COMBOS=()
	declare -A MOTIVO
	steam_com="$GAME_HUB_STEAM_ROOT"
	ligar_steam sem_horas || exit 1
	steam_sem="$GAME_HUB_STEAM_ROOT"
	for q in leve alta; do
		for h in sem com; do
			for v in first third; do
				combo="$q/$h/$v"
				[ -z "$SO_COMBINACAO" ] || [ "$combo" = "$SO_COMBINACAO" ] || continue
				if [ $LISTAR -eq 1 ]; then
					for t in $TESTS; do
						[ -n "$(motivo_para_pular "$t" "$q" "$h" "$v")" ] && echo "$t $combo pulado" || echo "$t $combo roda"
					done
					continue
				fi
				COMBOS+=("$combo")
				[ "$h" = "sem" ] && GAME_HUB_STEAM_ROOT="$steam_sem" || GAME_HUB_STEAM_ROOT="$steam_com"
				export GAME_HUB_MATRIZ_HORAS="$h"
				config_da_matriz "$q" "$v" || exit 1
				ROTULO=" [$combo]"
				for t in $TESTS; do
					motivo=$(motivo_para_pular "$t" "$q" "$h" "$v")
					if [ -n "$motivo" ]; then
						echo "pulado" >"$RODADA/$t${ROTULO//\//-}.status"
						MOTIVO["$t"]="pulado $h horas: $motivo"
						out="$motivo"
						guardar_resultado "$t" pulado 0
						continue
					fi
					por_na_fila "$t"
				done
			done
		done
	done
	[ $LISTAR -eq 0 ] || exit 0
	fechar_rodada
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
			printf " %-9s" "$(celula "$(cat "$RODADA/$t [${combo//\//-}].status" 2>/dev/null)")"
		done
		echo
	done
	for t in $TESTS; do
		[ -n "${MOTIVO[$t]}" ] && echo "  - $t: ${MOTIVO[$t]}"
	done
	if compgen -G "$RODADA/*.detalhe" >/dev/null; then
		echo
		echo "O que falhou:"
		cat "$RODADA"/*.detalhe
	fi
fi
failed=$(compgen -G "$RODADA/*.detalhe" | wc -l)

# 4. O compositor nativo (Fase 14, parte 2): os testes do Rust e as licenças
#    dos crates. Só na bateria inteira, no Linux, com o Rust instalado e depois
#    de compilar uma vez (o --offline garante que a bateria nunca baixa nada).
if [ $# -eq 0 ] && [ $MATRIZ -eq 0 ] && [ -z "$PEDACO" ]; then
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
echo "Tempo: $(((SECONDS - inicio) / 60)) min $(((SECONDS - inicio) % 60)) s"
instaveis=$(grep -l "^INSTÁVEL" "$RODADA"/*.status 2>/dev/null)
if [ -n "$instaveis" ]; then
	echo "Instáveis desta rodada (passaram na 2ª; registro em $REGISTRO):"
	echo "$instaveis" | sed 's|.*/|    |; s|\.status$||'
fi
# Um teste que não deixou resultado (a pista morreu no meio) nunca passa calado.
for item in "${FILA[@]}"; do
	IFS='|' read -r t ROTULO _ <<<"$item"
	if [ ! -f "$RODADA/$t${ROTULO//\//-}.status" ]; then
		echo "$t$ROTULO: SEM RESULTADO"
		failed=$((failed + 1))
	fi
done
if [ $failed -eq 0 ]; then
	echo "RESULTADO GERAL: TUDO OK"
else
	echo "RESULTADO GERAL: $failed teste(s) com problema"
	exit 1
fi
