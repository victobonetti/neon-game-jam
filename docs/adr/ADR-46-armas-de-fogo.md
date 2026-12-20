# ADR-46 — Armas de fogo: pistola na mão da lança e tiros aparáveis

| Campo | Valor |
|---|---|
| **Status** | Aceito (revisado pelo ADR-48) |
| **Data** | 2026-12-20 |
| **Revisa** | ADR-44 (etapa 3: armas de fogo), ADR-45 (níveis e chefes da campanha) |
| **Relacionados** | ADR-17, ADR-41, ADR-42, ADR-43 |

## 1. Contexto
O ADR-44 previa armas de fogo como terceira etapa da campanha. O responsável pelo projeto pediu: "Começar armas de fogo". Uma regra continua: uma mão no guidão e a outra na arma (ADR-17). Por isso a pistola **substitui** a lança na mesma mão. Ela não é uma terceira mão.

## 2. Decisão

### 2.1 Pistola do jogador
- **Trocar** lança ↔ pistola: tecla **R**, roda do mouse ou **Y** no controle (ação `swap_weapon`). Com a pistola na mão, a lança fica guardada: ela não abaixa e não acerta ninguém.
- **Atirar:** clique (o mesmo botão do golpe). Na mira livre, o tiro vai para o ponto da tela; fora dela, mira no peito do rival mais próximo, com dispersão pequena.
- **Munição:** 6 tiros, 0,28 s entre tiros e recarga automática de 1,6 s quando o pente acaba. O HUD mostra a mira, os tiros que restam e um arco durante a recarga.
- **Dano:** piloto 8 e moto 6. Na cabeça vale ×1,8; no braço, ×0,6. O tiro não empurra. Cada acerto rende +0,04 de energia de câmera lenta.

### 2.2 Projéteis e aparada
- As balas são objetos do árbitro. Elas viajam a 95 m/s e somem depois de 90 m. A cada passo, o segmento percorrido é testado contra as zonas de acerto de cada lutador.
- **Aparada normal** (aura ativa): a bala é **desviada** e não causa dano.
- **Aparada perfeita** (primeiros 0,15 s da aura): a bala é **devolvida** ao peito do atirador. Ela fica 20% mais rápida e causa ×1,5 de dano. O rastro fica ciano.
- Feedback: "NA CABEÇA!", "DESVIADA" e "DEVOLVIDA!", som de ricochete e faíscas.

### 2.3 Rival pistoleiro
- Ele saca a pistola quando o alvo está entre 14 e 95 m e ele não está fazendo a curva em U. Num encontro de frente, só saca se faltar mais de 0,8 s para o choque.
- **Aviso:** um laser vermelho aponta para o alvo durante 0,55 s, piscando e engrossando. Depois vem o tiro. É a janela para o jogador aparar.
- Cada perfil tem a própria dispersão, a própria antecipação do alvo e a própria escala de aviso.

### 2.4 Campanha
- **Aríete** (chefe 1) passa a dar a **pistola** como recompensa. A tela de melhorias mostra "NOVA ARMA".
- A luta 5 vira **PÓLVORA**: um pistoleiro e dois rivais comuns. A luta 7 traz um "atirador de elite".
- **Rainha**, fase 2: ela saca a pistola. O aviso é mais curto e aparece o banner "ELA SACOU A PISTOLA!".
- Nova melhoria **Pente estendido** (+3 tiros). Ela só aparece quando o jogador já tem a pistola.
- Na **arena**, o jogador começa com a pistola.

## 3. Consequências
- A aparada passa a valer contra tiros. Isso pede reação ao laser e combina com a aura em pulso (ADR-42).
- O código novo fica em `src/joust/gun_state.gd` e `src/weapons/` (modelo da pistola e efeitos de bala). O árbitro passa a cuidar das balas.
- Fica para depois: legibilidade do modelo da pistola em primeira pessoa (hoje é um bloco escuro), balanceamento de dano e munição, e as outras armas do ADR-44 (escopeta, arpão, mangual, minas).
