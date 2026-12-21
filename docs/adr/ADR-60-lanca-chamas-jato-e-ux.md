# ADR-60: Lança-chamas — jato para a frente, tanque maior e mira que mostra o alcance

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-21 |
| **Relacionados** | ADR-51 (rastro de fogo), ADR-54 (lança-chamas de mão, revisado aqui), ADR-59 (`PuffCloud`) |

## 1. Contexto
Pedido do responsável pelo projeto: "O lança chamas, também achei ruim a animação. Difícil entender o que está acontecendo, e ele dura pouquíssimo tempo. Melhorar a UX aqui."

Antes, o fogo era posto atrás da moto (ADR-54), fora da vista. Na tela só havia um jato curto no bico. O tanque durava 3,5 s. Resultado: o jogador não via onde o fogo ia nem quem estava queimando.

## 2. Decisão

### 2.1 O jato vai para a frente e queima na hora
- Quem estiver no **cone à frente do bico** pega fogo na hora: alcance de 11 m, 1,2 m de largura na boca, abrindo 18° para cada lado.
- Cada lambida dá 6 de dano no piloto e 4 na moto, no máximo uma a cada 0,3 s no mesmo piloto. Depois, a queimadura continua como no ADR-51.
- A aura e o boost seguram o jato.
- O rastro de chamas no chão, atrás da moto, continua: quem vem atrás passa por ele.
- Os rivais que usam fogo (o Incendiário) também têm o jato.

### 2.2 Tanque
- **Dura 8 s** (era 3,5).
- Volta a encher 0,8 s depois de soltar e enche em 4 s.
- **Segurar o gatilho com o tanque vazio não enche.** Antes, o fogo reacendia sozinho aos soquinhos. Agora é preciso soltar para recarregar, e a regra fica clara.

### 2.3 O que se vê
- **Jato contínuo de baforadas** que saem do bico, andam junto com a moto e vão do laranja-claro ao vermelho até sumir em cerca de 11 m. Uma fumaça escura fica atrás.
  - O jato não depende da taxa de quadros: em cada quadro saem as baforadas do tempo que passou, espalhadas pelo trecho percorrido.
- **Mira do lança-chamas**, só com ele na mão: dois colchetes em chama no centro da tela que mostram a largura do jato.
  - Soltando fogo, os colchetes se abrem e tremulam.
  - **Com alguém dentro do jato, ficam brancos e uma chama acende no meio.**
  - Sem combustível, ficam apagados.
- **O próprio lança-chamas:**
  - O bico aponta para a frente (para onde vai o jato).
  - Treme e recua um pouco enquanto solta fogo.
  - A ponta fica **em brasa** e esfria devagar.
  - Uma **faixa acesa no tanque mostra o combustível**: encolhe ao gastar e pisca vermelha abaixo de 25%.
- A barra FOGO embaixo fica maior com a arma na mão.

## 3. Consequências
- Usar o fogo fica legível: aponta, segura, vê o jato e vê a mira acender quando pega.
- Ele vira uma arma de curta distância para o encontro de frente, além do rastro.
- Testes em `tests/joust/test_fire_trail.gd`: o cone do jato, o rival à frente queimando, o tanque de 8 s e o tanque vazio que só enche depois de soltar.
