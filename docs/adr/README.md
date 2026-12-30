# Registros de Decisão (ADR)

Toda decisão do projeto, seja técnica, de design ou de processo, fica registrada aqui. Cada ADR traz o contexto, uma **análise de requisitos** (requisitos numerados e priorizados), as opções avaliadas, a decisão e as consequências. As regras do processo estão em [ADR-01](ADR-01-registro-de-decisoes.md).

**Para criar um ADR:** copie [ADR-00-modelo.md](ADR-00-modelo.md), use o próximo número livre, abra um PR com status `Proposto` e atualize a tabela abaixo.

## Índice

| ADR | Título | Status |
|---|---|---|
| [00](ADR-00-modelo.md) | Modelo | — |
| [01](ADR-01-registro-de-decisoes.md) | Registrar toda decisão em ADRs com análise de requisitos | Aceito |
| [02](ADR-02-recomecar-do-zero.md) | Iniciar um projeto novo; o legado fica só como referência | Aceito |
| [03](ADR-03-engine-e-linguagem.md) | Godot 4.8 estável com GDScript estaticamente tipado | Aceito |
| [04](ADR-04-renderer.md) | Renderer GL Compatibility (web-first) | Aceito |
| [05](ADR-05-fisica.md) | Jolt Physics a 120 Hz | Aceito |
| [06](ADR-06-estrutura-e-convencoes.md) | Estrutura de pastas por feature e convenções de código | Aceito |
| [07](ADR-07-entrada-e-controles.md) | Entrada via InputMap, com gamepad de primeira classe | Aceito (ações restringidas por ADR-18) |
| [08](ADR-08-deploy-web-github-pages.md) | Build web automático e deploy no GitHub Pages | Aceito |
| [09](ADR-09-resolucao-e-cena-inicial.md) | Resolução base 1920×1080 com stretch "expand" e cena inicial provisória | Aceito (resolução substituída por ADR-15) |
| [10](ADR-10-testes-automatizados.md) | Testes automatizados headless executados no CI | Aceito |
| [11](ADR-11-politica-de-assets.md) | Política de assets: arte importada, fontes embutidas, licenças rastreadas | Proposto |
| [12](ADR-12-arquitetura.md) | Arquitetura: composição, sinais, Resources e um único modelo de veículo | Aceito |
| [13](ADR-13-direcao-de-arte.md) | Direção de arte: anime dos anos 90, cyberpunk e heráldica, com chuva neon | Substituído por ADR-15 |
| [14](ADR-14-pressao-e-vetorizacao-organicas.md) | Pressão e Vetorização emergem da pilotagem, sem botão dedicado | Aceito |
| [15](ADR-15-estetica-ps1-lofi.md) | Estética lo-fi de PS1, fiel aos esboços, com áudio condizente | Imagem substituída pelo ADR-83; áudio e fidelidade aos esboços valem |
| [16](ADR-16-coliseu-em-anel.md) | Coliseu em anel, batalha contínua, último de pé, até 4 oponentes | Aceito (o ADR-50 traz um segundo formato) |
| [17](ADR-17-combate-simplificado.md) | Combate com três comandos: acelerar = ataque, frear = escudo de energia | Aceito |
| [18](ADR-18-celular-como-alvo.md) | Jogável no celular: três comandos (acelerar, frear, direção) | Aceito |
| [19](ADR-19-ux-clareza-e-feedback.md) | UX: clareza acima de complexidade; toda mecânica tem feedback visível | Aceito |
| [20](ADR-20-pose-do-piloto-e-lanca.md) | Pose do piloto: uma mão no guidão, a outra na lança | Aceito |
| [21](ADR-21-modelo-de-pilotagem.md) | Modelo de pilotagem cinemático em coordenadas do anel | Aceito |
| [22](ADR-22-camera.md) | Câmera em terceira pessoa, atrás e baixa; sem cockpit | Substituído por ADR-24 |
| [23](ADR-23-fluxo-de-trabalho.md) | Fluxo de trabalho: branch + PR por entrega, merge na main = build de playtest | Aceito |
| [24](ADR-24-camera-primeira-pessoa.md) | Câmera somente em primeira pessoa | Revisado pelo ADR-95 |
| [27](ADR-27-mira-fisica-e-impacto.md) | Mira física da lança, impacto percebido e jogo sem texto | Aceito |
| [28](ADR-28-controles-na-tela.md) | Controles na tela no celular; inclinação vira opção | Aceito (revisado pelos ADR-56 e ADR-121) |
| [29](ADR-29-camera-lenta-com-energia-e-varios-rivais.md) | Câmera lenta acionada pelo jogador com energia; 3 rivais todos contra todos | Aceito |
| [30](ADR-30-cenario-do-coliseu.md) | Cenário do coliseu fiel à concept art, gerado em código com luz pintada | Aceito |
| [31](ADR-31-mira-de-altura-e-ima.md) | Mira de altura da lança no polegar esquerdo, ímã na reta final e losango de alvo | Aceito |
| [32](ADR-32-legenda-de-comandos-e-chao-fosco.md) | Legenda de comandos no PC e chão menos espelhado | Aceito |
| [33](ADR-33-lanca-para-os-lados-a-mao.md) | Lança para os lados à mão (Q/E e analógico direito) | Aceito |
| [34](ADR-34-modo-mouse-olhar-e-lanca-livre.md) | Modo mouse no PC: câmera gira, lança aponta para o olhar, estocada | Aceito (experimental) |
| [35](ADR-35-queda-do-piloto-lanca-no-clique-e-cenario-pastel.md) | Piloto arrancado da moto, choque que repele, lança só no clique, câmera lenta quase sem recarga, cenário pastel | Aceito |
| [36](ADR-36-trilha-sonora.md) | Trilha sonora: faixa synthwave em loop, abafada na câmera lenta | Aceito |
| [37](ADR-37-golpe-rapido-na-camera-lenta-e-efeitos-sonoros.md) | Golpe rápido, braço em tempo real na câmera lenta, música só no Espaço, efeitos sonoros | Aceito |
| [38](ADR-38-menu-so-com-a-arena.md) | Menu só com a arena de vários rivais | Substituído pelo ADR-123 |
| [39](ADR-39-retorno-de-combate-explicito.md) | Retorno de combate explícito: números de dano, barras, sangue, faíscas, reação dos atingidos | Aceito |
| [40](ADR-40-volume-dos-efeitos-abaixo-da-musica.md) | Volume dos efeitos sonoros abaixo da música | Aceito |
| [41](ADR-41-dano-causado-em-destaque.md) | Dano que você causa em destaque | Aceito |
| [42](ADR-42-aura-em-pulso-e-camera-lenta-mais-lenta.md) | Aura em pulso curto e câmera lenta mais lenta | Aceito |
| [43](ADR-43-aparada-com-golpe-da-lanca-e-comando-proprio.md) | Aparada com golpe da lança para cima e comando próprio | Aceito |
| [44](ADR-44-campanha-roguelite-proposta.md) | Campanha roguelite: níveis, 2 chefes, melhorias e armas | Proposto (base do ADR-45) |
| [45](ADR-45-modo-campanha.md) | Dois modos: arena e campanha roguelite (primeira versão) | Aceito (revisado pelos ADR-46 e ADR-64) |
| [46](ADR-46-armas-de-fogo.md) | Armas de fogo: pistola na mão da lança e tiros aparáveis | Aceito (revisado pelos ADR-48, ADR-53 e ADR-54) |
| [47](ADR-47-codigos-de-luta.md) | Códigos de luta para pular níveis da campanha | Aceito (revisado pelo ADR-64) |
| [48](ADR-48-mira-recarga-bracos-vivos-e-boost.md) | Bala rápida, mira com a pistola, recarga com uma mão, braços vivos e esfera de boost | Aceito (revisado pelo ADR-49) |
| [49](ADR-49-corpo-do-protagonista-e-boost-berserk.md) | Corpo do protagonista refeito, armas presas à mão, mira alinhada e boost berserk | Aceito |
| [50](ADR-50-mapa-a-serra.md) | Segundo mapa, A SERRA: estádio na barragem, vento, gelo e túnel | Aceito (revisado pelo ADR-52) |
| [51](ADR-51-rastro-de-fogo.md) | Rastro de fogo: tanque, chamas na pista, queimadura, aura/boost/gelo apagam | Aceito (revisado pelo ADR-54) |
| [52](ADR-52-salto-da-represa.md) | Salto da represa: atalho elevado no centro da Serra, física de voo, pousos e água | Substituído pelo ADR-62 (a física de voo e pousos continua) |
| [53](ADR-53-aviso-de-tiro-e-esquiva.md) | Aviso de tiro: mira grande que se fecha na tela, seta de onde vem, trava e esquiva lateral | Aceito |
| [54](ADR-54-arsenal-e-coldres.md) | Arsenal: lança fixa + 2 coldres, rastro de fogo vira lança-chamas de mão, troca por R/roda/1 2 3, escolha quando cheio | Aceito (revisado pelos ADR-60 e ADR-61) |
| [55](ADR-55-bazuca.md) | Bazuca: um foguete, recarga lenta, caixas de foguete na pista, explosão em área que joga todos para o alto | Aceito (revisado pelo ADR-59) |
| [56](ADR-56-celular-polegar-esquerdo-pilota-direito-luta.md) | Celular: moto acelera sozinha, polegar direito luta por gestos (toque/segurar/deslizar), botões de arma, mira automática forte, câmera vira para o rival, interface maior, cena mais leve | Aceito |
| [57](ADR-57-ajuda-do-celular.md) | Ajuda do celular: jogador leva menos dano e causa mais, aparada mais larga, rivais demoram mais para atirar e mirar, câmera lenta rende mais | Substituído pelo ADR-160 |
| [58](ADR-58-celular-acertar-mais-facil.md) | Celular: zonas do rival maiores para os seus golpes e tiros, lança baixa sozinha na reta final, ímã máximo, tiro mais preciso | Aceito |
| [59](ADR-59-bazuca-explosao-e-animacoes.md) | Bazuca: explosão em camadas coloridas e mais ampla, onda de choque, tremor de câmera, foguete a 140 m/s com mira reta, modelo detalhado, coice e recarga com o foguete entrando | Aceito |
| [60](ADR-60-lanca-chamas-jato-e-ux.md) | Lança-chamas: jato para a frente que queima no cone, tanque de 8 s, solte para recarregar, mira que acende ao pegar, faixa de combustível no tanque | Aceito |
| [61](ADR-61-arena-com-arsenal-completo.md) | Arena com o arsenal completo: pistola, bazuca e lança-chamas; tecla 4; quatro botões no celular | Aceito (revisado pelo ADR-63) |
| [62](ADR-62-serra-miolo-livre-e-queda.md) | Serra: miolo de neve livre (borda de dentro aberta), fenda de través com cristas naturais de salto; cair do mapa custa 25 na moto e volta à pista, com partículas e aviso na tela | Aceito |
| [63](ADR-63-espada-de-neon.md) | Espada de neon: lâmina enorme raspando à esquerda carrega o golpe; clique dá um corte vertical com rastro de luz; aparável, corta balas | Aceito |
| [64](ADR-64-roguelike.md) | Roguelike substitui a campanha: 8 lutas sorteadas por semente (4 no Anel, 4 na Serra), chefe na 4ª de cada mapa, orçamento de ameaça, código PALAVRA-SEMENTE | Aceito (revisado pelos ADR-65, ADR-67 e ADR-68) |
| [65](ADR-65-vida-por-nivel.md) | Vida dos rivais varia com a luta do roguelike: primeiro chefe ×0,75, segundo ×1,3, comuns de ×0,8 a ×1,2; dano dos chefes ×0,85 / ×1,15 | Aceito (revisado pelo ADR-67) |
| [66](ADR-66-sandbox-de-armas.md) | Sandbox de armas no menu: anel do 1º mapa, todas as armas, bonecos que não atacam e renascem, jogador invulnerável e munição sem fim | Aceito |
| [67](ADR-67-brejo-e-terceiro-ato.md) | O Brejo, 3º ato do roguelike (12 lutas): bosque alagado à noite sob a aurora, poças que seguram e escorregam, faróis em todas as motos | Aceito (complementado pelo ADR-70) |
| [68](ADR-68-o-blindado.md) | O Blindado, chefe final só no 3º ato: caminhão de aço muito rápido que atropela, metralhadora na torre (a torre é o crítico), espinhos, sobrecarga | Aceito |
| [69](ADR-69-visual-dos-chefes.md) | Visual próprio dos chefes: Aríete com chifres, placas que caem e fornalha; Rainha com coroa de neon, capa e asas; fase 2 visível | Aceito |
| [70](ADR-70-brejo-cyberpunk.md) | O Brejo é cyberpunk: contêineres, carros, canos e antenas enferrujados; telas de LED quebradas (pixels mortos, rachadura, falha); neon falhando; reflexos na água | Aceito |
| [71](ADR-71-tung-tung-sahur.md) | Chefe raro Tung Tung Tung Sahur: tronco de madeira com cara numa moto, cérebro de lacaio, bastão com a mecânica da espada; 8% das corridas no lugar do chefe do ato 1 ou 2; código SAHUR | Aceito |
| [72](ADR-72-armas-por-coldre-direcao-livre.md) | Metralhadora com cápsulas no chão; coldres FÍSICA/LEVE/PESADA (teclas 1–4); bastão; bazuca com mira e recarga pela mão direita; pós-combustor no lugar do lança-chamas (fogo para trás); direção livre sem meia-volta; Blindado mais fraco | Aceito |
| [73](ADR-73-progressao-por-cartas.md) | Três cartas depois de cada vitória (duas melhorias e uma arma, com nível e troca); 94 melhorias; primária/secundária/pesada com o bastonete como primária padrão; metralhadora com munição das caixas; métricas das armas em `weapon_stats.gd` | Aceito |
| [74](ADR-74-virar-rapido.md) | Virar rápido: giro maior em baixa velocidade só com a direção; cavalo de pau no freio + direção sem parar a moto, com arrancada na saída; alinhamento ao soltar depois de inverter o sentido | Aceito |
| [75](ADR-75-aquecimento.md) | Aquecimento: shaders e sons prontos antes da luta, sem travar no primeiro impacto | Aceito |
| [76](ADR-76-servidor-pvp.md) | Servidor do duelo online: o próprio jogo sem tela; cada um pilota a sua moto e o servidor julga | Aceito |
| [77](ADR-77-regras-do-duelo.md) | Regras do duelo: melhor de 3/5/7, cartas para os dois, morte súbita, volta depois de cair | Aceito (revisto pelo ADR-124) |
| [78](ADR-78-arena-e-cacada.md) | Online para até 4: arena por pontos e caçada em equipe a chefes reforçados | Aceito |
| [79](ADR-79-servidor-fixo.md) | Endereço do servidor fixo no jogo; lobby só com nome e modo | Aceito |
| [80](ADR-80-mira-da-metralhadora.md) | Retículo que mostra o erro real e mira holográfica na metralhadora | Aceito |
| [81](ADR-81-camera-lenta-online.md) | Câmera lenta em todos os modos online: vale para a partida toda, com carga de 20 s por jogador e pausa entre usos | Aceito |
| [82](ADR-82-tracao-depois-da-derrapada.md) | Depois do cavalo de pau a tração volta aos poucos, no ritmo em que a direção é acertada (substitui a arrancada do ADR-74) | Aceito |
| [83](ADR-83-visual-ps2-melhorado.md) | Do PS1 para um "PS2 melhorado": 3D na resolução da tela com qualidade que se ajusta, cenário claro e pálido com textura, modelos lisos com brilho, contorno e sombra na cor da equipe | Aceito |
| [84](ADR-84-direcao-gradual.md) | Direção que entra aos poucos: guidão e cavalo de pau graduais, correção rápida | Aceito |
| [85](ADR-85-detalhe-de-motos-armas-e-particulas.md) | Motos, armas e partículas com matéria realista e traço de mangá: acabamento único, contorno de nanquim, pinturas de equipe, fumaça e fogo com volume | Aceito |
| [86](ADR-86-personagens-esculpidos-e-animacao.md) | Personagens esculpidos com esqueleto e animação com peso: corpo em molas, braços e pernas soltos na queda, arma com atraso e coice, troca e recarga com as duas mãos | Aceito |
| [87](ADR-87-serra-e-brejo-cyberpunk.md) | Serra e Brejo com as peças do Coliseu: vila, arquibancadas, letreiros e reflexos nos três mapas; pôr do sol na Serra e Brejo noturno com lanternas | Aceito |
| [88](ADR-88-digitar-no-celular.md) | Digitar no celular: campo nativo da página sobre cada caixa de texto, no topo da tela enquanto se digita | Aceito |
| [89](ADR-89-machado-do-vazio.md) | Machado do Vazio: primária que acende na mão, com lâmina de plasma sem forma fixa, e atravessa a aura | Aceito (revisto pelo ADR-124) |
| [90](ADR-90-serra-sem-tunel-e-chao-continuo.md) | Serra: chão contínuo no platô, fenda mais fácil de saltar e grampo norte sem túnel | Aceito |
| [91](ADR-91-escopeta-remendada.md) | Escopeta remendada: dois tiros colados e recarga de malabarista | Aceito |
| [92](ADR-92-nuke.md) | NUKE: um botão, um círculo no chão e uma bomba que cai do céu | Aceito |
| [93](ADR-93-mao-humana.md) | Mão direita humana: luva sem pontas, pele, polegar de três juntas e punho com limite | Aceito |
| [94](ADR-94-machado-varrida.md) | Machado do Vazio: varrida de 180° e lâmina de luz | Aceito |
| [95](ADR-95-terceira-pessoa.md) | Terceira pessoa como opção | Aceito (padrão pelo ADR-123) |
| [96](ADR-96-tela-de-inicio.md) | Tela de início em preto e vermelho, com o piloto em 3D | Aceito |
| [97](ADR-97-skills.md) | Três skills (parada de tempo, Fantasma e Pulso), uma por partida, mesma recarga no roguelike e no online, com melhorias próprias | Aceito |
| [98](ADR-98-ajuda-de-acerto-armas-e-ritmo.md) | Ajuda de acerto, armas mais fortes e partidas mais curtas | Aceito |
| [99](ADR-99-carga-em-etapas-e-custo-por-quadro.md) | Carga em etapas e menos custo por quadro | Aceito |
| [100](ADR-100-trilha-de-fogo-continua.md) | Trilha de fogo contínua, sem traço de desenho | Aceito |
| [101](ADR-101-tela-de-cartas-com-arma-em-3d.md) | Tela de cartas com a arma em 3D, símbolos e barras | Aceito |
| [102](ADR-102-bastonete-se-refaz.md) | O bastonete quebrado se refaz em 10 s, com barra | Aceito |
| [103](ADR-103-universo-torcido.md) | Universo Torcido: pista que se sobrepõe e vira a gravidade, 4º ato | Aceito |
| [104](ADR-104-regras-da-sala.md) | Mapas e regras escolhidos na sala online | Aceito |
| [105](ADR-105-ordem-dos-mapas.md) | Ordem dos mapas, round a round, na sala online | Aceito |
| [106](ADR-106-corpo-a-corpo-continuo.md) | Corpo a corpo contínuo e lança que quebra menos | Aceito (revisto pelo ADR-124) |
| [107](ADR-107-painel-de-video.md) | Painel de vídeo: níveis de qualidade, tela cheia e FPS | Aceito |
| [108](ADR-108-mira-borda-e-qualidade-padrao.md) | Mira no centro, borda que não prende e qualidade BAIXA por padrão | Aceito |
| [109](ADR-109-couraca-pela-arma.md) | Couraça pela arma na mão, tiros que perdem força e bazuca abaixo da nuke | Aceito (revisto pelo ADR-124) |
| [110](ADR-110-pose-akira-e-braco-na-arma.md) | Pose inspirada em Akira, pano sem gomos e braço que vai com a arma | Aceito |
| [111](ADR-111-piloto-em-pe.md) | Piloto de fato em pé na tela de início | Aceito |
| [112](ADR-112-moto-viva.md) | A moto e o piloto se mexem: suspensão, guidão, postura | Aceito |
| [113](ADR-113-freio-e-curva-de-fabrica.md) | O freio e as curvas dos PNEUS MACIOS viram padrão | Aceito |
| [114](ADR-114-tutorial.md) | Tutorial na tela inicial: lições, prova e duelo | Aceito |
| [115](ADR-115-o-antipoda.md) | O Antípoda: o chefe que vira a gravidade | Substituído em parte pelo ADR-169 |
| [116](ADR-116-comboio-do-blindado.md) | O Blindado em comboio: derrapa, bate no muro, espreme | Aceito |
| [117](ADR-117-configuracoes-e-icones.md) | Painel de configurações e armas em ícones | Aceito |
| [118](ADR-118-dano-por-velocidade.md) | Golpe em alta velocidade bate mais forte | Aceito |
| [119](ADR-119-papeis-do-corpo-a-corpo.md) | Papel de cada arma de golpe, e tiros mais fracos | Aceito (revisto pelo ADR-124) |
| [120](ADR-120-pilotagem-nova-e-camera-firme.md) | Pilotagem nova, derrapagem que ataca e câmera firme | Aceito (padrão pelo ADR-123) |
| [121](ADR-121-sem-direcao-por-inclinacao.md) | Fim da direção pela inclinação do celular | Aceito |
| [122](ADR-122-camera-de-ombro-e-derrapagem.md) | Câmera de ombro e derrapagem com a traseira solta | Aceito (padrão pelo ADR-123) |
| [123](ADR-123-padroes-novos-e-menu-de-quatro-modos.md) | Pilotagem e câmera novas como padrão, menu de quatro modos e submenus alinhados | Aceito |
| [124](ADR-124-equilibrio-das-armas-e-zona-que-fecha.md) | Equilíbrio das armas, giro que cansa e zona que fecha no lugar da morte súbita | Aceito |
| [125](ADR-125-direcao-fluida.md) | Direção fluida, sensibilidade e arrancada mais lenta | Aceito |
| [126](ADR-126-executavel-que-se-atualiza.md) | Executável do Windows que se atualiza sozinho | Aceito |
| [127](ADR-127-versao-automatica.md) | Versão que sobe sozinha a cada publicação | Aceito |
| [128](ADR-128-deploy-do-render-pelo-ci.md) | Servidor online atualizado pelo CI, com o Deploy Hook do Render | Aceito |
| [129](ADR-129-aviso-de-atualizacao.md) | Atualização do .exe: procura a cada minuto no menu e diz quando falha | Aceito |
| [130](ADR-130-direcional-no-celular.md) | Celular: polegar esquerdo acelera, freia e vira; fim da aceleração automática | Aceito |
| [131](ADR-131-antipoda-que-caca-e-blindado-mais-forte.md) | O Antípoda persegue e bate; o Blindado fica mais forte | Aceito |
| [132](ADR-132-mira-do-celular-igual-a-do-pc.md) | Mira do celular igual à do PC | Aceito |
| [133](ADR-133-teclas-configuraveis.md) | Teclas e botões do mouse à escolha do jogador | Aceito |
| [134](ADR-134-dados-guardados-no-aparelho.md) | Corrida e histórico guardados no aparelho | Aceito |
| [135](ADR-135-recarga-parada.md) | Pistola e escopeta completam o pente depois de 2 s sem atirar | Aceito |
| [136](ADR-136-escudo-de-choque.md) | Escudo de choque: força que cai com tempo e dano, batida pela velocidade | Aceito |
| [137](ADR-137-arremesso-do-escudo.md) | Escudo arremessado: ricocheteia e volta; guarda abre, ataque arremessa | Aceito |
| [138](ADR-138-equilibrio-e-skills.md) | Bônus somam, cartas revistas; Fantasma bate mais forte, Pulso prende a moto | Aceito |
| [139](ADR-139-classes-com-kit.md) | Cada skill vira classe: estilo próprio e kit de primária + secundária | Aceito |
| [140](ADR-140-armas-escolhidas-no-comeco.md) | Primária e secundária escolhidas antes de começar; a pesada no meio; cartas só de melhoria | Aceito |
| [141](ADR-141-melhorias-mais-variadas.md) | Troca de carta livre e sem repetição; 23 alterações que dão e cobram; mais cartas de número | Aceito |
| [142](ADR-142-granada-de-luz-besta-e-drone.md) | Granada de luz, besta de neon e drone caçador, no visual Akira; mesa com quatro pesadas | Aceito |
| [143](ADR-143-besta-a-duas-maos-granada-esfera-drone-cunha.md) | Besta a duas mãos, granada em esfera e drone em cunha | Aceito |
| [144](ADR-144-drone-de-quatro-helices-facetado.md) | Drone de quatro hélices com casco facetado | Aceito |
| [145](ADR-145-aro-da-lanca-no-centro.md) | O aro da lança fica no centro da tela, e só com a lança na mão | Aceito |
| [146](ADR-146-drone-que-evolui.md) | O drone evolui a cada carta: cinco formas, peças visíveis e uma carta dele por rodada | Aceito |
| [147](ADR-147-deploy-compara-com-a-ultima-publicacao.md) | O deploy do servidor compara com a última publicação que deu certo | Aceito |
| [148](ADR-148-drone-minimalista.md) | Drone minimalista: aço, preto e uma linha de luz; a evolução é a forma | Aceito |
| [149](ADR-149-ordem-das-cartas.md) | A ordem das cartas não muda os números, e o drone evolui em silêncio | Aceito |
| [150](ADR-150-sandbox-com-aprimoramentos.md) | Sandbox com aprimoramentos à vontade, no mapa do tutorial | Aceito |
| [151](ADR-151-granada-de-aco-que-acende-no-aperto.md) | Granada de aço que acende no aperto da mão | Aceito |
| [152](ADR-152-gravidade-e-antimateria.md) | GRAVIDADE e ANTIMATÉRIA: a granada que puxa e a que destrói | Aceito |
| [153](ADR-153-bonecos-parados-no-sandbox.md) | Bonecos parados no sandbox | Aceito |
| [154](ADR-154-rodadas-de-arma-e-gerais.md) | Duas escolhas por round (arma e geral) e ajuste das armas novas | Aceito |
| [155](ADR-155-bots-no-online.md) | Bots que jogam como jogadores no online | Aceito |
| [156](ADR-156-clarao-em-quem-esta-cego.md) | Clarão na cabeça de quem está cego | Aceito |
| [157](ADR-157-notas-de-versao.md) | Notas de versão na tela, sempre escritas | Aceito |
| [158](ADR-158-granada-por-tipos-e-sorteio-sem-sequencia.md) | Granada que muda de tipo e sorteio sem sequência | Aceito |
| [159](ADR-159-arremesso-e-preco-da-granada.md) | O arremesso da granada e o preço de olhar para ela | Aceito |
| [160](ADR-160-celular-em-pe-de-igualdade.md) | Celular em pé de igualdade com o PC | Aceito |
| [161](ADR-161-coluna-reta-em-alta-velocidade.md) | Coluna reta em alta velocidade | Aceito |
| [162](ADR-162-logo-do-estudio-e-creditos.md) | Logo do estúdio na abertura e tela de créditos | Aceito |
| [163](ADR-163-design-system-do-menu-principal.md) | O menu principal é o design system de todas as telas | Aceito |
| [164](ADR-164-linha-zero.md) | LINHA ZERO: o metrô estreito com um trem que atravessa | Aceito |
| [165](ADR-165-sandbox-em-qualquer-mapa.md) | Sandbox em qualquer mapa | Aceito |
| [166](ADR-166-tracados-livres.md) | Traçados livres: LINHA ZERO em mapa de metrô e Brejo sinuoso com passarela | Aceito |
| [167](ADR-167-blindado-em-tres-partes.md) | O Blindado em três partes que quebram, com mísseis, minas e turbina; visual novo | Aceito |
| [168](ADR-168-o-avesso.md) | O AVESSO: o chefe final é o seu reflexo | Aceito |
| [169](ADR-169-antipoda-de-sucata.md) | O Antípoda de sucata: sem gravidade, com arremesso, puxão e núcleo exposto; sorteio dos chefes dos atos 1 e 2 | Aceito |
| [170](ADR-170-vinte-lutas-e-os-sem-graca.md) | Vinte lutas: a LINHA ZERO vira o quarto ato, com a gangue Os Sem Graça | Aceito |
| [171](ADR-171-linha-zero-escura.md) | LINHA ZERO mais escura e mais degradada | Aceito |
| [172](ADR-172-paredes-de-subir.md) | Paredes de subir em trechos do Anel e da LINHA ZERO (protótipo) | Aceito (protótipo) |
| [173](ADR-173-aderencia-de-velodromo.md) | Paredes de subir: aderência contínua, como num velódromo, e sinalização | Aceito (protótipo) |
| [174](ADR-174-dificuldade-das-armas.md) | Dificuldade (fácil, média, difícil) nas cartas de arma | Aceito |
| [175](ADR-175-reto-e-reto.md) | A moto segue reto; acompanhar a pista sozinha é opção | Aceito |
| [176](ADR-176-arremesso-e-fenix.md) | Arremesso do escudo e FÊNIX mais fracos | Aceito |
| [177](ADR-177-braco-acompanha-a-mira.md) | Em primeira pessoa, o tronco gira com a mira | Aceito |
| [178](ADR-178-drone-a-vista.md) | O drone aparece para quem ele persegue | Aceito |
| [179](ADR-179-nova-mobilidade-test.md) | NOVA MOBILIDADE TEST: um campo de provas da moto, separado do jogo | Substituído pelo ADR-182 |
| [180](ADR-180-paredes-sem-setas.md) | Paredes de subir sem setas nem placas | Aceito |
| [181](ADR-181-planador-e-pvp-de-teste.md) | PLANADOR: moto sem rodas que desliza de lado, e PvP no campo de provas | Substituído pelo ADR-182 |
| [182](ADR-182-sem-rodas-no-jogo-todo.md) | Moto sem rodas no jogo todo, esquiva, trava de mira e rivais adaptados | Aceito, em parte alterado pelo ADR-183 |
| [183](ADR-183-moto-virada-para-a-mira.md) | A moto fica virada para a mira | Substituído pelo 184 |
| [184](ADR-184-casco-que-vira-trava-flexivel-e-velocidade.md) | Moto que vira com o piloto, trava flexível, esquiva seca e sensação de velocidade | Aceito |
| [185](ADR-185-turbo-na-esquiva-e-camera-solta-no-sandbox.md) | Turbo no botão da esquiva e câmera solta no sandbox | Aceito |
| [186](ADR-186-moto-de-pecas-que-reagem.md) | Moto de peças que reagem: três chassis, 32 peças, uma malha | Aceito |
| [187](ADR-187-primeira-pessoa-na-mesma-moto.md) | A primeira pessoa mostra a própria moto | Aceito |
| [188](ADR-188-a-vespera-esculpida-no-blender.md) | A Véspera, a moto esculpida no Blender | Aceito |
| [189](ADR-189-escolha-da-moto.md) | A moto escolhida antes da partida, com atributos próprios | Aceito |

## Decisões pendentes (ADRs a escrever)

Estas decisões **ainda não foram tomadas**. Elas dependem de discussão de design:

- IA dos rivais (ADR-25, M3).
- Progressão da campanha de coliseus: sequência, oponentes, melhorias (L-01, L-08) (proposta no ADR-44, M5).
- Releases desktop (Windows, Linux, macOS).
