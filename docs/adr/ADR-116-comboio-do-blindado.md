# ADR-116 — O Blindado em comboio: derrapa, bate no muro, espreme

| Campo | Valor |
|---|---|
| **Status** | Aceito (números revistos pelo ADR-131) |
| **Data** | 2026-12-24 |
| **Revisa** | ADR-68 (modelo e pilotagem do Blindado), ADR-72 (meia-volta e atropelo dele), ADR-85 (detalhe) |

## 1. Contexto
O responsável pelo projeto pediu grandes melhorias no chefe do 3º ato: o modelo estava pouco detalhado e o movimento, sem vida. Quer que ele derrape e bata nos muros de propósito, com o comboio de Uncharted 4 como referência, e o mesmo cuidado de movimento que a moto recebeu (ADR-112).

## 2. Decisão

### Modelo (`truck_model.gd`)
Continua a cunha de aço, agora por seções dobradas (`STATIONS`), com tudo por cima: aríete em V listrado com espinhos, viseira acesa, faróis em cacho, guincho, persianas de aço no para-brisa, janelas de fresta, para-lamas em cinco dobras, saia rebitada, eixos, molas e amortecedores à mostra, estepe, galões, chaminés, corrente, antenas que chicoteiam e torre de dois canos. **Cinco chapas caem** conforme ele perde vida, e o metal queimado aparece embaixo.

### Peso (`truck_motion.gd`)
Molas para rolagem, mergulho e altura, puxadas pela aceleração sentida de dentro do casco. As rodas da frente fazem contraesterço, as de trás patinam, e a pancada no muro o tira das rodas de um lado. Só desenho.

### Corpo atravessado (`BikeSim.slip`)
O caminho continua em `s` e `x`; `slip` é o ângulo do corpo em relação a ele. `pose()` já o inclui, então zonas de acerto e choque acompanham. O choque do Blindado passou a usar o casco girado (`hull`, `JoustReferee.hull_touches`): atravessado, ele ocupa bem mais pista.

### Pilotagem (`truck_brain.gd`)
| Manobra | O que faz | Como se sai dela |
|---|---|---|
| Ziguezague | de longe, joga o corpo no muro e volta | não ameaça: mostra o peso |
| Atropelo | vem reto; a 40 m trava a linha | sair da frente |
| **Fecha a pista** | atravessa e vem de lado | passar pela ponta; o flanco leva ×1,25 |
| **Cavalo de pau** | meia-volta escorregando | tempo para respirar |
| **Espremida** | emparelha à sua frente, abre para o muro (0,9 s) e cruza em diagonal | frear: ele passa e bate |
| **Zonzo** | errou a espremida: 1,8 s quase parado | bater: ×1,5 |

Cada manobra é explicada numa faixa na primeira vez. Durante o cavalo de pau e a espremida a torre não atira: um perigo de cada vez. Na sobrecarga ele persegue mais, fecha mais a pista e avisa por menos tempo. Vida, dano do atropelo e da bala não mudaram.

### Efeitos (`truck_fx.gd`)
Fumaça e marca de pneu, faíscas raspando no muro e, na pancada, clarão, lascas, poeira, som e tremor de câmera conforme a distância. Tudo sai da simulação.

### Online
As manobras rodam no servidor da Caçada. O ângulo do corpo viaja no campo `yaw` da foto, que na pista não era usado: o formato não muda, e cliente e servidor de versões diferentes se entendem (sem o ângulo, ele só não aparece torto).

## 3. Números
Simulação de 6 lutas de 2 min no Brejo: uma pancada no muro a cada 5 a 6 s; quem segue reto sofre de 10 a 18 choques, quem lê os avisos, de 2 a 5.

## 4. Consequências
- O Render precisa de deploy manual para as manobras valerem na Caçada.
- Na borda aberta da Serra ele não encosta (não há muro).
- Quando ele passa por cima da câmera, o modelo some nesse instante em vez de mostrar o avesso.
