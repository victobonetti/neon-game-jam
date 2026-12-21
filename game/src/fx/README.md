# fx

Efeitos visuais e sonoros: partículas, faíscas, chuva, pós-processamento, câmera.

Legado equivalente: `clima.gd`, `impacto.gd` (sons/faíscas), shaders `chuva`, `velocidade`.

- `low_poly.gd`: malhas procedurais facetadas (tubo, caixa, painel curvo) e material chapado do PS1.
- `shield_aura.gd`: aura ciano do escudo.
- `impact_fx.gd`: lascas, faíscas e fumaça em partículas de CPU (ADR-27).
- `psx_post.gd` + `psx_post.gdshader`: redução de cor com pontilhado ordenado (ADR-15, ADR-30).
- `puff_cloud.gd` (`PuffCloud`): nuvem de baforadas macias numa só MultiMesh, em fumaça ou fogo somado; usada pela explosão da bazuca e pelo jato do lança-chamas (ADR-59, ADR-60).
- `warp_fx.gd` (`WarpFx`): queda do mapa (pixels ciano e magenta subindo do abismo) e volta à pista (coluna de luz, anel no chão e faíscas) (ADR-62).
