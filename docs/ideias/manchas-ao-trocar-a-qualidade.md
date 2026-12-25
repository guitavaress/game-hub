---
status: crua
versao: V1
custo: P
data: "2026-12-25"
---

<!-- status: crua | madura | virou-fase | descartada · versao: V1 a V6 · custo: P | M | G -->

## O que é
Um defeito raro: ao trocar a qualidade no menu (visto da Alta para a Média, na cabana), a tela às vezes fica com manchas grandes e borradas, azuis e laranja, por cima de tudo. Elas somem na próxima troca de qualidade.

## Para quem / por que importa
Para quem mexe na qualidade. Assusta, porque parece defeito da placa de vídeo.

## O que já se sabe
- Já existia no Release 0.25.0: 6 vezes em 49 trocas. Na 25.22, 4 em 48.
- Não vem do espelho: com ele desligado e fora da vista, ainda aparece (1 em 49).
- A suspeita: a Godot não limpa uma imagem nova na placa de vídeo (medido no espelho: 298 de 600 nasceram com lixo). Ao trocar a qualidade, as imagens do brilho da tela (glow) são refeitas, e uma delas seria lida antes de ser desenhada.

## Menor versão que já dá para testar
- Descobrir qual ajuste da troca causa (o alisamento, a escala 3D ou o ambiente), trocando um de cada vez, umas 100 vezes cada.
- Depois da troca, desligar o brilho por um quadro e ligar de novo, e contar as manchas outra vez.

## Dúvidas
- Pode acontecer também ao abrir o hub? Não foi visto.
