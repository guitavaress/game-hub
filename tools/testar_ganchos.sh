#!/usr/bin/env bash
# Prova cada recusa do .githooks/pre-commit num repositório temporário e um commit bom.
# Uso: bash tools/testar_ganchos.sh
set -u
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
EMAIL="32810557+guitavaress@users.noreply.github.com"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

# Os valores falsos são montados aqui, para este script não parecer uma chave nem um SteamID.
CHAVE_FALSA=$(printf 'ABCDEF0123%.0s' 1 2 3 4 | cut -c1-32)
ID_FALSO="7656119""8000000001"

cd "$T"
git init -q .
mkdir .githooks
cp "$RAIZ/.githooks/pre-commit" .githooks/pre-commit
chmod +x .githooks/pre-commit
git config core.hooksPath .githooks
git config user.name "Teste"
git config user.email "$EMAIL"
git config core.autocrlf false

falhas=0
ok()   { echo "  ok: $1"; }
falha(){ echo "  FALHOU: $1"; falhas=$((falhas + 1)); }

# Limpa o índice e a pasta entre os casos (mantém o commit base).
reset() { git reset -q --hard HEAD; git clean -qfd -e .githooks; git config user.email "$EMAIL"; mkdir -p tools assets/x tests docs; }

# commita <descrição>: deve ser recusado
recusa() {
  local desc=$1 saida
  if saida=$(git commit -q -m "teste" 2>&1); then falha "$desc (o commit passou)"; else
    ok "$desc"
    # o valor nunca pode aparecer na mensagem
    if echo "$saida" | grep -qF -e "$CHAVE_FALSA" -e "$ID_FALSO"; then falha "$desc (a mensagem mostrou o valor)"; fi
  fi
  reset
}
aceita() {
  local desc=$1 saida
  if saida=$(git commit -q -m "teste" 2>&1); then ok "$desc"; else falha "$desc (recusado: $saida)"; fi
  reset
}

# Commit base (o gancho roda nele também, então só entra algo permitido).
mkdir -p tools assets/x tests
echo base > tools/base.txt
git add tools/base.txt
git commit -q -m base || { echo "não consegui o commit base"; exit 1; }

echo "Recusas:"
git config user.email "pessoal@exemplo.com"
echo a > tools/a.txt; git add tools/a.txt
recusa "e-mail do autor fora do noreply"

for nome in config.cfg opencode.json .env; do
  echo x > "tools/$nome"; git add -f "tools/$nome"
  recusa "arquivo $nome"
done

printf 'const K = "%s"\n' "$CHAVE_FALSA" > tools/chave.gd; : > tools/chave.gd.uid
git add tools/chave.gd tools/chave.gd.uid
recusa "chave da Steam numa linha adicionada"

printf 'var id = %s\n' "$ID_FALSO" > tools/id.gd; : > tools/id.gd.uid
git add tools/id.gd tools/id.gd.uid
recusa "SteamID64 fora de tests/"

printf 'x' > assets/x/img.png; mkdir -p docs; printf 'x' > docs/print.png
git add docs/print.png
recusa "imagem nova fora das pastas permitidas"

echo x > solto.txt; git add solto.txt
recusa "arquivo novo solto na raiz"

echo "extends Node" > tools/novo.gd; git add tools/novo.gd
recusa ".gd novo sem .uid"

# .gd apagado deixando o .uid órfão
echo "extends Node" > tools/velho.gd; echo "uid://abc" > tools/velho.gd.uid
git add tools/velho.gd tools/velho.gd.uid; git commit -q -m velho
git rm -q --cached tools/velho.gd
recusa ".gd apagado com .uid órfão"

echo "Aceitas:"
printf 'extends Node\n' > tools/bom.gd; echo "uid://bom" > tools/bom.gd.uid
printf 'source_md5="%s"\n' "$(printf 'abcdef0123456789%.0s' 1 2 | cut -c1-32)" > tools/bom.gd.import
printf 'x' > assets/x/ok.png
printf 'var id = %s\n' "$ID_FALSO" > tests/check_id.gd; echo "uid://id" > tests/check_id.gd.uid
git add tools/bom.gd tools/bom.gd.uid tools/bom.gd.import assets/x/ok.png tests/check_id.gd tests/check_id.gd.uid
aceita "commit bom (.gd com .uid, .import com md5, imagem em assets/, SteamID falso em tests/)"

# apagar o .gd junto com o .uid também passa
git rm -q tools/velho.gd tools/velho.gd.uid
aceita "apagar .gd junto com o .uid"

echo
if [ $falhas -eq 0 ]; then echo "RESULTADO: TUDO OK"; else echo "RESULTADO: $falhas FALHA(S)"; exit 1; fi
