# Céu, clima, água, câmera e pós-processamento

## Céu e atmosfera

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| Physical Sky Atmosphere, Rayleigh Scattering, Mie Scattering | **Nativo**: `PhysicalSkyMaterial` | Sky3D faz esse papel, só pelo `DayNight` |
| Sky Dome, Star Field / Night Sky, Moonlight | shader do tipo `sky` | `sky_blend.gdshader`, `tools/gerar_estrelas.gd` |
| Aerial Perspective | **Nativo**: `fog_aerial_perspective` (o longe pega a cor do céu) | |
| Height Fog, Exponential Height Fog | **Nativo**: `fog_height`, `fog_height_density` | `biome_atmosphere.gd` |
| Volumetric Fog, Froxel Fog | **Nativo**: `volumetric_fog_enabled` + `FogVolume` | Local sim (Terror, sala). **Reprovado** espalhado no ar: o dia fica leitoso e o horizonte mostra retângulos |
| God Rays / Light Shafts, Crepuscular Rays | névoa volumétrica fina + luz com sombra, num `FogVolume`; ou cone de malha com shader aditivo, que vale também na Leve. No céu aberto, raios de tela são **Compositor** | |
| Volumetric Clouds | **Shader** de céu com passos: caro. As nuvens 2D do Sky3D bastam | |
| Cloud Shadows | ver luz.md | |
| Weather System, Rain / Snow Particles | `GPUParticles3D`; `GPUParticlesCollisionHeightField3D` faz a chuva parar no telhado (não entende lugar coberto por baixo) | `weather_director.gd`, `district_weather.gd` |
| Wind System | um uniforme global de vento, lido por folha, bandeira, chuva e fumaça: tudo combina | cada shader tem o seu: candidata |
| Dust / Haze | poucas partículas grandes e suaves perto da luz | |
| Heat Shimmer | **Shader**: distorce `hint_screen_texture` num plano pequeno | candidata: fogueira |

## Água

A cidade não tem água aberta. Um lago começa simples: plano dividido, duas normais rolando, cor pela profundidade e espuma na margem.

| Técnica | Caminho |
|---|---|
| Gerstner Waves | **Shader** no `vertex()`: a soma de 3 ou 4 ondas basta para lago e mar calmo |
| FFT Ocean | **Compositor** (computação). Só para mar aberto. O modificador `OCEAN` do Blender assa um deslocamento repetível, que é mais simples |
| Depth-Based Water Color, Foam, Shoreline Waves | **Shader** com `hint_depth_texture`: pouca diferença de profundidade = margem |
| Refraction | `refraction_enabled` ou `hint_screen_texture`; objeto transparente não aparece dentro |
| Water Reflections | SSR + `ReflectionProbe`; espelho d'água parado pode usar `SubViewport` |
| Flow Maps | **Shader**; a direção vai pintada na cor do vértice, no Blender |
| Water Caustics | textura animada em `light_projector` ou `Decal` emissivo |
| Underwater Fog | `Environment` próprio na câmera, com a tela escurecida na troca |
| Ripples | `DrawableTexture2D`, ou anéis em `Decal`; na chuva, normal animada na poça |
| Wet Surfaces | ver Wetness em forma-e-material.md |

## Pós-processamento e câmera

A ordem interna da Godot: desfoque → exposição automática → glow → tonemap → ajustes (LUT). As camadas nossas (`components/camera_finish/`) vêm depois.

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| HDR Rendering | **Nativo** no 3D | sim |
| Tone Mapping, ACES, Filmic Tone Curve, AgX | **Nativo**: `tonemap_mode` | AgX |
| Color Grading, LUTs | **Nativo**: `adjustment_color_correction` (`Texture3D`) | `tools/gerar_lut.gd` |
| Auto-Exposure / Eye Adaptation | **Nativo**: `CameraAttributes`; a escala por hora é dado | sim (Fase 22) |
| EV100 Exposure, Physical Camera (Aperture, Shutter, ISO), Focal Length / Sensor Size | **Nativo**: `CameraAttributesPhysical`. Faz sentido junto com as unidades físicas | |
| Local Exposure | **Fora** (seria Compositor). Substituto: luz de preenchimento | |
| Bloom | **Nativo**: glow por níveis. Largo à noite e contido de dia: largo o dia inteiro lava o meio-dia | `glow_spread` no `DayMoment` |
| Lens Flare, Anamorphic Flare | **Fora**: addon (pede permissão) ou **Compositor**. Barato: cartão aditivo na lâmpada | |
| Depth of Field (DoF), Bokeh | **Nativo**: `dof_blur_*`. Em foto, menu e retrato; andando, atrapalha | |
| Motion Blur, Per-Object Motion Blur | **Fora**: **Compositor** com os vetores de movimento. Contra a regra de VR se não puder ser desligado | |
| Chromatic Aberration, Vignette, Film Grain, Lens Distortion | **Shader** de tela, em dose que só se nota ao desligar | os três primeiros em `camera_finish.gdshader` (franja 0,003) |
| Sharpening | `fsr_sharpness` com FSR; ou **Shader** | |
| White Balance | no LUT | |
| Camera Shake, Cine Camera | só com o jogador no comando; camada que se desliga | |

As regras de câmera do [INVARIANTES](../../../../docs/INVARIANTES.md) ("Pronto para VR") valem para toda linha acima que mexe em câmera.

## Anti-aliasing e ampliação

| Técnica | Na Godot 4.7.2 | No hub |
|---|---|---|
| MSAA, SMAA, FXAA | **Nativo** | 2x + SMAA na Alta, SMAA na Média, FXAA na Leve |
| TAA (Temporal Anti-Aliasing), Temporal Reprojection, Jitter, Motion Vectors | **Nativo**: `use_taa`. A documentação avisa que partículas e corpos com esqueleto deixam rastro | pesa contra: chuva, avatares |
| FSR | **Nativo**: FSR 1 e FSR 2.2 (`SCALING_3D_MODE_FSR2`, temporal; a 1.0 vale como TAA) | FSR 1 a 50% na Leve |
| Dynamic Resolution | `scaling_3d_scale` ajustado por código, conforme o tempo do quadro | |
| DLSS, Frame Generation | **Fora**: só no fork da NVIDIA | |
| TSR (Temporal Super Resolution), XeSS | **Fora.** Substituto: FSR 2.2 | |
