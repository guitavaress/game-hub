#!/bin/bash
# Confere em segundos se os .gd compilam (sintaxe e tipos), sem rodar a bateria.
#
# Uso, a partir de qualquer pasta (no Windows, pelo Git Bash):
#   bash tools/checar_scripts.sh                 # os .gd novos/alterados contra o HEAD
#   BASE=fase-N bash tools/checar_scripts.sh     # e também os dos commits desde o merge-base com a ref
#   bash tools/checar_scripts.sh ui/hud.gd ...   # só os arquivos passados
#
# Como funciona: o "godot --check-only" NÃO serve, porque não enxerga os
# autoloads nem os arquivos importados e acusa erro falso em ui/hud.gd,
# autoload/voice.gd, player/player.gd... Por isso o tools/checar_scripts.gd roda
# com "-s" (com os autoloads no lugar) e carrega cada script, que a Godot compila.
# Entra na fila da Godot (tools/com_trava.sh), como a bateria.
# Imprime "ok" ou os erros com arquivo e linha; sai com 1 se houver erro.
#
# A Godot padrão é a de C:\Godot; para usar outra: GODOT=/caminho/da/godot
if [ -z "$GODOT" ]; then
	if [ -x "/c/Godot/Godot_v4.7.2-stable_win64_console.exe" ]; then
		GODOT="/c/Godot/Godot_v4.7.2-stable_win64_console.exe"
	elif command -v godot >/dev/null 2>&1; then
		GODOT="$(command -v godot)"
	else
		GODOT="$HOME/.local/bin/godot"
	fi
fi
cd "$(dirname "$0")/.." || exit 1
if [ ! -x "$GODOT" ]; then
	echo "Godot não encontrada em $GODOT (use a variável GODOT)."
	exit 1
fi

# A lista de arquivos.
if [ $# -gt 0 ]; then
	lista=$(printf '%s\n' "$@")
else
	lista=$(
		{
			git diff --name-only --diff-filter=d HEAD 2>/dev/null
			git ls-files --others --exclude-standard
			if [ -n "$BASE" ]; then
				mb=$(git merge-base "$BASE" HEAD 2>/dev/null) &&
					git diff --name-only --diff-filter=d "$mb" HEAD
			fi
		} | grep '\.gd$' | sort -u
	)
fi
# Só os que existem (um .gd apagado não tem o que conferir).
arquivos=()
while IFS= read -r f; do
	[ -n "$f" ] && [ -f "$f" ] && arquivos+=("$f")
done <<<"$lista"
if [ ${#arquivos[@]} -eq 0 ]; then
	echo "ok (nenhum .gd para conferir)"
	exit 0
fi

# Sem a importação (.godot/) os class_name e os sons não existem e tudo acusaria
# erro falso: importa uma vez, na fila.
if [ ! -f .godot/global_script_class_cache.cfg ]; then
	echo "== importando o projeto (primeira vez neste worktree) =="
	bash tools/com_trava.sh timeout 600 "$GODOT" --headless --path . --import >/dev/null 2>&1
fi

saida=$(bash tools/com_trava.sh timeout 300 "$GODOT" --headless --path . \
	-s res://tools/checar_scripts.gd -- "${arquivos[@]}" 2>&1)
codigo=$?
# Os erros úteis: a linha do erro e a do "at:" com arquivo e linha (sem repetir).
erros=$(echo "$saida" | grep -E "^(SCRIPT ERROR|FALHOU)|^   at: GDScript::reload" | awk '!v[$0]++')
if [ $codigo -eq 0 ] && ! echo "$saida" | grep -q "^FALHOU"; then
	echo "ok (${#arquivos[@]} arquivo(s))"
	exit 0
fi
echo "$erros"
[ -z "$erros" ] && echo "$saida" | tail -15
echo "ERROS na conferência dos scripts"
exit 1
