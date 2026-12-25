# ADR-159 — O arremesso da granada e o preço de olhar para ela

| Campo | Valor |
|---|---|
| **Status** | Aceito |
| **Data** | 2026-12-25 |
| **Revisa** | ADR-143 (quem joga nunca ficava cego), ADR-151 (a granada saía na hora do clique), ADR-154 (proteção depois da cegueira) |

## 1. Contexto
O responsável pediu uma animação melhor para quem joga a granada e uma cegueira rápida também para essa pessoa, "para dar uma mínima penalização".

A granada saía no clique, antes de o braço se mexer; em terceira pessoa, a visão padrão, o braço quase não se mexia; no ar ela era uma bola escura.

## 2. Decisão
**Arremesso.** O braço vai para trás, chicoteia por cima do ombro e solta a granada 0,11 s depois do clique, para onde a mira estiver nesse momento. Vale em primeira e em terceira pessoa. Dos outros jogadores se vê só o fim do golpe, porque a rede avisa quando ela já saiu.

**No ar.** Um clarão na cor do tipo a acompanha, com um rastro de 0,2 s. Depois de quicar ela incha, sinal de que vai estourar.

**Estouro.** Miolo na cor dela, um anel de frente para a câmera e brasas. Duram o bastante para quem jogou ainda vê-los ao voltar a enxergar.

**Preço.** Quem joga e olha de frente para o estouro fica cego por até 0,6 s (`Gadgets.SELF_BLIND`), menos de lado ou de longe, nada de costas. É só isso: não dá dano extra aos rivais, não ativa as cartas de cegar e não protege da granada de um rival. Vale igual para bots.

## 3. Consequências
- Dá para evitar o preço virando o olhar antes do estouro.
- A proteção de 3 s ganhou um campo próprio (`blind_rest`), senão a cegueira própria serviria de escudo.
- Rede na versão 24.
- O som e o clarão de quando ela acende na mão tinham quebrado na 0.7.13; voltaram.
