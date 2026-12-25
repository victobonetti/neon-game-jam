# ADR-160 — Celular em pé de igualdade com o PC

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-56 (gestos do polegar direito, câmera que virava sozinha), ADR-57 (sai inteiro), ADR-130, ADR-132 (mira sem mouse no celular), ADR-137 (escudo no deslize) |

## 1. Contexto
O ADR-132 igualou os números da mira, mas no celular o tiro ainda ia sozinho para o peito do rival, porque não havia como mirar. O responsável pediu o fim da mira automática: "em pé de igualdade com PC".

No treino pelo celular também não dava para escolher a maioria das primárias: com 14 armas numa coluna, as de cima caíam na faixa da tela em que o toque é ignorado.

## 2. Decisão
**Mira.** Arrastar o polegar direito gira o olhar, como o mouse. A arma aponta para o centro da tela.

**Botões.** O vermelho é o botão esquerdo do mouse (toque: estocada ou tiro; segurar: lança ou fogo contínuo). O ciano é o direito (aparar, mirar com a arma, abrir o escudo). Arrastar a partir de um deles continua mirando. Um toque curto fora dos botões também dá um golpe. O deslize para cima deixa de aparar: agora ele mira.

**Sem vantagem.** Saem a câmera que virava para o rival, a marca de capacete por toque e toda a ajuda da campanha (menos dano recebido, mais dano causado, aparada mais larga, rivais mais lentos, skill mais rápida). Fica o `AimHelp` (ADR-98), igual para todos.

**Armas no treino.** Mais de 6 armas viram duas colunas, e o toque nelas vale em qualquer altura da tela.

## 3. Consequências
- A campanha no celular fica mais difícil do que era.
- Mira e ataque dividem o mesmo polegar; quem quiser pode usar um terceiro dedo.
- No controle (gamepad) a mira automática continua: ali o olhar ainda não tem comando próprio.
