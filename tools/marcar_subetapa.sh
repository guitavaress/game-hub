#!/bin/bash
# Uso: bash tools/marcar_subetapa.sh <plano.md> <id> [hash]
# Marca a subetapa como feita: "- [ ] **E.3 ..." vira "- [x] **E.3 ...** — `hash`, data".
# O hash curto é o do HEAD, se não vier. Não commita; avisa se não achar o item.

if [ $# -lt 2 ]; then
	echo "Uso: bash tools/marcar_subetapa.sh <plano.md> <id> [hash]"
	exit 2
fi
PLANO="$1"
ID="$2"
HASH="${3:-$(git rev-parse --short HEAD)}"
[ -f "$PLANO" ] || { echo "plano não encontrado: $PLANO"; exit 1; }

# O "." do id vale como ponto de verdade: escapa para a busca.
ID_RE=$(printf '%s' "$ID" | sed 's/[.[\*^$/]/\\&/g')
if grep -q -- "^- \[x\] \*\*$ID " "$PLANO"; then
	echo "A subetapa $ID já está marcada [x] em $PLANO."
	exit 0
fi
if ! grep -q -- "^- \[ \] \*\*$ID " "$PLANO"; then
	echo "Não achei o item '- [ ] **$ID ' em $PLANO."
	exit 1
fi

DATA=$(date +%F)
# Troca só a linha do item: o [ ] vira [x] e o hash entra logo depois do título em negrito.
sed -i -E "s/^- \[ \] \*\*$ID_RE ([^*]*)\*\*/- [x] **$ID \1** — \`$HASH\`, $DATA/" "$PLANO"
if grep -q -- "^- \[x\] \*\*$ID " "$PLANO"; then
	grep -- "^- \[x\] \*\*$ID " "$PLANO" | cut -c1-140
	echo "Marcada (sem commit). Confira com git diff."
else
	echo "Não consegui marcar: o título de '$ID' tem um formato diferente."
	exit 1
fi
