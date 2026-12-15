#!/usr/bin/env bash
# Liga os ganchos do repositório (.githooks/) e o e-mail noreply neste clone.
# Idempotente. A configuração vale para todos os worktrees do mesmo clone.
set -eu
cd "$(git rev-parse --show-toplevel)"
EMAIL="32810557+guitavaress@users.noreply.github.com"

atual=$(git config --local --get core.hooksPath || true)
if [ "$atual" = ".githooks" ]; then
  echo "ok: core.hooksPath já era .githooks"
else
  git config --local core.hooksPath .githooks
  echo "feito: core.hooksPath = .githooks"
fi

atual=$(git config --local --get user.email || true)
if [ "$atual" = "$EMAIL" ]; then
  echo "ok: user.email já era o noreply"
else
  git config --local user.email "$EMAIL"
  echo "feito: user.email = o noreply do GitHub"
fi
chmod +x .githooks/* 2>/dev/null || true
echo "Pronto. Teste com: bash tools/testar_ganchos.sh"
