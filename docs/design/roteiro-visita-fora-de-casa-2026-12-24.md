# Roteiro: a primeira visita fora de casa

Data: 2026-12-24 · Para o dono fazer, em cerca de meia hora. Não muda código.

**A pergunta:** o encontro da [Fase 21](../plans/fase-21.md) funciona com cada computador numa rede diferente? Se sim, o [item 9](../ROADMAP.md#9-visitar-amigos-pela-internet) só precisa trocar o caminho e o convite. Se não, descobrimos o motivo antes de planejar.

**O arranjo:** o desktop em casa, com a casa aberta, e o notebook na internet do celular (4G ou 5G). Os dois se enxergam pela Tailscale, uma rede privada só dos seus aparelhos: não é preciso mexer no roteador, e o hub não fica exposto à internet.

**Ainda não testado:** pelo código, o hub aceita qualquer endereço IP válido e a casa escuta em todas as redes da máquina. Falta a prova de verdade, que é esta.

## Antes
1. **Dê o ok para instalar a Tailscale** nos dois. O agente diz a versão e o tamanho antes. O plano pessoal é grátis e pede uma conta (Google, GitHub ou outra).
2. Deixe os dois computadores com a **mesma versão** do hub: versões diferentes não conversam.
3. Separe um fone, para a voz não dar eco.

## Instalar
- **Desktop (Windows):** baixe em https://tailscale.com/download, instale e entre na conta.
- **Notebook (Omarchy):** no terminal, um de cada vez:
  ```
  sudo pacman -S tailscale
  sudo systemctl enable --now tailscaled
  sudo tailscale up
  ```
  O último mostra um link: abra e entre na **mesma conta**.

## A visita
1. No **notebook**, desligue o Wi-Fi de casa e conecte ao celular.
2. No **desktop**, abra o PowerShell e rode `tailscale ip -4`. Aparece um endereço que começa com `100.`. Anote.
3. No **notebook**, rode `tailscale ping <o endereço 100.>`. Tem de responder `pong`. Anote se a linha diz `DERP` (passa por um servidor da Tailscale) ou um endereço direto.
4. No **desktop**, abra o hub: Esc › Encontro › "Abrir a casa para visita". Se o Windows perguntar do firewall, permita. Anote o código de 4 dígitos e a porta (o número depois dos dois-pontos, normalmente `47630`).
5. **Não use o endereço que o hub mostra:** ele é o da rede de casa. No notebook, em Esc › Encontro, digite o endereço `100.` com a porta, por exemplo `100.x.y.z:47630`, e o código.
6. Entre, ande, acene (G) e fale (T). Fique dez minutos.

## O que anotar
| Pergunta | Resposta |
|---|---|
| Conectou? Na primeira tentativa? | |
| O `ping` disse direto ou `DERP`, e quantos ms? | |
| O avatar do outro anda liso ou aos pulos? | |
| A voz chega inteira ou picotada? | |
| Caiu alguma vez em dez minutos? | |

Não anote aqui o endereço, o código nem a conta: o repositório é público. Conte para o agente no chat.

## Se não conectar
- **O `ping` não responde:** os dois estão na mesma conta? A Tailscale está ligada nos dois?
- **O `ping` responde, mas o hub não entra:** é quase sempre o firewall do Windows. Em "Permitir um aplicativo pelo firewall", marque **Privada e Pública** na linha do Godot (ou do Game Hub) e tente de novo. Depois do teste, desmarque a Pública.
- **O hub recusa o endereço:** confira se são só números e pontos, com a porta no fim. Nome de máquina não vale.
- **Nada disso:** pare e conte o que apareceu na tela. Falhar com um motivo conhecido também responde à pergunta.

## Depois
Encerre o encontro e desligue a Tailscale nos dois, se não for usar. Com um amigo de verdade, o caminho é o mesmo: ele instala a Tailscale, e você compartilha com ele só o desktop.
