# Luz, sombra, reflexo e ray tracing

O hub é gerado por código em Forward+, com dia e noite. Isso decide quase tudo aqui: o que precisa ser assado no editor não serve à cidade.

## Luz rebatida (Global Illumination, GI)

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| Baked GI, Lightmaps, `LightmapGI` | **Nativo**, só assa no editor, com UV2; não aceita `PrimitiveMesh` nem mundo gerado | Só para uma sala fixa salva em cena. UV2: na importação do `.glb` |
| Light Probes, Irradiance Volumes, Spherical Harmonics (SH) Lighting | **Nativo** dentro do `LightmapGI` (`generate_probes_subdiv`, `LightmapProbe`) | Mesmo limite do lightmap |
| Real-time GI, DDGI, Radiance Cache | **Nativo** pelo parente próximo: SDFGI (`sdfgi_enabled`), cascatas de sondas em volta da câmera. Só malhas `GI_MODE_STATIC`; emissivo e objeto que se mexe não entram | **Reprovado** na cidade: +0,4 a 0,7 ms e quase nada visível (`docs/ideias/luz-de-cinema.md`) |
| Voxel GI (VXGI) | **Nativo**, `VoxelGI`. Pode assar no jogo, com a geometria pronta | Candidata para interior fechado, com paredes grossas |
| Screen-Space GI (SSGI) | **Nativo**, SSIL (`ssil_enabled`) | **Reprovado** na cidade: −10% de FPS e a régua igual (`docs/plans/fase-17.md`). Saiu da casa na 23.5 |
| Surfel GI, Lumen-style Hybrid GI | **Fora.** Substituto: sonda interior + luzes de preenchimento | |
| Multi-Bounce Indirect Light | `bounces` no lightmap, `sdfgi_bounce_feedback` | |
| Color Bleeding | Falso e barato: uma `OmniLight3D` fraca, sem sombra, na cor da parede ou do néon | |
| Light Leaking Prevention | Parede com espessura, `interior = true` na sonda, `light_cull_mask` por camada | **Hub:** a casa separa o interior por camada (Fase 23) |

## Céu e ambiente

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| Sky Light, Image-Based Lighting (IBL), HDRI Environment Lighting | **Nativo**, `AMBIENT_SOURCE_SKY` com `Sky` | **Hub:** céu de fotos e Sky3D em `worlds/city/city.gd` |
| Skylight Occlusion, Bent Normals | `bent_normal_enabled` no material (o mapa se assa fora); `ReflectionProbe` interior corta o céu na sala | **Hub:** a sonda da sala em `worlds/home/home.gd` |
| Physical Sun & Sky, Time-of-Day Lighting | **Nativo**, `PhysicalSkyMaterial` ou dado próprio | **Hub:** `DayNight` com `profiles/day_cycle.tres` |

## Fontes de luz

| Técnica | Na Godot 4.7.2 |
|---|---|
| Directional Light, Point / Spot Lights | **Nativo**: `DirectionalLight3D`, `OmniLight3D`, `SpotLight3D` |
| Rect / Area Lights, LTC Area Lights | **Nativo**: `AreaLight3D`, com `area_size` e `area_texture`. Uma só na tela encarece **todos** os objetos: meça. Boa para tela, vitrine e janela |
| Light Functions / Gobos / Cookies | **Nativo**: `light_projector`; exige `shadow_enabled` |
| IES Light Profiles | **Fora.** Substituto: o desenho do facho numa textura no `light_projector` |
| Light Portals | **Fora** (é do Cycles, no Blender). Na sala: `AreaLight3D` ou luz falsa na janela |
| Emissive Lighting | O emissivo brilha com o glow, mas não ilumina o vizinho: ponha uma luz pequena junto |
| Physically Based Light Units (Lux, Lumens, Candela) | **Nativo**, `use_physical_light_units`. Ligar muda todas as luzes do projeto: só em fase própria |
| Kelvin Color Temperature | **Nativo**, `light_temperature`: exige as unidades físicas. Sem elas, use `light_color` (vela alaranjada, dia nublado azulado) |
| Clustered Forward Lighting | **Nativo**, é o próprio Forward+: muitas luzes sem sombra são viáveis; a sombra é a parte cara |
| Deferred Lighting, Tiled Lighting | **Fora**; o Forward+ faz esse papel |
| Many-Light Sampling, ReSTIR, MegaLights-style Stochastic Lighting | **Fora.** Substituto: sombra só nas luzes principais e `distance_fade_enabled` nas demais |

**Direção de luz**, que custa zero e costuma render mais que qualquer técnica:
- Motivated Lighting: toda luz tem uma fonte visível. Practical Lights: a luminária aparece na cena e a luz sai dela.
- Three-Point Lighting: principal, preenchimento e contraluz. Serve para vitrine, retrato do avatar e palco.
- Rim Light: a contraluz que solta o personagem do fundo; uma `SpotLight3D` atrás, ou `rim_enabled` no material.
- Bounce Card / Fill Light: uma luz fraca do lado oposto, com `light_specular = 0`.

## Sombra

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| Shadow Maps, Cascaded Shadow Maps (CSM), Cascade Blending | **Nativo**: `directional_shadow_mode`, `directional_shadow_blend_splits` | **Hub:** distância e tamanho em `GraphicsQuality` |
| PCF Soft Shadows | **Nativo**: qualidade do filtro no projeto, `shadow_blur` por luz | |
| PCSS (Percentage-Closer Soft Shadows) | **Nativo**: `light_angular_distance` (sol), `light_size` (demais) | **Reprovado** no sol: +0,4 ms sem diferença visível (Fase 22) |
| Shadow Bias / Slope Bias | `shadow_bias`, `shadow_normal_bias`. Sombra solta do pé = bias alto; listras = bias baixo | |
| Contact Shadows, Screen-Space Shadows | **Fora** como opção. Substituto: SSAO, ou um `Decal` escuro sob o objeto | |
| Capsule Shadows | **Fora.** Substituto: um `Decal` redondo sob o personagem | |
| Virtual Shadow Maps, Distance Field Shadows | **Fora.** Substituto: cascatas mais curtas e `visibility_range` nos detalhes | |
| Cloud Shadows | **Shader**: ruído que anda, multiplicado no chão; ou `light_energy` do sol variando devagar | |
| Ray-Traced Shadows | ver Ray tracing | |

## Oclusão (Ambient Occlusion, AO)

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| SSAO | **Nativo**: `ssao_radius`, `ssao_intensity`, `ssao_light_affect` | **Hub:** Média e Alta |
| HBAO+, GTAO, Horizon-Based Occlusion | **Fora** como escolha de algoritmo; ajuste o SSAO | |
| Baked AO | **Blender**: `comum.assar_oclusao` grava na cor dos vértices. O melhor custo: aparece também na Leve | **Hub:** todos os modelos |
| Micro-Shadowing | Mapa de AO no material, com `ao_light_affect` | |
| Specular Occlusion | **Nativo**: `rendering/reflections/specular_occlusion/enabled` e bent normals | |
| Distance Field AO, Ray-Traced AO (RTAO) | **Fora.** Substituto: AO assada + SSAO | |

## Reflexo

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| Screen-Space Reflections (SSR) | **Nativo**: `ssr_enabled`. Só reflete o que está na tela | **Hub:** só na Alta; é o efeito mais caro |
| Hi-Z SSR, Stochastic SSR | **Fora** como escolha; `ssr_max_steps`, `ssr_depth_tolerance` e o meio tamanho no projeto | |
| Reflection Probes, Reflection Captures | **Nativo**: `ReflectionProbe` com `UPDATE_ONCE` | **Hub:** uma, na casa. O atlas foi cortado para 8 lugares (~67 MB em vez de ~490): mais sondas pedem conta nova |
| Box-Projected / Parallax-Corrected Cubemaps | **Nativo**: `box_projection = true`, em sala retangular | **Hub:** casa |
| Planar Reflections | `SubViewport` com câmera espelhada: desenha a cena de novo | **Hub:** `worlds/home/home_mirror.gd` |
| Hybrid Reflections | SSR + sonda, que a Godot mistura sozinha. Com RT Fallback: **Fora** | |
| Glossy Reflections, Specular Highlights | `roughness` com variação no mapa; superfície lisa por igual parece plástico | |
| Fresnel | Já vem no PBR; à mão só em shader `unshaded` | **Hub:** mesa holográfica da Estratégia, janela |
| Specular Anti-Aliasing | **Nativo**: `screen_space_roughness_limiter`, ligado por padrão | |
| Ray-Traced Reflections | ver Ray tracing | |

## Ray tracing e path tracing

A 4.7.2 comum tem as peças de baixo nível no `RenderingDevice` (só Vulkan, com placa compatível) e **nenhum efeito pronto**: BVH, TLAS / BLAS (`blas_create`, `tlas_create`), Hardware Ray Tracing (`raytracing_pipeline_create`) e Ray Queries / Inline Ray Tracing (`SUPPORTS_RAY_QUERY`).

- RT Global Illumination (RTGI), RT Reflections, RT Shadows, RT Translucency, RT Caustics e Path Tracing: **Fora**. Fazer um exige também Denoising (SVGF / Temporal Denoiser, NRD-style Denoising), Importance Sampling e Blue Noise Sampling: é um motor, e não uma subetapa.
- O caminho avaliado é o fork da NVIDIA, em `docs/ideias/godot-fork-nvidia.md`: uma ideia crua, que só anda se o dono pedir.
- **O Blender já dá path tracing de graça, no que é parado:** o Cycles calcula luz, oclusão e rebatida, e o resultado assado vai na textura ou na cor dos vértices. Asse a oclusão e a cor; a luz do sol assada contradiz o dia e a noite.
- Blue noise serve também sozinho, como textura, para esconder faixas e pontilhar transições em shader.
