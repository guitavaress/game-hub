---
status: crua
versao: V2
custo: P
data: "2026-12-27"
---

<!-- status: crua | madura | virou-fase | descartada · versao: V1 a V6 · custo: P | M | G -->

## O que é
O arquivo dos seus avatares passa a ser relido antes de tomar o lugar do antigo, como já faz a lista de moradores da vila.

## Para quem / por que importa
Com o disco cheio, a Godot não avisa que a escrita falhou. O arquivo novo, cortado, tomaria o lugar do bom, e "Meus avatares" se perderia. Foi achado na [Fase 26](../plans/fase-26.md), quando a 26.7 resolveu o mesmo caso na vila.

## Menor versão que já dá para testar
- Em `autoload/avatars.gd`, o `_write()` relê o arquivo novo e só o troca de lugar se o texto for o mesmo. O modelo é o `village_residents.gd`.

## Dúvidas
- O `config.cfg` grava direto por cima do antigo. Ele pede o mesmo cuidado?

## Caminhos descartados
- Nenhum por enquanto.
