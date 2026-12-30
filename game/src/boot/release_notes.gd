class_name ReleaseNotes
extends RefCounted
## O que mudou em cada versão, para quem joga (ADR-157). Toda publicação ganha uma entrada no topo, com o número
## que ela vai ter: o CI recusa o PR sem isso. Frases curtas, sem termos de código.

const ALL: Array[Dictionary] = [
	{"v": "0.7.41", "title": "GARAGEM", "lines": [
		"Agora você escolhe a moto antes de cada partida, logo depois da classe: no roguelike, no online e no sandbox.",
		"LEÃO é a de sempre, equilibrada. ESTRELA corre mais e o turbo dura mais, mas demora a embalar e aguenta menos. JAVALI arranca forte e aguenta mais, mas corre menos e a esquiva demora.",
		"A tela mostra cada uma em 3D, com velocidade, aceleração, turbo, esquiva e vida comparadas com a LEÃO. Aponte para uma moto e ela liga o turbo.",
		"No online, todos veem a moto que você escolheu, na cor do seu lugar na sala. No fim da partida dá para trocar antes da revanche.",
	]},
	{"v": "0.7.40", "title": "VÉSPERA", "lines": [
		"As motos têm um corpo novo, esculpido à mão no Blender por um amigo do time: a Véspera. O LEÃO é ela inteira; ESTRELA e JAVALI usam o corpo dela com a cara de cada um.",
		"Cada modelo tem os seus motores: quatro jatos no LEÃO, dois enormes na ESTRELA e seis canos no JAVALI.",
		"Tudo continua reagindo. No turbo, o tanque abre no meio e mostra a brasa; no freio, o bico abre e as guelras sobem.",
		"Moto batida quebra mais: até sete peças caem, das placas do lado a metade do tanque, e a tinta risca, descasca e queima.",
		"Painel novo na primeira pessoa, com velocímetro e giro de verdade ao lado das barras de vida.",
	]},
	{"v": "0.7.39", "title": "DENTRO DA MÁQUINA", "lines": [
		"A primeira pessoa agora mostra a sua moto de verdade: o mesmo modelo, as mesmas cores e as mesmas peças que os outros veem.",
		"No freio, as bochechas da moto sobem dos dois lados do para-brisa. Ao acelerar, as ombreiras recuam; no turbo, abrem e mostram a brasa.",
		"Chapa que cai sai voando na sua frente, e continua faltando quando você troca de visão.",
		"No online, a moto, as mangas e a lança têm as cores do seu lugar na sala também na primeira pessoa.",
		"Leão, estrela e javali pintados no tanque.",
	]},
	{"v": "0.7.38", "title": "MÁQUINAS NOVAS", "lines": [
		"Todas as motos foram redesenhadas, em três modelos: LEÃO, a sua, ESTRELA e JAVALI. Rivais, chefes e jogadores online usam os três.",
		"Elas são feitas de peças que se mexem. Ao acelerar, as carcaças abrem e descobrem as turbinas; no turbo, abre tudo e acende o fogo do meio; ao soltar, o radiador sobe e solta vapor.",
		"No freio, o queixo e as aletas abrem e os foguetes da frente disparam. De lado, quem empurra são os jatos do outro lado.",
		"Golpes fazem tremer as chapas do lado atingido. Moto muito batida vai perdendo chapas.",
		"O painel da primeira pessoa acompanha o desenho novo, com peças que reagem à sua frente. Os retrovisores saíram.",
	]},
	{"v": "0.7.37", "title": "TURBO", "lines": [
		"Segure o botão da esquiva para ligar o turbo: a moto corre mais, para qualquer lado, e a carga vai sendo gasta aos poucos. Solte quando quiser.",
		"Um toque rápido continua sendo a esquiva, que gasta a carga toda. Só ela deixa você intocável.",
		"No sandbox há uma opção nova, CÂMERA SOLTA (tecla C): o mouse só olha e aponta, a moto segue o WASD, e o piloto vira o corpo para atirar para o lado ou para trás.",
	]},
	{"v": "0.7.36", "title": "PÉ NA TÁBUA", "lines": [
		"A moto arranca mais forte e, segurando para a frente, embala acima da máxima. Em alta, as beiras da tela borram e passam riscos de vento.",
		"A esquiva ficou bem mais rápida e vai mais longe, com rastro de vento. Para a frente, ela ainda dá um impulso que dura um instante.",
		"Moto e piloto viram juntos para onde você anda, e voltam para a mira na hora em que você ataca.",
		"A trava de mira ficou solta: ela mantém o rival por perto, e você escolhe onde acertar. Com arma de tiro é preciso acompanhar o alvo; de perto dá para subir até a cabeça.",
		"Sensibilidade da mira nas configurações, de 20% a 300%.",
		"20% mais vida para você, para os pilotos rivais e para os bots. Os chefes não mudaram.",
	]},
	{"v": "0.7.35", "title": "DE FRENTE PARA A MIRA", "lines": [
		"A moto voltou a apontar para onde você mira. Andar de lado e de ré não vira mais ela.",
		"Esquiva, trava de mira e teclas não mudaram.",
	]},
	{"v": "0.7.34", "title": "SEM RODAS", "lines": [
		"A moto que flutua agora é a do jogo todo: ela anda para qualquer lado sem perder a mira. O casco aponta para onde você anda.",
		"ESPAÇO é a esquiva: salta para o lado em que você anda, ou para a frente. Você fica branco e nada te acerta por um instante. Recarrega em 3 segundos.",
		"F trava a mira num rival. Puxe o mouse para passar para outro, aperte de novo para soltar.",
		"A habilidade foi para o E, e aparar para o Q.",
		"No celular, o polegar esquerdo anda para todos os lados. Esquiva e trava de mira têm botões próprios.",
		"Rivais, bots e chefes pilotam do mesmo jeito: rodeiam, passam de lado e esquivam. O Blindado continua com rodas.",
		"NOVA MOBILIDADE TEST saiu do menu. O tutorial ensina a pilotagem nova.",
	]},
	{"v": "0.7.33", "title": "PLANADOR", "lines": [
		"Em NOVA MOBILIDADE TEST há uma moto nova, sem rodas: o nariz segue o mouse, e A e D deslizam de lado sem virar. Espaço dá um impulso.",
		"O teste ganhou PVP: até 4 pessoas numa arena com blocos para se esconder. Partida rápida ou sala com código.",
		"Quem cria a sala escolhe a moto e o ajuste, e todos jogam com o mesmo.",
		"As motos das lutas não mudaram.",
	]},
	{"v": "0.7.32", "title": "PAREDES LIMPAS", "lines": [
		"Saíram as setas e as placas das paredes em que dá para andar, no Anel e na LINHA ZERO. As luzes e a borda rosa continuam.",
	]},
	{"v": "0.7.31", "title": "NOVA MOBILIDADE TEST", "lines": [
		"Item novo no menu: um campo aberto para testar outros jeitos de a moto andar. É só um teste: a moto das lutas não mudou.",
		"Três motos para comparar com as teclas 1, 2 e 3: ATUAL, PESADA e VÉSPERA.",
		"Em AJUSTES dá para mudar cada número, ver os testes e copiar um código com o seu ajuste para mandar a alguém.",
	]},
	{"v": "0.7.30", "title": "DRONE À VISTA", "lines": [
		"O drone que persegue você agora aparece maior e com um clarão vermelho atrás.",
		"Quatro cantos na tela mostram a área em que uma bala o derruba. Eles piscam em branco quando você acerta.",
		"Fora da sua visão, uma seta na borda aponta para ele.",
		"Força, vida e bateria do drone não mudaram. Um golpe de perto também o derruba.",
	]},
	{"v": "0.7.29", "title": "RETO É RETO", "lines": [
		"A moto não cola mais na pista: soltou a direção, ela segue reto, e a curva é você quem faz.",
		"Prefere como era? CONFIGURAÇÕES > CURVA DA PISTA: LIVRE, COM AJUDA ou AUTOMÁTICA.",
		"Em primeira pessoa, o braço e a arma de tiro acompanham a mira para os dois lados.",
		"Escudo: o arremesso aprimorado perdeu força. DISCO AFIADO +20%, TABELA +10% por ricochete, LANÇADOR +35%. A batida não perdeu nada.",
		"FÊNIX: levanta com 25% de vida, sem fúria de brinde, e a explosão empurra mais do que fere.",
	]},
	{"v": "0.7.28", "title": "DA MAIS FÁCIL À MAIS DIFÍCIL", "lines": [
		"As armas aparecem em ordem de dificuldade em cada escolha. A recomendada da sua classe continua em primeiro.",
	]},
	{"v": "0.7.27", "title": "DIFICULDADE DAS ARMAS", "lines": [
		"Cada carta de arma mostra se ela é FÁCIL, MÉDIA ou DIFÍCIL de usar, com três traços no alto.",
		"A dificuldade fala de mira e de tempo certo, não de força.",
	]},
	{"v": "0.7.26", "title": "A PAREDE QUE FALTAVA", "lines": [
		"No Anel, a moto subia por cima da torcida: a parede existia, mas o jogo esquecia de desenhar. Agora ela aparece, com as luzes, as setas no asfalto e as placas.",
		"Saíram da tela o marcador e os avisos de parede: agora quem avisa é a própria parede.",
	]},
	{"v": "0.7.25", "title": "PAREDES, DE NOVO", "lines": [
		"A moto não despenca mais da parede. Quanto mais rápido, mais alto ela se segura; perdendo embalo, desce rolando até o chão.",
		"O freio na parede só freia. Ele não joga mais você para fora.",
		"Agora dá para ver a parede: painel escuro com luzes, faixa de setas no asfalto 60 metros antes e uma placa em cada ponta.",
		"Um marcador na tela mostra onde está a próxima parede e quantos metros faltam.",
		"As setas do painel acendem até a altura que a sua velocidade segura.",
	]},
	{"v": "0.7.24", "title": "PAREDES (PROTÓTIPO)", "lines": [
		"Agora dá para andar pelas paredes em alguns trechos do Anel e da LINHA ZERO. Procure as setas ciano e a borda rosa.",
		"Precisa de velocidade: acima de 100 km/h é só virar para a parede. Devagar demais, a moto escorrega de volta.",
		"Lá em cima, o freio salta da parede e joga você sobre a pista, sem perder o embalo.",
		"Às vezes a esfera de boost aparece no alto da parede.",
		"Os rivais também sobem, e vão atrás de você. O Blindado e o Antípoda são pesados demais.",
		"É um teste: conte o que achou antes de a gente levar para os outros mapas.",
	]},
	{"v": "0.7.23", "title": "OS SEM GRAÇA", "lines": [
		"A corrida agora tem 20 lutas. A LINHA ZERO é o quarto ato, antes do Universo Torcido.",
		"Chefe novo: Os Sem Graça, uma gangue de palhaços punk ciborgues. São seis, três de cada vez. Derrube todos para vencer.",
		"Todos batem de bastão. Alguns também atiram de pistola ou escopeta, e outros deixam fogo na pista.",
		"O trem derruba palhaço também.",
		"LINHA ZERO mais escura e destruída: lâmpadas falhando, teto caindo e luz de emergência. Vermelho continua sendo o aviso do trem.",
		"Quem tinha uma corrida parada continua no mesmo ato.",
	]},
	{"v": "0.7.22", "title": "O AVESSO", "lines": [
		"Novo chefe final no Universo Torcido: O AVESSO, o seu reflexo. Ele mergulha no asfalto; o rasgo vermelho mostra onde vai sair.",
		"Na segunda fase ele copia a sua arma física. No fim, são dois: só o verdadeiro tem sombra. Apare e ele cai sem guarda à sua frente.",
		"O ANTÍPODA virou sucata: enferrujado, mais rápido e sem mexer na gravidade.",
		"Ele bate em série, arremessa um machado que volta e puxa você para perto. Aparar interrompe tudo.",
		"Na metade da vida ele joga a própria moto em você, segue a pé e deixa o núcleo exposto.",
		"Os chefes dos dois primeiros atos agora saem de quatro: Aríete, Rainha, Antípoda e Tung Tung Tung Sahur. O Antípoda também entra na Caçada.",
	]},
	{"v": "0.7.21", "title": "O NOVO BLINDADO", "lines": [
		"O Blindado foi redesenhado do zero: aço facetado, luz de ponta a ponta e armas escondidas na lataria.",
		"Ele tem mais vida e três partes que quebram: limpa-trilho, blindagem e torre. Sem a blindagem, o núcleo vermelho fica à mostra e todo golpe dói mais.",
		"Mísseis: saia dos círculos vermelhos no chão. Minas: cuidado ao colar na traseira dele.",
		"Turbina: quando os jatos acenderem, saia da linha.",
		"A metralhadora não para mais durante as manobras.",
	]},
	{"v": "0.7.20", "title": "NOVOS TRAÇADOS", "lines": [
		"LINHA ZERO redesenhada como um mapa de metrô: cantos fechados, estação fora do centro, cruzamento, sala de máquinas e seis entradas de túnel.",
		"O trem agora corta duas linhas diferentes. Luz vermelha: saia do trilho.",
		"O BREJO virou uma estrada sinuosa entre lagoas, com curvas para os dois lados.",
		"A PASSARELA corta o Brejo ao meio por tábuas estreitas, sem proteção. Quem erra cai na água e perde vida.",
		"Por dentro da curva o caminho ficou mais curto.",
	]},
	{"v": "0.7.19", "title": "SANDBOX EM QUALQUER MAPA", "lines": [
		"O botão MAPA, nos aprimoramentos do sandbox, agora abre a lista com todos os mapas. Seus aprimoramentos continuam ligados.",
	]},
	{"v": "0.7.18", "title": "CONVITE NO TECLADO", "lines": [
		"Quem abre um link de convite e escolhe a classe pelo teclado agora entra na sala do amigo, e não em outra partida.",
	]},
	{"v": "0.7.17", "title": "LINHA ZERO", "lines": [
		"Mapa novo: um metrô abandonado, estreito e pichado. Corredor em círculo, dois túneis em cruz e uma estação no meio.",
		"De tempos em tempos um trem corta um dos túneis e derruba quem estiver no trilho. Quando a luz ficar vermelha, saia.",
		"Empurrou alguém para a frente do trem? O abate é seu.",
		"As paredes seguram tiros e explosões. É mapa de luta de perto.",
		"Jogue no duelo e na arena online, contra bots e no sandbox (botão MAPA).",
	]},
	{"v": "0.7.16", "title": "CORNO GAMES", "lines": [
		"A logo do estúdio aparece quando o jogo abre. Um toque ou uma tecla pula.",
		"Tela de créditos, no rodapé do menu.",
	]},
	{"v": "0.7.15", "title": "COLUNA RETA", "lines": [
		"O piloto não entorta mais as costas em alta velocidade, nem ao mirar para os lados.",
	]},
	{"v": "0.7.14", "title": "MIRA NA SUA MÃO", "lines": [
		"Celular: a mira automática acabou. Arraste o polegar direito para mirar, como no mouse.",
		"Celular: botão vermelho ataca, botão ciano apara e mira. Deslizar para cima não apara mais.",
		"Celular: os números da campanha agora são os mesmos do PC. Ficou mais difícil.",
		"Celular: no treino, todas as armas podem ser escolhidas, em duas colunas.",
		"Granada: arremesso novo, rastro de luz no ar e estouro mais forte. Olhar para a sua própria cega por um instante.",
	]},
	{"v": "0.7.13", "title": "GRANADA QUE MUDA DE TIPO", "lines": [
		"Cada carta da granada muda o tipo e a cor dela, e o que cada carta dá continua valendo. São 9 tipos.",
		"A granada agora quica e estoura logo depois da primeira batida. Jogue no chão ou na parede perto do rival.",
		"ANTIMATÉRIA pode sair no primeiro round. Sozinha ela fere; com mais uma carta de ouro, ou duas de prata, destrói.",
		"Online: a chance de prismática é a mesma em todo round, e a carta de arma traz sempre uma de cada arma sua.",
		"O drone muda de forma pela raridade das cartas dele. Uma prismática já traz o drone completo.",
	]},
	{"v": "0.7.12", "title": "BOTS NO ONLINE", "lines": [
		"CONTRA BOTS, no menu online: duelo, arena ou caçada com bots que jogam com as mesmas regras que você.",
		"Na sua sala, toque num lugar vazio para pôr um bot e no nome dele para tirar.",
		"Rival cego agora tem um clarão na cabeça até voltar a enxergar.",
		"Esta tela: as novidades aparecem depois de cada atualização e ficam no número da versão, no menu.",
	]},
	{"v": "0.7.11", "title": "DUAS ESCOLHAS POR ROUND", "lines": [
		"Online: cada round dá uma carta de arma e uma geral. Cada arma chega a 2 cartas, no máximo.",
		"Roguelike: arma e geral se alternam. Vencer um chefe dá as duas.",
		"Granada: cega por 2,5 s e volta em 9 s. Quem volta a enxergar fica 3 s protegido.",
		"ANTIMATÉRIA: pede só uma carta de granada, mas o buraco negro é menor e avisa por mais tempo.",
		"Drone, CANO DUPLO e QUATRO CANOS mais fracos.",
	]},
]
const SHOWN := 3  ## versões na tela depois de atualizar
const PATH := "user://settings.cfg"


## As que este jogador ainda não viu, já marcadas como vistas. Quem abre o jogo pela primeira vez não vê nenhuma.
static func take_unseen(path: String = PATH) -> Array[Dictionary]:
	var config := ConfigFile.new()
	var played := config.load(path) == OK
	var seen := str(config.get_value("notes", "seen", ""))
	if seen == ALL[0].v:
		return []
	config.set_value("notes", "seen", ALL[0].v)
	config.save(path)
	var out: Array[Dictionary] = []
	if played:
		for note in ALL:
			if note.v == seen or out.size() >= SHOWN:
				break
			out.append(note)
	return out
