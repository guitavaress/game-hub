#!/bin/bash
# Uso: bash tools/status.sh [branch-da-fase]
# O estado de tudo numa tela só: branch, worktrees (à frente/atrás da branch da
# fase, mudanças não commitadas), Godot rodando, a trava da fila e as abas do Orca.
# Só lê; não imprime nada do user://.

RAIZ=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "fora de um repositório git"; exit 1; }
cd "$RAIZ" || exit 1
FASE="${1:-$(git rev-parse --abbrev-ref HEAD)}"

echo "== Checkout =="
echo "branch: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s' | cut -c1-80)"
echo "branch da fase (referência): $FASE"
echo

echo "== Worktrees (à frente/atrás de $FASE) =="
atual=""
ramo=""
imprimir() {
	[ -z "$atual" ] && return
	local nome="${ramo:-(HEAD solto)}"
	local fa="-"
	if [ -n "$ramo" ]; then
		fa=$(git rev-list --left-right --count "$FASE...$ramo" 2>/dev/null | awk '{print "à frente " $2 ", atrás " $1}')
		[ -z "$fa" ] && fa="-"
	fi
	local sujo
	if [ -n "$(git -C "$atual" status --short 2>/dev/null)" ]; then sujo="MUDANÇAS não commitadas"; else sujo="limpo"; fi
	printf '  %-28s %-32s %s\n' "$nome" "$fa" "$sujo"
	printf '      %s\n' "$atual"
}
while IFS= read -r linha; do
	case "$linha" in
		"worktree "*) imprimir; atual="${linha#worktree }"; ramo="" ;;
		"branch "*) ramo="${linha#branch refs/heads/}" ;;
	esac
done < <(git worktree list --porcelain; echo)
imprimir
echo

echo "== Godot rodando =="
godots=""
case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*)
		godots=$(powershell -NoProfile -Command - <<'PS' 2>/dev/null | tr -d '\r'
Get-CimInstance Win32_Process -Filter "Name like 'Godot%'" | ForEach-Object { "$($_.ProcessId)`t$($_.CommandLine)" }
PS
)
		;;
	*)
		godots=$(pgrep -af '[Gg]odot' | awk '{pid=$1; $1=""; print pid "\t" substr($0,2)}')
		;;
esac
if [ -z "$godots" ]; then
	echo "  nenhuma"
else
	while IFS=$'\t' read -r pid cmd; do
		[ -z "$pid" ] && continue
		if echo "$cmd" | grep -Eq -- '(^| )(-s|--headless)( |$)'; then tipo="TESTE "; else tipo="editor"; fi
		echo "  [$tipo] pid $pid  $(echo "$cmd" | sed 's/^"[^"]*"//' | cut -c1-90)"
	done <<<"$godots"
fi
echo

echo "== Trava da fila (tools/com_trava.sh) =="
source tools/trava.sh
for pista in "$TRAVA".pista?; do
	[ -d "$pista" ] && echo "  pista ${pista##*pista}: em uso (pid $(cat "$pista/pid" 2>/dev/null))"
done
if [ -d "$TRAVA" ]; then
	dono=$(cat "$TRAVA/pid" 2>/dev/null)
	if [ -n "$dono" ] && ! kill -0 "$dono" 2>/dev/null; then
		echo "  tomada por um processo que não existe mais (pid $dono): trava velha"
	else
		echo "  TOMADA (pid ${dono:-?})"
	fi
else
	echo "  livre"
fi
echo

echo "== Abas do Orca =="
if command -v orca >/dev/null 2>&1; then
	abas=$(orca terminal list 2>/dev/null | grep '^term_' | sed -e 's/^term_[^ ]*  //' -e 's/  connected.*//' | cut -c1-100)
	if [ -n "$abas" ]; then
		echo "$abas" | sed 's/^/  /'
	else
		echo "  (nenhuma, ou o Orca não respondeu)"
	fi
else
	echo "  comando orca não encontrado"
fi
