---
name: tecnicas-visuais
description: >
  Catálogo de técnicas gráficas e de sensação do Game Hub, com o caminho de cada uma na
  Godot 4.7.2 e no Blender. Use ao planejar ou implementar: luz, sombra, reflexo, GI ou
  ray tracing; material, textura, modelo 3D, LOD ou vegetação; céu, névoa, clima, água,
  câmera, pós-processamento ou anti-aliasing; animação de corpo, partículas, som ou
  montagem de cenário. Use também quando o dono citar uma técnica pelo nome (Lumen,
  Nanite, SSR, POM, DLSS...) ou pedir mais "uau".
---

# Técnicas visuais: Godot + Blender

O catálogo responde a três perguntas sobre uma técnica: a Godot 4.7.2 tem? Que parte é do Blender? O hub já usa ou já reprovou? É um cardápio: a cena pede uma ou duas técnicas, escolhidas pelo que se vê.

## Passos

1. **Diga o que falta na imagem**, olhando uma captura: "a sala não tem contraste", "a pedra parece plástico". Pronto quando a frase descreve algo visível, sem nome de técnica.
2. **Abra só o catálogo do assunto** e escolha a candidata mais barata que resolve a frase:

   | Assunto | Arquivo |
   |---|---|
   | Luz, GI, sombra, oclusão, reflexo, ray tracing | [luz.md](references/luz.md) |
   | Material, textura, geometria, LOD, vegetação, **Blender** | [forma-e-material.md](references/forma-e-material.md) |
   | Céu, névoa, clima, água, câmera, pós, anti-aliasing | [ar-agua-e-camera.md](references/ar-agua-e-camera.md) |
   | Animação, partículas, física, sensação, som, cenário, desempenho | [vida-e-mundo.md](references/vida-e-mundo.md) |

3. **Confira o passado do hub:** `git grep -niE "<técnica>" -- docs autoload components worlds player`. Uma técnica reprovada com medida só volta com um motivo novo (outra cena, outra versão da Godot), dito ao dono.
4. **Divida Godot e Blender** pela tabela abaixo.
5. **Prove sozinha:** a mesma vista antes e depois, com só essa técnica mudada, nas horas que ela toca (13h, 17h30, 22h), e a medida de `tools/medir_desempenho.gd` na Alta. Pronto quando a diferença se vê na folha de capturas **e** o custo tem número. Se não se vê, a técnica sai, mesmo barata.
6. **Encaixe no hub:** a trava de qualidade entra em `autoload/graphics_quality.gd`, com as três qualidades decididas; valor que muda por bairro, casa ou hora é dado em `profiles/`.

Um pedido só de conversa para no passo 4, com a recomendação.

## Quem faz o quê

| Blender (`tools/blender/`) | Godot |
|---|---|
| a forma, a silhueta, o chanfro, as normais | posição, quantidade e o que depende de dados |
| UV, cor dos vértices, texturas assadas (AO, relevo, cor) | textura PBR repetida, shader, molhado, neve, vento |
| esqueleto, clipes, shape keys | mistura dos clipes, IK, molas |
| a foto de um detalhe caro (raminho, folhas) | luz, sombra, névoa, chama, partícula, impostora |

As regras de licença, orçamento e exportação dos modelos estão em [docs/FLUXO.md](../../../docs/FLUXO.md#assets-addons-e-modelos); as peças prontas e os comandos, em [tools/blender/README.md](../../../tools/blender/README.md).

## As marcas dos catálogos

- **Nativo:** propriedade ou nó da Godot. Subetapa pequena ou média.
- **Shader:** um `.gdshader` nosso.
- **Compositor:** um `CompositorEffect` com shader de computação. Subetapa grande, com spike antes.
- **Fora:** a Godot 4.7.2 comum não tem; a linha dá o substituto. Termo de outro motor (Lumen, Nanite, Niagara) é pedido de um *resultado*: entregue o resultado pelo substituto e diga isso ao dono.
- **Hub:** já em uso, com o lugar. **Reprovado:** medido e descartado, com a fonte.

A marca vale para a 4.7.2. Nome exato, padrão e limites de uma propriedade: a documentação da versão, em `https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/doc/classes/<Classe>.xml`. Numa Godot mais nova, reconfira os "Fora" antes de repetir.

As skills `godot-3d-essentials`, `godot-shaders`, `godot-animation`, `godot-audio`, `game-feel` e `performance-optimization` explicam **como** escrever cada peça; esta diz **qual** escolher.
