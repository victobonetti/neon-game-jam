class_name BikeCard
extends ChoiceCard
## A carta de uma moto (ADR-189): o modelo em 3D, o que ela é e seis barras, com um risco creme onde está a LEÃO.

const STAGE := ART

var bike: StringName


static func of(i: int, id: StringName, p_run: CampaignRun) -> BikeCard:
	var card := BikeCard.new()
	card.index = i
	card.bike = id
	card.data = BikeCatalog.DATA[id]
	card.run = p_run
	card._setup()
	return card


func _setup() -> void:
	_frame()
	color = data.color
	art = STAGE
	best = BikeCatalog.FOR_CLASS[run.skill] == bike
	showcase = BikeShowcase.of(bike)
	showcase.wait = index + 1
	_stage()
	if best:
		_tag_best()
	elif BikeCatalog.chosen == bike:
		tag("SUA ÚLTIMA ESCOLHA", TitleFrame.PANEL, TitleLogo.CREAM)
	var body := _body()
	_text(body, data.name, 13, CREAM)
	_text(body, data.desc, 8, Color(CREAM, 0.72))
	for line in BikeCatalog.lines(bike, run):
		var bar := Row.new()
		bar.label = line.label
		bar.value = line.text
		bar.part = line.part
		bar.mark = line.mark
		bar.ink = CREAM if is_equal_approx(line.ratio, 1.0) else (GOOD if line.ratio > 1.0 else BAD)
		body.add_child(bar)


func _heads() -> Array:
	return ["MOTO %s" % data.kind, "", CREAM]


func _process(delta: float) -> void:
	super(delta)
	(showcase as BikeShowcase).lit = is_hovered() or has_focus()
