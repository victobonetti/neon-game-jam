# Plano de implementação

> **Status:** aprovado (2026-12-19). Marco atual: **M1 em andamento** (spike de inclinação e protótipo de pilotagem em primeira pessoa publicados; aguardando playtest em celular real).
> **Princípio:** validar **diversão e clareza** com protótipos cinza antes de produzir arte. Cada marco termina com um build publicado no GitHub Pages e um playtest, **inclusive no celular**.
> Decisões citadas como "ADR a escrever" são tomadas **no início** do marco, antes do código (ADR-01).

## Visão geral

| Marco | Objetivo | Pergunta que responde |
|---|---|---|
| **M0** | Fundação técnica | Temos as decisões e a infraestrutura para começar a codar? |
| **M1** | Pilotagem no anel (protótipo cinza) | Pilotar no anel é gostoso no celular e no desktop? |
| **M2** | Justa 1v1 (protótipo cinza) | Ataque × escudo × linha é claro e divertido? |
| **M3** | Coliseu com até 4 rivais | A batalha contínua com vários oponentes funciona e roda na web? |
| **M4** | Fatia visual PS1 (paralelo a M2 e M3) | O estilo parece PS1 e é fiel aos esboços? |
| **M5** | Vertical slice | O loop completo (campanha curta) se sustenta? |

```
M0 ──► M1 ──► M2 ──► M3 ──► M5
              └──── M4 ─────┘   (arte em paralelo)
```

---

## M0 — Fundação técnica ✅

**Decisões (ADRs a escrever):**

| ADR | Tema | Recomendação |
|---|---|---|
| ADR-21 | **Modelo de pilotagem** | **Cinemático em coordenadas do anel:** a moto vive em `(s, x)`, com `s` = distância ao longo do anel e `x` = posição lateral (e altura, na parede inclinada), mais a velocidade escalar e o sentido. Simples, determinístico, fácil de testar e perfeito para um anel. O Jolt fica só para quedas e ragdoll (ADR-05). A parede inclinada converte altura em velocidade ao descer |
| ADR-22 | **Câmera** | Terceira pessoa. **Substituído pelo ADR-24: somente primeira pessoa** |
| ADR-10 | **Testes** (hoje *Proposto*) | Aceitar com um **runner próprio mínimo** (`extends SceneTree`, como o legado, que já funciona no 4.8). Sem dependência externa; reavaliar GUT/gdUnit4 se crescer |
| ADR-23 | **Fluxo de trabalho** | Um marco = uma ou mais branches com PR; merge na `main` publica e vira build de playtest. Notas de playtest em `docs/playtests/` |

**Entregas:**
- runner de testes em `game/tests/` + etapa de testes no workflow, rodando antes do export;
- esqueleto de **autoloads mínimos** previsto no ADR-12 (`Settings` e troca de cena), criado só quando o primeiro uso aparecer;
- `docs/playtests/modelo.md` (roteiro de playtest com as perguntas dos ADR-16 §6, ADR-17 §6 e ADR-19 §6).

**Pronto quando:** os ADRs 10, 21, 22 e 23 estiverem aceitos e o CI rodar um teste trivial e falhar quando ele falhar.

**Resultado (2026-12-19):** ADRs 10, 21, 22 e 23 aceitos; runner com 4 testes que verificam ADRs de configuração; caminho de falha verificado localmente (saída 1); etapa de testes no CI; roteiro de playtest criado. Os autoloads ficam para o primeiro uso real (M1).

---

## M1 — Pilotagem no anel

**Primeira tarefa (risco nº 1):** um *spike* de **inclinação do celular no navegador**. Uma página mínima no Pages lê o acelerômetro no Android (Chrome) e no iPhone (Safari, com a tela de permissão). Se falhar, a direção por toque vira o padrão (ADR-18 R-03).

**Entregas:**
- `src/tracks/ring_track.gd`: anel paramétrico (raio, largura, perfil da parede inclinada) com conversão `(s, x) → mundo`; greybox gerado a partir dele;
- `src/vehicle/`: moto como cena com componentes (ADR-12). Recebe um **intent** (`throttle`, `brake`, `steer`) de um controlador intercambiável;
- `src/vehicle/bike_stats.tres`: velocidade, aceleração, frenagem e curva em Resource;
- **controles:** teclado, gamepad, toque (dois botões) + inclinação, com calibração;
- **meia-volta:** freio forte + direção toda = derrapagem de 180°;
- **câmera em primeira pessoa** com *view model* (guidão, mão direita, lança na mão esquerda) (ADR-24, ADR-20);
- **feedback do catálogo:** A1 a A5 em versão placeholder (FOV, som de motor simples, rastro, faixa de impulso na parede);
- **testes:** aceleração e frenagem atingem os alvos, a meia-volta inverte o sentido, a parede converte altura em velocidade, `(s, x)` dá a volta corretamente.

**Pronto quando:** em playtest no celular e no desktop, pilotar e dar meia-volta é intuitivo sem instrução, e o build web roda a 60 fps no desktop e 30+ no celular.

**Andamento (2026-12-19, versão 0.1.0):**
- feito: `RingTrack` + greybox `ring_arena.gd`; `BikeIntent`, `BikeStats` (`bike_stats_default.tres`), `BikeSim` puro; `bike.gd` em primeira pessoa com *view model*; `TiltReader`, `TouchPads` e `PlayerInput`; HUD com calibrar/inverter; cena `core/ride_session.tscn` no botão "PILOTAR NO ANEL (M1)"; 12 testes novos (20 no total);
- ajustes de verificação: parede com altura 4 m (7 m deixava o horizonte quase vertical na primeira pessoa); a câmera compensa metade da inclinação da parede e acompanha 80% da inclinação da moto (ADR-24 R-07); direção e inclinação dependem da velocidade, com as curvas do legado (ADR-21 §8); o leitor de inclinação ignora eventos `devicemotion` com valores nulos (navegadores de desktop disparam um);
- playtest no celular (2026-12-19): inclinação menos sensível (ADR-18 §8), muro limita a inclinação para a cabeça não atravessar (ADR-21 §8), view model detalhado com lança na mão ao lado da moto (ADR-20 §8);
- falta: direção por toque como alternativa (ADR-18 R-03), som de motor, rastro e faixa de impulso (A2 a A5), medir fps no celular, calibrar a sensibilidade da direção em alta velocidade no playtest.

---

## M2 — Justa 1v1

**Andamento (2026-12-19):** primeiro protótipo jogável no botão "JUSTA 1v1 CONTRA A AOI (M2)": resolvedor puro + regras, bot provisório, árbitro com vida dupla, HUD da justa (postura, régua de linha, ✦ de crítico, resultado, marcador do rival, câmera lenta) e modelo 3D da Aoi. Ver ADR-17 §8. Revisto pelo ADR-27 depois do primeiro teste: lança física com zonas de acerto (capacete, peito, braço, moto, roda, haste), aparada perfeita, quebra e escudeiros, impacto físico, câmera lenta só com o capacete na mira e nenhum texto de jogo.

**Entregas:**
- `src/joust/encounter_resolver.gd`: **função pura** que recebe o estado dos dois pilotos no contato (velocidade, distância lateral, lado, ataque/escudo/nada, alinhamento) e devolve o resultado (dano no piloto e na moto, crítico, aparado, colisão, motivo). É o coração testável do jogo;
- `src/joust/joust_rules.tres`: janela de decisão, faixa de alcance, dano, condição de crítico;
- **janela de decisão** (C1) e estados ataque (lança baixada vermelha) e escudo (aura ciano), com o telegraph do rival (C2 a C4);
- **vida dupla** com barras (D1, D2) e eliminação (D7);
- **lança na mão esquerda** em greybox (cápsula + bastão), com mira automática no rival (ADR-20);
- **bot simples:** circula, procura encontros, escolhe ataque, escudo ou nada com probabilidades configuráveis e telegraph honesto;
- **feedback mínimo do catálogo** completo para o encontro: C5 a C11, mais o congelamento de frames e a câmera lenta curta;
- **testes:** toda a tabela de pedra, papel e tesoura do ADR-17, as fronteiras de alcance (colisão, golpe, longe demais), o crítico só com alinhamento + velocidade, o lado errado.

**Pronto quando:** o critério do ADR-19 §6 for cumprido. Jogadores novos, depois de 2 batalhas, sabem explicar como fazer crítico, como usar o escudo e quando a moto está danificada.

---

## M3 — Coliseu com até 4 rivais

**Decisão (ADR a escrever):** ADR-25, **IA dos rivais** (escolha de alvo, perseguição, fuga, meia-volta, vacilo sob Pressão e estilos por rival).

**Entregas:**
- de 2 a 5 pilotos, último de pé (ADR-16);
- **Pressão** e **Vetorização** orgânicas (ADR-14), com feedback C13 e C14;
- **consciência de arena:** marcador de quem vem de frente, setas na borda da tela, minimapa em anel, brasões restantes (B1 a B6);
- **orçamento de desempenho:** perfil no build web com 5 motos (física a 120 Hz, ADR-05). Se precisar, voltar a 60 Hz com *sweep*;
- **testes:** a IA não fica presa, a batalha sempre termina, determinismo com seed fixa.

**Pronto quando:** os critérios do ADR-16 §6 forem cumpridos (encontros sem roteiro, ameaças legíveis) e o desempenho na web estiver dentro da meta.

---

## M4 — Fatia visual PS1 (paralelo)

**Entregas:**
- shader-base PSX: tremor de vértices, mapeamento afim configurável, iluminação por vértice e névoa (ADR-15);
- pós-processo de cor com pontilhado de 15 bits;
- **moto e piloto de Ren** low-poly texturizados a partir de `ren.webp`, com a pose do ADR-20;
- **trecho do coliseu** a partir de `arena.webp`, com chuva, halos de neon e sombra em mancha;
- áudio base: motor por sample com pitch, impacto, escudo, crítico, barramento com reverb "SPU";
- fonte bitmap e primeiro tema de UI em 640×360;
- `assets/CREDITS.md` (ADR-11).

**Pronto quando:** a comparação lado a lado com os esboços for aprovada (ADR-15 §6). Depois, aplicar nos protótipos de M2 e M3.

---

## M5 — Vertical slice

**Decisão (ADR a escrever):** ADR-26, **progressão da campanha** (quantos coliseus, curva de rivais, conjunto de melhorias adaptado ao novo combate).

**Entregas:** campanha curta (3 coliseus), escolha de melhorias (E3), tela de versus e de resultado com motivo (E1, E2), tutorial embutido (F4), menus, pausa, configurações (sensibilidade da inclinação, intensidade dos efeitos PS1) e salvamento.

**Pronto quando:** um jogador completa a campanha no celular sem ajuda, e o roteiro de playtest indica vontade de jogar de novo.

---

## Riscos principais

| Risco | Marco | Mitigação |
|---|---|---|
| Sensor de inclinação no navegador (iOS) | M1 | *spike* logo no início; direção por toque como alternativa |
| Desempenho web single-thread com 5 motos | M1 e M3 | medir desde o M1; física a 60 Hz com *sweep*; orçamento do ADR-15 |
| Combate de 3 comandos raso demais | M2 | playtest cedo; profundidade via linha, ritmo e leitura do rival |
| Caos visual com vários rivais | M3 | hierarquia de destaque (catálogo B1) |
| Produção de arte (modelos e texturas) | M4 | estilo lo-fi; começar só por Ren e por um trecho da arena |

## Próximo passo
Testar o spike em celulares reais (`docs/playtests/2026-12-19-m1-spike-inclinacao.md`) e registrar o resultado no ADR-18. Em paralelo: anel paramétrico e modelo de pilotagem (ADR-21).
