# Animação, efeitos, sensação, som, cenário e desempenho

## Animação e personagens

O corpo do hub é do `components/avatar/` (Fase 24): leia o `avatar_motion.gd` e o `avatar_body.gd` antes de propor qualquer linha daqui.

| Técnica | Na Godot 4.7.2 | Blender / hub |
|---|---|---|
| Skeletal Animation, Retargeting | **Nativo**: `Skeleton3D`; nomes humanoides pelo BoneMap na importação, `RetargetModifier3D` ao vivo | **Hub:** `juntar_animacoes.py` |
| Animation Blending, Blend Spaces, State Machines, Additive Animation | **Nativo**: `AnimationTree` (`BlendSpace1D/2D`, `StateMachine`, `Add2`) | **Hub:** `avatar_motion.gd` |
| Control Rig | **Fora** ao vivo. O rig de controle fica no Blender; exporte só os ossos que deformam | |
| IK (Inverse Kinematics) | **Nativo**: `TwoBoneIK3D` (braço, perna), `FABRIK3D`, `CCDIK3D`, `SplineIK3D`; ou `SkeletonModifier3D` próprio | **Hub:** modificadores próprios |
| Foot IK / Foot Placement | raio até o chão + IK da perna, depois da animação | **Hub:** `avatar_feet.gd`, `avatar_legs.gd` |
| Full-Body IK | **Fora** pronto. Substituto: mover o quadril e resolver cada membro | |
| Motion Matching | **Fora.** Substituto: blend space com a velocidade medida do clipe | |
| Root Motion | **Nativo**: `root_motion_track` | |
| Motion Warping | código: corrigir a posição até o alvo durante o clipe (sentar, pegar a maçaneta) | |
| Procedural Animation, Secondary Motion | `SkeletonModifier3D` próprio; `SpringBoneSimulator3D` para cabelo, capa e cordão | |
| Ragdoll, Physical Animation | **Nativo**: `PhysicalBoneSimulator3D`, com influência parcial | |
| Cloth Simulation | `SpringBoneSimulator3D` ou shader de vento; `SoftBody3D` é caro. Pano parado: `CLOTH` no Blender, aplicado | **Hub:** `banner_wind.gdshader`, `comum.pano` |
| Hair / Groom, Strand Hair | **Fora** em fios. Substituto: cartões com alfa e anisotropia, mais molas | cartões no Blender |
| Facial Animation, Blend Shapes / Morph Targets | **Nativo**: `blend_shapes/*`, animáveis | shape keys, com `export_morph` |
| Eye Shading | córnea separada, lisa, com um ponto de brilho: dá vida barato | |
| Skin Shading | SSS em `skin_mode`, só de perto | |

## Efeitos e física

| Técnica | Na Godot 4.7.2 |
|---|---|
| Particle Systems, GPU Particles, Niagara-style VFX | **Nativo**: `GPUParticles3D` + `ParticleProcessMaterial` ou shader `particles`; subemissores, atratores e colisão |
| Flipbook Textures | `particles_anim_h_frames` no material + velocidade no processo. Um simulado no Blender vira folha de quadros |
| Soft Particles | `proximity_fade_enabled` |
| Smoke / Fire Simulation, Fluid Simulation | **Fora** ao vivo. O `FLUID` do Blender renderiza o flipbook; chama por shader (**Hub:** `campfire_flame.gdshader`) |
| Destruction, Fracture, Debris | quebrar no Blender (`BOOLEAN` com células), exportar os pedaços e trocar o inteiro por `RigidBody3D` |
| Rigid Body Physics, Soft Body, Vehicle Physics | **Nativo** (Jolt): `RigidBody3D`, `SoftBody3D`, `VehicleBody3D` |
| Impact Effects | partícula curta + som + `Decal` + luz de 0,1 s, no mesmo quadro |
| Screen-Space Effects | **Shader** com `hint_screen_texture`, ou **Compositor** |

## Sensação (Game Feel)

Os números estão na skill `game-feel`. O que muda no hub, que é um lugar e não um jogo de ação:
- **Rendem aqui:** Easing Curves, Anticipation, Follow-Through e Squash & Stretch leve em porta, botão, elevador e holograma; Responsive Controls; Input Buffering na interação; Haptics / Rumble (`Input.start_joy_vibration`) ao entrar na porta; Camera Lag / Smoothing só na 3ª pessoa.
- **Só com motivo:** Coyote Time, porque o hub tem pulo, mas não tem plataforma; Animation Canceling, para sair de um gesto andando; Juice, um efeito por ação.
- **Pedem opção de desligar:** Screen Shake, Hit Stop e Camera Look-Ahead mexem na câmera ou no tempo (regra de VR).

## Som

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| Spatial Audio | **Nativo**: `AudioStreamPlayer3D` | `ambient_emitter.gd` |
| Doppler Effect | **Nativo**: `doppler_tracking` no som **e** na câmera | |
| Reverb Zones | **Nativo**: `Area3D` com `reverb_bus_*`, ou efeito no canal | reverb da casa em `player.gd` |
| Occlusion / Obstruction | **Fora** automático. Um raio até a fonte, e o passa-baixa e o volume mudam em ~0,2 s | |
| HRTF, Ambisonics, Convolution Reverb | **Fora**: o addon Steam Audio (lista em `docs/design/addons-2026-10-13.md`) | |
| Procedural Audio | **Nativo**: `AudioStreamGenerator` | voz |
| Adaptive Music | **Nativo**: `AudioStreamInteractive`, `AudioStreamSynchronized` | |
| Dynamic Mixing | canais + `AudioEffectCompressor` com `sidechain` | |
| Footstep Surface Detection | `set_meta("footstep", ...)` no corpo de colisão | `player.gd` |
| Ambient Soundscapes | uma base contínua + sons soltos em tempo sorteado (`AudioStreamRandomizer`) | `category_ambience.gd` |

## Montagem do mundo

| Técnica | No hub |
|---|---|
| Procedural Content Generation (PCG), Road Generation | a biblioteca decide a planta: `city_layout.gd`, `sector_layout.gd` |
| World Partition / Streaming, Open World Streaming | **Fora** pronto; montagem aos poucos e carga em segundo plano |
| Data Layers, Level Instances | `profiles/*.tres` e `PackedScene` / nós por código |
| Landscape Sculpting | por dado (`TerrainSpec`); o Terrain3D já foi avaliado |
| Spline Tools | `Curve3D` / `Path3D`; no Blender, curva com `ARRAY` + `CURVE` |

**Composição**, para conferir em toda captura, antes de pedir mais técnica:
- Silhouette Readability: em miniatura de 200 px, o marco ainda se reconhece?
- Value Hierarchy: em preto e branco, o mais claro (ou de maior contraste) é o destino?
- Leading Lines: rua, fio e luz levam o olho até a porta?
- Composition: há frente, meio e fundo?
- Color Scripting: o bairro tem duas cores dominantes e um acento, vindas do perfil?
- Scale Reference: há porta, banco ou pessoa perto do que é grande?
- Set Dressing, Clutter / Props: agrupados em 3 ou 5, onde alguém os deixaria; a área de andar fica livre.
- Environmental Storytelling: cada canto responde "quem usou isto por último?".

## Desempenho

A régua é o desktop, na Alta; o método está na skill `performance-optimization`.

| Técnica | Na Godot 4.7.2 |
|---|---|
| Frame Budget, GPU Profiling | `tools/medir_desempenho.gd`; o F3 (debug_menu); o Visual Profiler do editor separa os passes |
| Draw Call Batching | instanciamento automático de malha e material iguais; compartilhe o material, e varie por `instance uniform` |
| Overdraw Reduction | `DEBUG_DRAW_OVERDRAW`; encolha o cartão de folha e de partícula até o desenho |
| Shader Caching, PSO Precaching | **Nativo** (cache e ubershader). Um material criado no meio do jogo ainda pode dar tranco: crie na montagem |
| Variable Rate Shading | **Nativo**: `vrs_mode`; útil em VR |
| Memory Streaming | carga em segundo plano + soltar a referência; meça a memória de vídeo |
| Async Compute, Render Graph, Bindless Rendering | internos do motor: nada a ligar |
