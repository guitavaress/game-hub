# Material, geometria, vegetação e Blender

## Receita de modelo no Blender

Um script refazível em `tools/blender/gerar_<nome>.py`, com as peças de `comum.py` (leia os `def` antes de escrever uma nova). O Blender é o 5.2 LTS, sem janela.

1. **Silhueta primeiro.** Bloco nas medidas reais (1 unidade = 1 m), conferido por prévia de contorno. Pronto quando o objeto se reconhece só pela sombra.
2. **Quinas:** modificador `BEVEL` (Bevel / Chamfer Edges) de 2 a 15 mm, 2 segmentos. Quina viva não pega brilho e denuncia o 3D.
3. **Normais:** `shade_smooth_by_angle` (o papel dos Smoothing Groups) e depois `WEIGHTED_NORMAL` (Weighted Normals), para a face grande ficar plana.
4. **Irregularidade:** giro, tamanho e tom diferentes por peça, com semente fixa.
5. **UV em metros**, com o veio ao longo da peça, para a textura do projeto servir.
6. **Assar** (`bpy.ops.object.bake`): `AO` na cor dos vértices; `NORMAL`, `ROUGHNESS`, `DIFFUSE` e `EMIT` em textura só quando a textura repetida não resolve. O desgaste e a sujeira são nós procedurais: assam como cor.
7. **Juntar por material**, nome da malha = nome do material, e exportar por `comum.exportar` (ou `exportar_com_alfa`, com transparência).
8. **Na Godot:** importar, ligar o material no código e conferir de perto (1,7 m de altura) e de longe. Pronto quando a captura **na Godot** está boa; a prévia do Eevee não prova nada.

O glTF leva malha, UV, cor de vértice, esqueleto, clipes e shape keys. Nós procedurais do Blender não passam: ou se assam, ou viram `.gdshader`.

## Material

| Técnica | Godot 4.7.2 | Blender | Hub |
|---|---|---|---|
| PBR, Metallic / Roughness Workflow, GGX / Microfacet BRDF | **Nativo**: `StandardMaterial3D`, `ORMMaterial3D` | Principled BSDF | texturas em `assets/ambientcg/` e `polyhaven/` |
| Albedo / Base Color | sem luz pintada; nem preto puro nem branco puro | bake `DIFFUSE`, só a cor | |
| Normal Maps | `normal_enabled` (formato OpenGL, Y+) | bake `NORMAL`, do modelo denso no leve | sim |
| Roughness Maps | é o mapa que mais tira o ar de plástico | bake `ROUGHNESS` | sim |
| Detail Normal Maps, Detail Textures | `detail_enabled`, `detail_normal`, `detail_mask` | | |
| Height Maps, Parallax Occlusion Mapping (POM) | `heightmap_enabled` + `heightmap_deep_parallax`. Caro, sem silhueta, e **não funciona com triplanar** | bake por emissão da altura | candidata: calçada vista de perto |
| Displacement, Micro-Displacement | **Shader**, no `vertex()`, em malha já dividida | `DISPLACE` aplicado antes de exportar: o caminho normal | terreno |
| Tessellation | **Fora.** Substituto: dividir a malha no Blender e LOD | `SUBSURF` | |
| Triplanar Mapping | `uv1_triplanar`, `uv1_world_triplanar`: 3 leituras por textura | dispensa UV | |
| Layered Materials, Material Blending | **Shader**, com máscara; ou `next_pass` | máscara na cor do vértice | `terrain.gdshader` |
| Vertex Color Blending | `vertex_color_use_as_albedo`, ou `COLOR` no shader | `comum.pintar` | sim (`VERTEX_GAIN`) |
| Height-Based Blending | **Shader**: a altura das duas texturas decide quem fica por cima | | |
| Clear Coat | `clearcoat_enabled`: verniz, carro, gelo | | gelo da trilha |
| Anisotropy | `anisotropy_enabled` + tangentes: metal escovado, cabelo | exportar com tangentes | |
| Sheen | **Fora.** Substituto: `rim_enabled` com `rim_tint`, em veludo e tecido | | |
| Thin-Film Iridescence | **Shader**: cor pelo ângulo do olhar | | |
| Subsurface Scattering (SSS), Screen-Space Subsurface Scattering | `subsurf_scatter_enabled`, com `skin_mode` para pele | | |
| Translucency, Transmission | `backlight_enabled` (fino), `subsurf_scatter_transmittance_enabled` (grosso) | | |
| Two-Sided Foliage Shading | `cull_disabled` + `BACKLIGHT` | | `tree_model.gdshader` |
| Multi-Scatter Energy Compensation | interno do motor: nada a ligar | | |
| Texture Atlases, Trim Sheets | UV apontando para a faixa; menos materiais, menos desenhos | UV por faixa, no script | |
| Tileable Textures | a base do projeto, em escala de metros | | sim |
| Texture Bombing / Anti-Tiling, Stochastic Texturing | **Shader**: misturar duas escalas é o mais barato; o estocástico custa 3 leituras | | |
| Decals, Deferred Decals | **Nativo**: `Decal`. O motor não é deferred, mas o resultado é o mesmo | | poças, luz do poste |
| Mesh Decals | plano a ~2 mm da parede, alfa e `render_priority` | peça própria no `.glb` | |
| Wear & Tear / Edge Wear, Curvature Maps | o Blender não tem bake de curvatura: use Pointiness (nó Geometry) ou o nó Bevel, assados por `EMIT` | sim | madeira do `comum.py` |
| Weathering, Grime / Dirt Masks | AO assada × ruído na cor do vértice; `Decal` para mancha solta | sim | |
| Wetness / Rain Puddles | menos `roughness`, albedo mais escuro, poça em `Decal` | | sim (19.5) |
| Snow Accumulation | **Shader**: `dot(normal, cima)` + ruído | `comum.manta_de_neve` para o volume | `snow_cover.gdshader` |
| Moss / Age Layers | a mesma conta da neve, com outra cor e máscara | | |
| Procedural Materials | **Shader** | nós, assados | `building_facade.gdshader` |

## Geometria e detalhe

| Técnica | Godot 4.7.2 | Observação |
|---|---|---|
| Level of Detail (LOD), Mesh Simplification | **Nativo**: gerado na importação; `lod_bias`, `mesh_lod_threshold` | Desligue em folhas de cartão (abre buracos). `DECIMATE` no Blender para LOD à mão |
| HLOD (Hierarchical LOD) | `visibility_parent` + `visibility_range_*` | um bloco simples no lugar de vários prédios |
| Virtual Geometry (Nanite-style), Meshlets / Cluster Culling | **Fora.** Substituto: relevo assado num modelo leve + LOD + impostora | |
| GPU-Driven Rendering, Indirect Draw | **Fora** como opção geral. `MultiMesh` aceita buffer indireto pelo `RenderingServer` | só com gargalo medido |
| Instancing, Hierarchical Instanced Meshes | **Nativo**: `MultiMesh`. Recorte por célula é à mão: um `MultiMesh` some ou aparece inteiro | **Hub:** `tree_model.gd` faz por células |
| Impostors, Octahedral Impostors, Billboards | **Shader** + `tools/make_tree_impostor.gd` (8 vistas em volta). Octaédrica só se for vista de cima | **Hub:** árvores |
| Silhouette Detail | gaste os triângulos no contorno, não no meio da face | |
| Kitbashing, Modular Assets | peças soltas no `.glb`, montadas por código | **Hub:** `lookout/deck.glb` |
| Frustum Culling | automático; shader que desloca vértice pede `extra_cull_margin` | |
| Occlusion Culling, Hi-Z Occlusion | **Nativo** por CPU: `OccluderInstance3D` | **Hub:** ligado só dentro de casa. Em lugar aberto rende pouco |
| Distance Culling | `visibility_range_end` + margem | **Hub:** adereços da trilha |
| Mipmapping | ligar na importação de toda textura 3D; filtro anisotrópico no chão | |
| Streaming | `ResourceLoader.load_threaded_request` | |
| Texture Streaming, Virtual Texturing, Runtime Virtual Texturing | **Fora.** Substituto: tamanho certo na importação e compressão de VRAM | a memória de textura já reprovou uma vez (Fase 8) |

## Vegetação e natureza

| Técnica | Caminho | Hub |
|---|---|---|
| Foliage Wind Animation, Vertex Wind | **Shader** no `vertex()`, com fase pela posição no mundo | `tree_model.gdshader` |
| Pivot Painter | o Blender grava o pivô e a fase do galho em cor ou UV2; o shader gira em volta dele | |
| Grass Instancing, Ground Cover | `MultiMesh` por célula, sem sombra, sumindo a 30–50 m; cor da raiz igual à do chão | |
| Grass Interaction | a posição do jogador num uniforme global, e a grama se afasta | |
| Tree Impostors | o atlas é refeito a cada mudança no `.glb` | sim |
| Foliage Translucency, Leaf Backlighting | `BACKLIGHT`; normais da copa apontando para fora do centro | sim |
| Alpha-to-Coverage | `alpha_antialiasing_mode`: precisa de MSAA, que no hub só existe na Alta | |
| Dithered LOD Transition | `VISIBILITY_RANGE_FADE_SELF`, ou pontilhado no shader | |
| Procedural Scattering, Biome Rules, Rocks & Debris Scattering | densidade, inclinação e altura são dado no `BiomeSpec` / `ScatterSpec` | `biome_scatter.gd` |
| Terrain Blending, Landscape Layers | mistura por inclinação e altura; para a pedra "nascer" do chão, a base dela recebe a cor do terreno | `terrain.gdshader` |
