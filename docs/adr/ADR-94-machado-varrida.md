# ADR-94 — Machado do Vazio: varrida de 180° e lâmina de luz

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-23 |
| **Revisa** | ADR-89 (desenho da energia e golpe) |
| **Relacionados** | ADR-63 (espada de luz), ADR-86 (peso das armas) |

## 1. Contexto
O responsável pelo projeto pediu três mudanças no machado: golpe em 180° para a frente, movimentos mais viscerais e uma energia concentrada, "algo como a espada de luz". A de antes estava dispersa.

## 2. Decisão
**Golpe** (`SwordState`, `sword_sweep` em `WeaponStats`):
- O machado varre deitado da esquerda para a direita, por toda a frente. Pega **todos** os rivais no meio-círculo de 4 m, uma vez cada. Atrás, nada.
- O lado em que o rival está decide a zona: na frente (até 40° para cada lado) é capacete; à esquerda, peito; à direita, com a lâmina já descendo, moto.
- Cada um é atingido quando a lâmina chega ao lado dele, com 50° de folga, porque as passadas são rápidas.
- Uma aparada para a varrida ali mesmo e a arma quica de volta.
- ABISMO FUNDO aumenta o raio em 90 cm. Os outros números de dano não mudam. Bastão e espada seguem com o corte vertical.

**Movimento:**
- Preparo de 0,28 s: a arma arranca para trás do ombro e ainda estica no fim. Corte de 0,22 s, que acelera. Depois o peso passa do ponto e só então a arma é puxada de volta.
- O tronco torce para trás no preparo e é arrastado no corte. A câmera gira junto e o campo de visão abre um pouco.
- No acerto: tranco dobrado, onda roxa e baque grave.

**Lâmina** (`void_axe_model.gd`, `void_core.gdshader`, `void_energy.gdshader`):
- Uma meia-lua de luz sólida, branca no gume e roxa na raiz, com uma casca de luz rente a ela, como na espada.
- O contorno continua instável (pedido do ADR-89): ondas correm pelo gume e línguas curtas saltam dele. São centímetros, não meio metro; a carga aumenta.
- O rastro acompanha só a lâmina, e as fagulhas caíram de 26 para 12.
- O pé do bastão encurtou, para não tapar a vista na primeira pessoa.

## 3. Consequências
- As folhas de plasma em leque e a textura de ruído delas saíram. São duas malhas pequenas no lugar de quatro planos grandes transparentes: menos pixels pintados.
- A regra vale também no servidor. `PvpWire.VERSION` passou para 7: servidor e jogo precisam ser da mesma versão.
- Os rivais controlados pelo jogo continuam sem usar o machado.
