# Justa de Neon

Justas de lança em motocicletas num viaduto cyberpunk, sob chuva neon.

> **Fase atual: pré-produção.** O projeto Godot está estruturado e o deploy web está configurado, mas ainda não há gameplay. O protótipo original está em `Legado/`.

## Jogar
- **Navegador:** https://victobonetti.github.io/neon-game-jam/
- **Windows:** [JustaDeNeon.zip](https://victobonetti.github.io/neon-game-jam/desktop/JustaDeNeon.zip). Extraia e abra; depois disso ele se atualiza sozinho ([ADR-126](docs/adr/ADR-126-executavel-que-se-atualiza.md)).

## Estrutura

| Pasta | O que é |
|---|---|
| [`game/`](game/) | Projeto Godot 4.8 definitivo (abra `game/project.godot`) |
| [`docs/`](docs/README.md) | Documentação: ADRs, análise do legado, visão, guias |
| [`Legado/`](Legado/) | Protótipo original v0.5.1, só referência (não editar) |
| [`.github/workflows/`](.github/workflows/) | Build e deploy web automáticos |

## Por onde começar
1. [Mapa de features do legado](docs/legado/mapa-de-features.md): o que o protótipo faz e o que deu certo e errado.
2. [Índice de decisões (ADRs)](docs/adr/README.md): toda decisão do projeto, com análise de requisitos.
3. [Ambiente local](docs/guias/ambiente-local.md): como abrir e rodar.
4. [Deploy web](docs/guias/deploy.md): como o build chega ao GitHub Pages.
5. [Servidor do jogo online](docs/guias/servidor-pvp.md): como pôr duelo, arena e caçada no ar.

## Stack
Godot 4.8 · GDScript tipado · renderer Compatibility (WebGL 2) · Jolt Physics · GitHub Actions + GitHub Pages
