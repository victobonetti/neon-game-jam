# fx

Efeitos visuais e sonoros: partículas, faíscas, chuva, pós-processamento, câmera.

Legado equivalente: `clima.gd`, `impacto.gd` (sons/faíscas), shaders `chuva`, `velocidade`.

- `low_poly.gd`: malhas procedurais (tubo, caixa, peça torneada, chapa recortada, parafuso, mola), material e a junção de peças numa malha só, com contorno, detalhes que somem de longe e níveis de detalhe (ADR-83, ADR-85).
- `paint.gdshader`: acabamento das motos e armas; `ink.gdshader`: contorno de nanquim (ADR-85).
- `muzzle_flash.gd` (`MuzzleFlash`, `flash.gdshader`): clarão em estrela dos tiros e golpes (ADR-85).
- `ground_shadow.gd`: sombra de contato com halo na cor da equipe.
- `shield_aura.gd`: aura ciano do escudo.
- `impact_fx.gd`: faíscas, centelhas, lascas, sangue, estrela, anel de choque, manchas e fumaça (`sprite.gdshader`) (ADR-27, ADR-85).
- `render_quality.gd`: resolução do 3D e suavização que se ajustam ao aparelho (ADR-83).
- `puff_cloud.gd` (`PuffCloud`): nuvem de baforadas numa só MultiMesh, fumaça ou fogo (`puff.gdshader`, ADR-85); usada pela explosão da bazuca e pelo jato do lança-chamas (ADR-59, ADR-60).
- `warp_fx.gd` (`WarpFx`): queda do mapa (pixels ciano e magenta subindo do abismo) e volta à pista (coluna de luz, anel no chão e faíscas) (ADR-62).
