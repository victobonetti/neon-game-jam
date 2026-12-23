class_name MobileAssist
extends RefCounted
## Ajuda do celular (ADR-57, ADR-58): no toque é mais difícil mirar, desviar e aparar, então o jogo
## "rouba" um pouco a favor de quem joga assim. Só o jogador (lutador 0) é ajudado; os rivais
## ficam um pouco mais lentos para atirar e mirar. No PC e no controle a ajuda é a do
## `AimHelp` (ADR-98); aqui ela é maior.

const DAMAGE_IN := 0.42  ## dano que o jogador recebe × isso
const DAMAGE_OUT := 1.1  ## dano que o jogador causa × isso
const PARRY_BONUS := 0.1  ## s a mais na janela da aparada perfeita
const UNSEAT := 0.6  ## força dos golpes que arrancam o jogador da moto × isso
const TELEGRAPH := 1.35  ## laser dos rivais antes do tiro × isso (mais tempo para desviar)
const TRACK_LAG := 1.6  ## atraso da mira dos rivais × isso (desviar de lado funciona mais)
const AI_LANCE_ASSIST := 0.6  ## correção do braço dos rivais × isso
const FOCUS_GAIN := 1.25  ## recarga da skill × isso (ADR-97)
const FOCUS_DRAIN := 0.7  ## gasto da parada de tempo × isso
## Acertar (ADR-58).
const LANCE_REACH := 0.42  ## m que capacete, peito, braços e moto do rival crescem para a sua lança
const SHOT_REACH := 0.5  ## m que crescem para as suas balas e foguetes
const LANCE_ASSIST := 1.8  ## correção lateral do ímã na sua lança × isso
const GUN_SPREAD := 0.25  ## erro dos seus tiros × isso


## Aplica a ajuda nas regras da luta e no lutador do jogador. Chamar uma vez por luta.
static func apply(rules: JoustRules, player: Object) -> void:
	rules.gun_telegraph *= TELEGRAPH
	rules.gun_track_lag *= TRACK_LAG
	rules.ai_lance_assist *= AI_LANCE_ASSIST
	rules.skill_charge_scale *= FOCUS_GAIN
	rules.focus_drain_per_second *= FOCUS_DRAIN
	rules.lance_assist *= LANCE_ASSIST
	rules.player_gun_spread *= GUN_SPREAD
	player.set("assist_in", DAMAGE_IN)
	player.set("assist_out", DAMAGE_OUT)
	player.set("assist_parry", PARRY_BONUS)
	player.set("assist_unseat", UNSEAT)
	player.set("assist_reach", LANCE_REACH)
	player.set("assist_shot_reach", SHOT_REACH)
