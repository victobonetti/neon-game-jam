# ADR-123 — Pilotagem e câmera novas como padrão, menu de quatro modos e submenus alinhados

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-120 e ADR-122 (deixam de ser teste), ADR-95 (terceira pessoa), ADR-38 e ADR-61 (arena no menu), ADR-47 (código da luta), ADR-77 (tela do online), ADR-96 (tela de início), ADR-117 (configurações) |

## 1. Contexto
O responsável aprovou a pilotagem nova e a câmera de ombro. Pediu que virassem padrão, com a primeira pessoa ainda disponível, e que as opções antigas saíssem. Pediu também as configurações durante o online, mesmo sem pausar, um menu só com online, roguelike, tutorial e sandbox, submenus alinhados e o online com o desenho da tela inicial.

No online, Esc abria só a pergunta de desistir, e as telas de cartas, resultado e sala não tinham engrenagem.

## 2. Decisão
**Padrões.** Todos começam na terceira pessoa por cima do ombro, inclusive quem já tinha outra escolha guardada. A tecla V e as configurações alternam só com a primeira pessoa. Saíram a pilotagem clássica, a câmera que inclina e a terceira pessoa no centro. Os rivais do jogo continuam com a derrapagem simples.

**Configurações no online.** Esc ou a engrenagem abrem o painel na luta, nas cartas, no resultado e na sala. A luta segue por trás, e o painel avisa isso. Com ele aberto, teclas e toques não escolhem cartas nem atacam. Sair da partida continua pedindo confirmação.

**Menu.** Quatro itens: ONLINE, ROGUELIKE, TUTORIAL e SANDBOX. A arena contra três rivais do jogo saiu. O código da luta fica dentro do roguelike, na escolha da skill. Tela cheia e configurações viram uma engrenagem só.

**Submenus.** `MenuPage` põe título, conteúdo, VOLTAR e engrenagem sempre no mesmo lugar. Esc volta.

**Online.** Usa o fundo da tela inicial (`TitleBackdrop`): piloto em duas tintas, painel de corte inclinado e barra vermelha no item apontado. Na sala com amigos o painel se abre para caber as regras, e cada lugar aparece com nome ou vazio.

## 3. Consequências
- Nada muda no protocolo nem no servidor.
- O fundo 3D do online é o mesmo da tela inicial e custa o mesmo para desenhar. Ele é montado de novo ao entrar no online, uma parte por quadro.
- `joust_session.gd` continua: é a base das outras sessões. Só a cena da arena saiu.
- Voltar às opções antigas agora exige reverter o PR desta decisão.
