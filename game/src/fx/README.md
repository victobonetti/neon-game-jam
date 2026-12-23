# fx

Efeitos visuais e sonoros: partículas, faíscas, chuva, pós-processamento, câmera.

Legado equivalente: `clima.gd`, `impacto.gd` (sons/faíscas), shaders `chuva`, `velocidade`.

- `low_poly.gd`: malhas procedurais lisas (tubo, caixa chanfrada, painel curvo), material com brilho e a junção de peças do mesmo material (ADR-83).
- `ground_shadow.gd`: sombra de contato com halo na cor da equipe.
- `shield_aura.gd`: aura ciano do escudo.
- `impact_fx.gd`: lascas, faíscas e fumaça em partículas de CPU (ADR-27).
- `render_quality.gd`: resolução do 3D e suavização que se ajustam ao aparelho (ADR-83).
- `puff_cloud.gd` (`PuffCloud`): nuvem de baforadas macias numa só MultiMesh, em fumaça ou fogo somado; usada pela explosão da bazuca e pelo jato do lança-chamas (ADR-59, ADR-60).
- `warp_fx.gd` (`WarpFx`): queda do mapa (pixels ciano e magenta subindo do abismo) e volta à pista (coluna de luz, anel no chão e faíscas) (ADR-62).
