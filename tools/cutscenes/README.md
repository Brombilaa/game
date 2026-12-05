# Cutscenes no Blender

Scripts que montam as cutscenes 3D da missão 1 (intro na van) no Blender.
Pasta ignorada pelo Godot (`.gdignore`).

- `lib.py`: cena, materiais, câmera, render e importação dos personagens (`assets/3d/personagens`).
- `pose.py`: poses por osso (`sentar`, `ik` para levar a mão a um ponto, `segurar`).
- `van_interior.py`: interior da van operacional (referência em `referencias/`). Quadros: 1 visão geral, 2 banco lateral, 3 Caio no volante, 4 Caio virando.
- `tex/`: texturas geradas (chapa xadrez, trama, madeira, cortiça, tela, rádio).
- `anim/`: Breathing Idle do Mixamo e o Nikolai com skin.

Rodar (Blender 4.2 ou mais novo):

    blender -b -P tools/cutscenes/van_interior.py -- 1

Variáveis: `CUT_SAMPLES` (amostras do Cycles, padrão 40), `CUT_SHOT` (quadro, quando rodar sem `--`), `CUT_DIR` (pasta destes scripts, quando o `__file__` não existir, por exemplo pelo MCP do Blender). Saída em `tools/cutscenes/out/`.
