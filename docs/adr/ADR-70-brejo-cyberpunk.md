# ADR-70 — O Brejo é cyberpunk: sucata enferrujada, telas de LED quebradas e neon falhando

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-22 |
| **Complementa** | ADR-67 (o Brejo) |
| **Relacionados** | ADR-15 (luz pintada nos vértices) |

## 1. Contexto
Pedido do responsável pelo projeto: "O pantano deve ter aspectos cyberpunk, como metal enferrujado, paineis de leds quebrados, etc"

O Brejo do ADR-67 era natureza pura: ciprestes, água, aurora. Faltava a cidade.

## 2. Decisão
O brejo vira o quintal da cidade, onde ela despeja o que quebrou.

### Metal enferrujado (malha `Junk`)
- **Contêineres** meio afundados e tortos, com nervuras, tinta comida pela ferrugem e escorrido. Alguns ainda têm um adesivo de neon.
- **Carcaças de carro** perto da margem. Algumas têm um farol que ainda pisca.
- **Tambores** e **canos** com flange saindo da água.
- **Torres de antena** de treliça enferrujada com pratos e **luz vermelha de aviso** piscando.
- **Cabos** caídos entre os postes, uns arrebentados até a água.
- Trechos de **barreira de aço** enferrujada na borda de dentro.
- A sucata recebe um pouco mais de luz que o resto do cenário. Sem isso a ferrugem some no escuro.

### Painéis de LED quebrados (malha `LedScreens`, um shader)
- **Seis outdoors** em torres de aço enferrujado, de frente para a pista, e **um tombado** meio afundado.
- **Letreiros corridos** nos dois pórticos vermelhos.
- **Painéis pequenos** a cada 52 m na beira da pista, virados para quem vem. Um em cada três fica pendurado torto por um cabo.
- O shader desenha LEDs redondos com um letreiro em blocos correndo ou um logo pulsando. **Tudo quebrado:**
  - blocos inteiros mortos e pixels mortos;
  - uma rachadura atravessando a tela;
  - a tela piscando;
  - de vez em quando uma faixa escorrega de lado com ruído colorido.
- Cada tela tem a sua semente, então nenhuma quebra igual à outra.
- As telas tingem o cenário em volta (luz pintada) e jogam um **reflexo colorido** ondulando na água.

### Neon (malha `Neon`)
- Letreiros de bar nas palafitas: metade acesa, metade morrendo.
- Telhado de zinco enferrujado e ar-condicionado velho nas palafitas.
- O mesmo shader faz o neon falhar e a luz de aviso das antenas piscar devagar.

## 3. Consequências
- O Brejo fica com a cara do jogo: natureza podre e tecnologia quebrada sob a aurora.
- As telas e o neon ajudam a ler a pista no escuro.
- São quatro malhas a mais (Junk, LedScreens, Neon e Reflections), todas sem luz de verdade. A tela é procedural, sem textura.
- Testes: `tests/tracks/test_brejo.gd` (as quatro malhas existem).
