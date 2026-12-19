# Contribuindo

1. Crie uma branch a partir de `main` (`feature/<nome>`, `fix/<nome>`, `docs/<nome>`).
2. Se o trabalho envolve uma **decisão** (técnica, de design ou de processo), escreva ou atualize o ADR **no mesmo PR** ([ADR-01](../adr/ADR-01-registro-de-decisoes.md)).
3. Abra o PR. O CI exporta o build web para validar.
4. Na revisão, confira:
   - as convenções ([convencoes.md](convencoes.md));
   - ADR citado ou criado, com a seção de requisitos preenchida;
   - README da pasta atualizado, se a responsabilidade mudou.
5. O merge na `main` publica automaticamente no GitHub Pages.

> O fluxo de branches e versionamento ainda não tem ADR próprio. Isso está na lista de pendências em `docs/adr/README.md`.
