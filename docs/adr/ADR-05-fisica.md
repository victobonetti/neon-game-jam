# ADR-05 — Jolt Physics a 120 Hz

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-19 |
| **Relacionados** | ADR-12 |

## 1. Contexto
O legado usa Jolt só para quedas e destroços. A pilotagem é cinemática, e o contato da lança é resolvido por distância numa janela de frames. Em alta velocidade (o legado chega a 250 m/s), 60 Hz significa mais de 4 m percorridos por tick, o que torna imprecisa a detecção do instante do golpe.

## 2. Análise de requisitos
| ID | Tipo | Requisito | Prioridade |
|---|---|---|---|
| R-01 | Funcional | Quedas e ragdoll críveis | Must |
| R-02 | Não funcional | Resolução temporal suficiente para o contato lança × alvo | Must |
| R-03 | Não funcional | Funcionar no export web | Must |
| R-04 | Não funcional | Determinismo razoável para testes headless | Should |

## 3. Opções consideradas
- **Jolt (integrado ao Godot 4.4+):** estável e rápido; já validado no legado (o teste "Queda com física Jolt" passa).
- **GodotPhysics3D:** padrão antigo, menos estável em pilhas e juntas.

## 4. Decisão
**Jolt Physics**, com `physics_ticks_per_second = 120`.
Se o modelo da moto será cinemático, de corpo rígido ou híbrido fica para um ADR próprio de pilotagem. Este ADR decide só a engine e a frequência.

## 5. Consequências
- **Positivas:** precisão de contato com o dobro de amostras; ragdolls estáveis.
- **Negativas:** custo de CPU por tick dobra, o que pesa mais na web (single-thread). **Mitigação:** medir no primeiro protótipo jogável. Se for preciso, voltar a 60 Hz com *sweep* (raycast entre posições) para o contato.

## 6. Como verificar
Configuração no `project.godot` e teste de desempenho no build web (meta: 60 fps, ADR-04 R-02).

## 7. Quando revisitar
Se o profiling na web mostrar a física acima de 30% do tempo de frame.
