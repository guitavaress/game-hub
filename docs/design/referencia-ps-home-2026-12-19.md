# Referência: o trailer "Welcome Home!" e as decisões de 2026-12-19

> **Arquivo:** `docs/design/referencia-ps-home-2026-12-19.md`
> **Data:** 2026-12-19
> **Escopo:** registro de planejamento. Nenhum código muda. As decisões viraram os itens 11 e 12, o bloco "Pronto para VR" e três itens do Horizonte na [ROADMAP](../ROADMAP.md).

## O vídeo

"Welcome Home!", do canal oficial PlayStation no YouTube (`5ao2QnYQ47w`), publicado em 2009-05-26, com 1min42. É o trailer de lançamento do PlayStation Home. O vídeo foi lido pelas miniaturas de pré-visualização do YouTube, um quadro por segundo. As folhas ficaram fora do repositório, porque mostram marcas e capas de jogos.

O que ele mostra, em ordem:
1. **Gente de verdade andando** (0 a 25 s): closes dos pés, do passo e do peso do corpo, num corredor, numa rua e numa sala. Cada pessoa vira o seu avatar no Home, andando do mesmo jeito. **A tese é "o avatar anda como você".**
2. **O espaço pessoal:** um apartamento com sacada para o mar e uma cobertura com vista. O avatar se vê num porta-retrato e no retrovisor de um carro.
3. **A praça e o shopping:** a loja de roupas, gente reunida ("hang with friends"), o avatar se vestindo na vitrine.
4. **Minijogos:** boliche, pôquer, corrida e um jogo de avião.
5. **Espaços de jogo:** cenários temáticos de jogos, com os avatares dentro ("expand your game").
6. **"Create":** uma grade de roupas para vestir o avatar, que troca na hora.
7. **O fechamento:** play, meet, share, customize, compete, watch (um telão com vídeo), connect, plan (eventos), explore, experience; balões de fala e uma dança em grupo.

## O que o hub tem hoje, para comparar

- **O corpo** (`components/avatar/avatar_body.gd`): um modelo low-poly da Quaternius, com 4 animações (Idle, Walk, Run e Jump) e as cores por parte do `AvatarSpec`. O passo é casado com a velocidade (Fase 20).
- **O balanço da câmera** (`player/camera_feel.gd`): uma onda sintética, vertical e lateral, que a opção "Balanço da câmera" desliga.
- **O que já é do trailer:** a casa com vista, o espelho, o provador de cores, os bairros como espaços de jogo e o encontro com voz (Fase 21).

## O que o dono pediu

- Uma sensação de jogo de VR, para que a passagem a um jogo de VR de verdade seja tranquila. O dono não tem headset; isso é para o futuro.
- Animações extremamente realistas em todos os sentidos, com peso e balanço da câmera.
- No futuro, avatares com uma gama gigantesca de personalização, como no VRChat.

## As decisões (o dono aceitou as 11 recomendações)

1. **A VR alvo** é a de PC: o hub num headset ligado ao PC, pelo OpenXR que a Godot já traz (SteamVR ou o Quest pelo cabo ou pelo Air Link). O Quest sozinho fica de fora, porque pediria outro renderizador e cortaria a luz de cinema e os biomas.
2. **A VR agora é uma regra, e não uma fase:** o código novo segue o "Pronto para VR" (em [INVARIANTES](../INVARIANTES.md#pronto-para-vr)). A VR de verdade vai para o Horizonte e começa por um spike, quando houver headset.
3. **O balanço da câmera vem do corpo:** na tela, a câmera segue o osso da cabeça, estabilizada. Na VR, nenhum balanço artificial, porque dá enjoo; o realismo fica no corpo que se vê. A opção do menu continua.
4. **O realismo do movimento vem primeiro**, com o corpo de hoje, a Universal Animation Library 1 e 2 (Quaternius, CC0) e o IK nativo da Godot 4.6+ (`TwoBoneIK3D` e o "olhar para"). O *motion matching* (addon MIT, versão 0.2, instável) fica só como leitura. O corpo realista fica para a fase de avatares.
5. **A personalização tem dois caminhos:** um editor grande dentro do hub e a importação do seu próprio avatar em **VRM**. O VRM vira o formato do corpo do hub, inclusive do padrão. Peça candidata: o godot-vrm (MIT), atualizado para a Godot 4.7 em julho de 2026.
6. **Do trailer, entram:** os gestos e a dança (na fase do movimento) e o armário de roupas (na fase de avatares). Os minijogos, o telão e os eventos vão para o Horizonte. Os espaços temáticos já existem, nos bairros e biomas. Os balões de fala ficam de fora, porque a voz já existe.
7. **Pela rede vai só a "receita"** do avatar do editor, campo a campo, como as cores hoje. O VRM importado aparece só para você e no seu espelho. Mandar o VRM pela rede vai para o Horizonte: pede uma exceção escrita na invariante de rede, limites e a licença conferida.
8. **A ordem:** a Fase 23 (a janela de verdade), depois o corpo com peso (item 11), depois os avatares (item 12), e só então os itens 6, 7 e 9. O movimento vem antes do item 6 porque o amigo andando usa o mesmo corpo.
9. **O corpo padrão do futuro é semi-realista**, como as pessoas do trailer, feito com o MPFB/MakeHuman no Blender. O que ele exporta é CC0; o plugin é GPL e fica só na máquina de quem desenvolve. Quem quiser anime importa um VRM. A fase começa por uma amostra aprovada pelo dono.
10. **"Pronto para VR" vale para o código novo.** O que já existe e não serve na VR vira uma lista de dívida, dentro do item "VR de verdade" do Horizonte.
11. **O movimento fica pronto com vídeos.** Cada situação ganha um vídeo curto do Movie Maker da Godot (determinístico e sem janela), comparado com a abertura do trailer. A bateria confere que o pé não escorrega nem afunda no degrau.

## Fontes

- [Inverse kinematics returns to Godot 4.6](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- [Universal Animation Library](https://quaternius.itch.io/universal-animation-library) e [Universal Animation Library 2](https://quaternius.itch.io/universal-animation-library-2) (Quaternius, CC0)
- [godot-vrm](https://github.com/V-Sekai/godot-vrm) e o [espelho com os commits da 4.7](https://codeberg.org/terrehbyte/godot-vrm)
- [Godot Motion Matching](https://godotengine.org/asset-library/asset/3822)
- [A licença do MakeHuman](https://static.makehumancommunity.org/about/license.html) e o [MPFB](https://extensions.blender.org/add-ons/mpfb/)

Os números e a vida de cada projeto foram lidos em 2026-12-19. A fase que usar cada peça confere de novo: a licença, os commits de código por ano e se ela roda na Godot 4.7.2 oficial.
