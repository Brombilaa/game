# Créditos do modelo da Dama de Sangue

`dama_sangue.glb` é o modelo do jogo da chefe Dama de Sangue, feito para este projeto no Blender a partir das referências e dos desenhos do Léo.

- Malha: 99.744 triângulos, com UV e texturas bakeadas de 2048 px embutidas (atlas da Dama e textura própria do Roberto).
- Esqueleto: 120 ossos, sem IK nem restrições. São 23 clipes de animação, um por ação aprovada na v10.
- Formas (blend shapes): `grosso` no tentáculo longo e `fechada_<cor>` em cada flor.
- Objetos: `corpo_roberto`, `vinha_central`, `flor_central`, `vinha_<cor>` e `flor_<cor>`.
- O corpo do Roberto parte da base `roberto_cultista`, também feita para o projeto.

Os efeitos das prévias (sangue, ácido, fumaça) usaram texturas do Vefects Free Blood VFX só para visualização. Nenhum arquivo do Vefects está neste repositório, porque a licença deles não permite redistribuição. As texturas livres de efeitos estão em `assets/vfx/kenney/` (Kenney, CC0).

Ainda serão refeitos no Godot: contorno e sombreamento toon, derretimento da gosma, flor escurecendo, fade e os efeitos de partículas.
