---
status: crua
versao: V1
custo: P
data: "2026-12-28"
---

<!-- status: crua | madura | virou-fase | descartada · versao: V1 a V6 · custo: P | M | G -->

## O que é
Mais testes do hub rodam com `--fixed-fps 60`, que faz a Godot correr sem esperar o relógio de verdade.

## Para quem / por que importa
É para os agentes. Quatro testes já rodam assim, e o `check_cabeca` caiu de 148 para 9 segundos. O ganho estimado para a bateria inteira no PC é de até 1 minuto e meio, e talvez menos testes instáveis.

## Menor versão que já dá para testar
- Três testes, com e sem a opção, três vezes cada: `check_jogador_peso`, `check_home` e `check_village`. Ela só entra onde o resultado não muda e o tempo cai.

## Dúvidas
- Os que comparam com `get_ticks_msec` continuam no relógio de verdade (o dia e a noite do `check_home`, por exemplo). Quais são?
- O `check_jogador_peso` tem um pedaço a 144 FPS, que precisa rodar sem a opção.

## Caminhos descartados
- **Encurtar os passeios longos dos amigos e dos robozinhos.** Foram eles que acharam as travas raras da Fase 27.
