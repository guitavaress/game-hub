#!/bin/bash
# Roda a prova COM JANELA da troca de casa (tools/provar_troca_de_casa.gd) e julga.
# Falha (saída 1) se o log da Godot tiver "did not unpair", se a Godot sair com
# código diferente de 0 (queda) ou se faltar a linha final "FIM SEM CAIR".
# Entra na fila da Godot e usa o ambiente da bateria (sem amigos de verdade).
# Leva ~1 minuto. Rode no desktop antes de cada merge que mexe em corpo, luz ou camada.
#
# Uso: bash tools/provar_troca_de_casa.sh

cd "$(dirname "$0")/.." || exit 1
SAIDA=$(mktemp)
trap 'rm -f "$SAIDA"' EXIT

# Sem a sincronia vertical: com o monitor dormindo, ela segura a Godot em uns 4 FPS, e o tempo acaba.
timeout 240 bash tools/godot_da_bateria.sh --disable-vsync --path . -s res://tools/provar_troca_de_casa.gd >"$SAIDA" 2>&1
CODIGO=$?

grep -E '^\[PROVA\]|did not unpair|SCRIPT ERROR|^ERROR' "$SAIDA" | sort | uniq -c | sort -rn | head -20

FALHOU=0
AVISOS=$(grep -c "did not unpair" "$SAIDA")
if [ "$AVISOS" -gt 0 ]; then
	echo "FALHOU: $AVISOS aviso(s) 'did not unpair'"
	FALHOU=1
fi
if [ "$CODIGO" -ne 0 ]; then
	echo "FALHOU: a Godot saiu com código $CODIGO (queda ou tempo esgotado)"
	FALHOU=1
fi
if ! grep -q "FIM SEM CAIR" "$SAIDA"; then
	echo "FALHOU: faltou a linha final 'FIM SEM CAIR'"
	FALHOU=1
fi
if [ "$FALHOU" -eq 0 ]; then
	echo "PROVA OK: 4 trocas, 0 avisos, saída 0"
fi
exit "$FALHOU"
