# personagens

Escultor dos personagens (ADR-86). Gera `game/src/characters/models/*.glb` e as texturas; não vai no jogo.

```bash
pip install numpy numba scipy scikit-image fast-simplification xatlas pygltflib pillow
python3 tools/personagens/forjar.py          # todos (uns 5 min)
python3 tools/personagens/forjar.py rider    # um só
```

- `sdf.py`: formas básicas, pano e metal.
- `corpo.py`: partes do corpo e da armadura.
- `mao.py`: a mão direita da Ren, com luva sem pontas e pele (ADR-93). Rodado sozinho, imprime as constantes do polegar para `rider_arms_model.gd`.
- `receitas.py`: cada personagem, com os ossos. As medidas são as de `rider_body.gd` e `rider_arms_model.gd`.
- `emblemas.py`: sol, raio, lua, chama, leão, carneiro e rosa.
- `forja.py`: malha → redução → textura → `.glb`.
