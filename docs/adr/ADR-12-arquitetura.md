# ADR-12 — Arquitetura: composição de nós, sinais, dados em Resources e um único modelo de veículo

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-02, ADR-06, ADR-10 |

## 1. Contexto
Problemas estruturais do legado (mapa de features, §6.3):
- `arena.gd` concentra cerca de 120 variáveis globais. Todos os módulos acessam o jogo por `a.`.
- Há **três implementações de pilotagem** (`drive`, `ride_step`, `desafio.go`).
- Estados de jogo são inteiros num `match` gigante.
- Constantes de balanceamento estão espalhadas no código.
- A HUD é desenhada com `_draw()` e pixels fixos.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Não funcional | Sistemas desacoplados, sem referências diretas ao "jogo" central | Must |
| R-02 | Funcional | Jogador, rivais CPU, segundo jogador e trânsito usam **o mesmo** modelo de moto | Must |
| R-03 | Não funcional | Balanceamento editável sem tocar em código (inspetor) | Must |
| R-04 | Não funcional | Lógica de simulação testável sem renderização (ADR-10) | Must |
| R-05 | Não funcional | UI responsiva e localizável | Must |

## 3. Opções consideradas
- **Objeto central** (legado): simples no início, mas não escala.
- **Composição de nós + sinais + Resources** (idiomático no Godot).
- **ECS completo:** poderoso, mas fora do idioma da engine e excessivo para o escopo.

## 4. Decisão
Princípios obrigatórios:
1. **Composição:** uma moto é uma cena com componentes (por exemplo, `Engine`, `Gearbox`, `Brakes` e `Lance`, nomes ilustrativos). Herança só para especialização real.
2. **"Chame para baixo, sinalize para cima":** o nó pai chama métodos dos filhos; os filhos emitem sinais. Um filho nunca busca o pai nem a raiz.
3. **Controlador separado do veículo:** a moto recebe um *input intent* (acelerar, frear, direção) de um controlador intercambiável (jogador, IA, replay ou teste). Isso atende R-02 e R-04.
4. **Dados em Resources** (`.tres`): estatísticas da moto, rivais, melhorias e regras de combate. Nada de números mágicos no código.
5. **Autoloads mínimos:** só serviços realmente globais (configurações, salvamento, troca de cena, áudio). O estado de partida não fica em autoload.
6. **Fluxo de jogo** em máquina de estados explícita, com cada estado num nó ou objeto próprio. Menus são cenas, não estados do jogo.
7. **UI com nós `Control`, temas e `tr()`.** `_draw()` só para widgets específicos (por exemplo, o tacômetro).
8. **Simulação em `_physics_process`**, apresentação (câmera, efeitos, HUD) em `_process`, com interpolação de física quando necessário.

## 5. Consequências
- **Positivas:** testabilidade, reuso, ajuste fino por designers.
- **Negativas:** mais arquivos e mais disciplina que o modelo do legado.

## 6. Como verificar
Revisão de PR: nenhum `get_parent()`, `get_tree().root` ou `owner` usado para acessar a lógica de outro sistema. Constantes de balanceamento só em Resources.

## 7. Quando revisitar
Se um princípio se mostrar impeditivo na prática (registrar a exceção num ADR novo).
