#!/bin/bash
# Abre uma SEGUNDA janela do hub na mesma máquina, para testar o encontro
# (Fase 21.6) sem tocar no seu config.cfg.
#
# Uso, da raiz do projeto (no Windows, pelo Git Bash):
#   bash tools/abrir_segunda_janela.sh
#       1. abra o hub como de costume (a sua casa);
#       2. rode este roteiro: abre outro hub, com outra cor de avatar;
#       3. numa janela: Esc › Encontro › "Abrir a casa para visita";
#       4. na outra: Esc › Encontro › Visitar, com o endereço e o código que
#          apareceram (na mesma máquina serve 127.0.0.1:47630) › Entrar.
#
# Como isola o seu config: cria um config de teste numa pasta temporária (fora
# do repositório) e abre a Godot com o argumento --config-so-leitura=<arquivo>
# (depois do "--"). Com ele, o AppConfig lê SÓ esse arquivo e nunca grava em
# nenhum config (nem neste, nem no seu config.cfg). As mudanças que você fizer
# nessa janela somem ao fechar. O cache e o resto do user:// continuam os mesmos.
#
# A Godot padrão é a de C:\Godot (Windows) ou a do PATH (Linux); para usar outra:
#   GODOT=/caminho/godot bash tools/abrir_segunda_janela.sh

cd "$(dirname "$0")/.." || exit 1
RAIZ=$(pwd)

if [ -z "$GODOT" ]; then
	if [ -x /c/Godot/Godot_v4.7.2-stable_win64.exe ]; then
		GODOT=/c/Godot/Godot_v4.7.2-stable_win64.exe
	elif [ -x "$HOME/.local/bin/godot" ]; then
		GODOT="$HOME/.local/bin/godot"
	else
		GODOT=godot
	fi
fi
if ! command -v "$GODOT" >/dev/null 2>&1 && [ ! -x "$GODOT" ]; then
	echo "Godot não encontrada em $GODOT (use a variável GODOT)."
	exit 1
fi

# A pasta temporária do config de teste (fora do repositório).
PASTA=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/game-hub-segunda-janela")
mkdir -p "$PASTA"
CONFIG="$PASTA/config_segunda_janela.cfg"

# O config de teste: outro avatar (camiseta verde, cabelo claro), porta própria
# (47631, para o caso de esta janela abrir a casa também), o cartão de controles
# já visto e os amigos desligados.
cat > "$CONFIG" <<'EOF'
; Config de teste da segunda janela (só de leitura; nada é gravado aqui).
[avatar]
body="human"
skin="#e0b48a"
eyes="#1f3b2c"
hair="#d9c27a"
shirt="#2fa84f"
pants="#3a3a4a"

[meeting]
port=47631

[ui]
seen_controls_hint=true

[steam]
friends_enabled=false
EOF

# No Windows, a Godot quer o caminho no formato C:/... (cygpath -m).
if command -v cygpath >/dev/null 2>&1; then
	CONFIG_ARG=$(cygpath -m "$CONFIG")
	RAIZ_ARG=$(cygpath -m "$RAIZ")
else
	CONFIG_ARG="$CONFIG"
	RAIZ_ARG="$RAIZ"
fi

echo "Abrindo a segunda janela (config de teste, só de leitura)."
exec "$GODOT" --path "$RAIZ_ARG" -- "--config-so-leitura=$CONFIG_ARG"
