# ADR-89 — Machado do Vazio

| Campo | Valor |
|---|---|
| **Status** | Aceito (números pelo ADR-124) |
| **Data** | 2026-12-23 |
| **Relacionados** | ADR-63 (espada), ADR-71 (bastão), ADR-72 e ADR-73 (coldres e cartas), ADR-75 (aquecimento), ADR-77 (online) |

## 1. Contexto
Pedido de uma nova arma primária: um bastão que, empunhado, é ativado, e cuja parte de energia, roxa, vibra de forma instável. O desenho de referência mostra a haste preta com um gancho curto e a lâmina em meia-lua solta ao lado. A primeira versão copiou esse contorno numa malha que tremia; o pedido então ficou mais claro: **ponta maior e energia contínua, não uma forma estática**.

## 2. Decisão
**Visual.**
- Guardado, é um bastão preto. Na mão, acende em 0,35 s, com som próprio. No boost a arma some e, ao voltar, acende de novo.
- A lâmina não tem malha própria. Quatro folhas em leque em volta da haste desenham um campo no shader (`void_energy.gdshader`): plasma que corre do gancho para o gume, torcido por ruído, com surtos de tamanho, línguas e fios de raio. O contorno nunca se repete de forma visível.
- Alcança cerca de 1 m para o lado e 1,7 m de altura. A carga aumenta o tamanho e a instabilidade.
- Mistura comum em vez de aditiva: o roxo continua roxo contra o céu claro do Coliseu.

**Regras.** Reaproveita o golpe da espada (`SwordState`), com números próprios em `WeaponStats`:
- fica erguido e carrega sozinho em 2,6 s;
- bate forte no capacete (46), com preparo e volta mais lentos que os da espada;
- **aparado, 35% do dano atravessa a aura**; a aparada perfeita segura tudo;
- corta balas, como a espada.

**Cartas:** 
- Prata: FIO DO NADA (+25% de dano), NÚCLEO INSTÁVEL (carga em metade do tempo), ABISMO FUNDO (energia maior, +90 cm).
- Ouro: FENDA (75% atravessa a aura), FOME DO VAZIO (+12% da vida atual do rival), HORIZONTE DE EVENTOS (engole balas em troca de carga).
- Prismática: ECO DO VAZIO (o golpe se repete 0,6 s depois), COLAPSO (carga cheia implode e puxa todos).

**Onde aparece:** sorteio do roguelike, arena livre, sandbox e online. O protocolo online passou para a versão 4.

## 3. Consequências
- `WeaponCatalog.is_swung` e `self_charging` substituem as comparações "espada ou bastão"; a próxima arma de golpe não precisa caçá-las.
- O alcance do golpe segue a faixa do árbitro, não o contorno da energia, que muda o tempo todo.
- Quem estiver com a página antiga aberta precisa recarregar para jogar online.
- Os rivais controlados pelo jogo ainda não usam o machado.
