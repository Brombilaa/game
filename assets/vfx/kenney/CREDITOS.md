# Créditos das texturas de efeitos da Dama de Sangue

Texturas de efeitos (fumaça, faíscas, manchas, brilhos) para a Dama de Sangue. Todas são de Kenney (www.kenney.nl), licença CC0 1.0: uso livre, inclusive comercial, sem crédito obrigatório.
Nenhum arquivo dos pacotes Vefects está aqui: a licença deles proíbe redistribuição e repositórios públicos.

## kenney_particle_pack/

- Origem: Kenney, "Particle Pack" (https://kenney.nl/assets/particle-pack, cópia em https://opengameart.org/content/particle-pack-80-sprites)
- Licença: CC0 1.0 (`LICENSE_kenney_particle_pack.txt`). Crédito opcional: "Kenney (www.kenney.nl)".
- Arquivos: circle_01 a circle_05, dirt_01 a dirt_03, flame_02, flare_01, light_02, magic_03, muzzle_03,
  scorch_01 a scorch_03, spark_03, spark_05, star_08, trace_02, trace_03, trace_05, twirl_02.

| Sprite | Onde aparece |
|---|---|
| circle_01 | gotas, bolhas, respingos (sangue e ácido) |
| circle_02 a circle_05 | ondas de choque, grito (roxa), pulsos da laranja, estalo do chicote |
| dirt_01 a dirt_03 | pedras, lascas e poeira (longo, verde, impactos) |
| scorch_01 a scorch_03 | marcas queimadas, cratera, corrosão do ácido, corte do chicote |
| trace_02/03/05, spark_03/05 | rastros de espinhos (amarela), faíscas do ácido |
| flare_01, light_02, magic_03, star_08, twirl_02, muzzle_03, flame_02 | olho da laranja, brilhos, garganta da cuspida |

## kenney_smoke_atlas/

- Origem: Kenney, "Smoke Particles" (https://opengameart.org/content/smoke-particle-assets)
- Licença: CC0 1.0 (`LICENSE_kenney_smoke_particles.txt`).
- Atlas de quadros montados a partir do pacote original. Cada atlas tem quadros de 256 px em grade:

| Atlas | Pasta original | Quadros | Grade |
|---|---|---|---|
| fumaca_preta.png | Black smoke | 25 | 5×5 |
| nuvem_branca.png | White puff | 25 | 5×5 |
| gas_verde.png | Fart | 9 | 3×3 |
| explosao.png | Explosion | 9 | 3×3 |
| clarao.png | Flash | 9 | 3×3 |

A ordem dos quadros vai da esquerda para a direita, de cima para baixo.

## O que NÃO veio para cá (Vefects)

As prévias usaram quatro texturas do Vefects Free Blood VFX para poças e respingos no chão:
`T_VFX_Splat_Radial_01`, `T_VFX_Splat_Radial_02`, `T_VFX_Splat_Radial_03` e `T_VFX_Splat_Directional_02`.
No jogo elas precisam de um substituto livre. Até lá, `scorch_*` e `dirt_*` (Kenney) servem como manchas no chão.
As pastas Binbun e GODOT-VFX-LIBRARY não foram usadas nas prévias, por isso não foram copiadas.
