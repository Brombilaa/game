# Créditos dos assets de terceiros (props 3D)

Todos os assets desta pasta são **CC0 1.0** (domínio público): uso comercial e modificação liberados, crédito não é
obrigatório, mas fica registrado aqui. Licença do Poly Haven conferida em https://polyhaven.com/license
(28/11/2026): "all assets are CC0". Antes de adicionar qualquer asset novo, conferir a licença na página dele e
registrar aqui (fonte, autor, link). Nada de CC-BY, "uso pessoal" ou licença de loja sem decisão do Léo.

Conversão feita por nós: glTF 1k do Poly Haven -> GLB com texturas reduzidas a 512 px (`gltf-transform resize` + `prune`), para
combinar com o visual "PC antigo". Geometria sem alteração.

## Poly Haven (polyhaven.com)

| Arquivo | Nome | Autor | Página |
|---|---|---|---|
| `polyhaven/Barrel_01.glb` | Barrel_01 | Jorge Camacho | https://polyhaven.com/a/Barrel_01 |
| `polyhaven/cardboard_box_01.glb` | Cardboard Box 01 | Rahul Chaudhary | https://polyhaven.com/a/cardboard_box_01 |
| `polyhaven/metal_trash_can.glb` | Metal Trash Can | GurJas Studios | https://polyhaven.com/a/metal_trash_can |
| `polyhaven/wooden_crate_01.glb` | Wooden Crate 01 | James Ray Cock | https://polyhaven.com/a/wooden_crate_01 |
| `polyhaven/wooden_crate_02.glb` | Wooden Crate 02 | James Ray Cock, Jurita Burger | https://polyhaven.com/a/wooden_crate_02 |
| `polyhaven/metal_office_desk.glb` | Metal Office Desk | Ulan Cabanilla | https://polyhaven.com/a/metal_office_desk |
| `polyhaven/painted_wooden_chair_02.glb` | Painted Wooden Chair 02 | Kirill Sannikov | https://polyhaven.com/a/painted_wooden_chair_02 |
| `polyhaven/painted_wooden_table.glb` | Painted Wooden Table | Kirill Sannikov | https://polyhaven.com/a/painted_wooden_table |
| `polyhaven/Lantern_01.glb` | Lantern 01 | Rajil Jose Macatangay | https://polyhaven.com/a/Lantern_01 |
| `polyhaven/wall_clock.glb` | Wall Clock | PierreB3D | https://polyhaven.com/a/wall_clock |

## Texturas (Poly Haven, CC0)

| Textura | Autor | Página | Onde |
|---|---|---|---|
| Dark Wooden Planks (512 px) | Amal Kumar | https://polyhaven.com/a/dark_wooden_planks | piso de madeira da delegacia (17h e 21h) e da biblioteca, pintado dentro do glb do cenário |

## Quaternius (quaternius.com), CC0

Pacote Fantasy Props MegaKit (versão Standard, License_Standard.txt: CC0 1.0). Autor: Quaternius.

| Arquivo | Nome | Pacote |
|---|---|---|
| `quaternius/Bench.glb` | Bench | Fantasy Props MegaKit, https://quaternius.itch.io/fantasy-props-megakit |

## Onde os props são usados

Props soltos: lista por cenário em `assets/3d/missao1/<id>.props.json` (`Cenario3D._props_extras`).
Cadeiras e mesas (`painted_wooden_chair_02`, `metal_office_desk`, `painted_wooden_table`): trocam os móveis de caixas do protótipo na delegacia, biblioteca e necrotério. O campo `modelos` do json do cenário (gerado pelo exportador, `tools/cenarios3d/missao1/README.md`) diz onde ficam; `Cenario3D._modelos` coloca, escala e esquenta o tom.
Lampiões (`Lantern_01`) e relógio de parede (`wall_clock`): trocam o lampião e o relógio de caixas da delegacia e o relógio do necrotério, pelo mesmo mecanismo (`modelos`).
Bancos (`quaternius/Bench`): trocam os bancos de caixas da delegacia, do necrotério e da rua; em banco comprido o modelo se repete lado a lado (`unidades`).

## Armas (Quaternius, CC0)

Pacote 50 Lowpoly Guns (License.txt: CC0). Autor: Quaternius, https://quaternius.itch.io/50-lowpoly-guns. Escolhidas pelo Léo (opção B): `armas/pistola_quaternius.glb` (Pistol_1) e `armas/escopeta_quaternius.glb` (Shotgun_3), escaladas e orientadas (cano em +Z, origem na empunhadura) para encaixar na mão do Fernando (`agente3d.gd`). As armas antigas (`pistola.glb`, `escopeta.glb`) ficam no repositório como reserva.

## Espada do Miguel (arte própria)

`armas/espada.glb` é a espada ritual (lâmina ondulada com runas, guarda em lua com gema, cordão vinho no cabo), escolhida pelo Léo em 29/11 entre 3 opções. Modelada e texturizada por script no Blender 4.2 (`tools/armas/espadas.py`, opção `ritual`; `tools/armas/render.py` faz as prévias). Não usa assets de terceiros.
