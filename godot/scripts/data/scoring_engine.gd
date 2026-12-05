class_name ScoringEngine
extends RefCounted

const RULESET_VERSION := "jugaad-v1.0"


static func evaluate_run(challenge: Dictionary, sim_result: Dictionary, total_cost: int) -> Dictionary:
	var completed := bool(sim_result.get("completed", false))
	var elapsed_s := float(sim_result.get("elapsed_s", 0.0))
	var intact_ratio := clampf(float(sim_result.get("intact_ratio", 0.0)), 0.0, 1.0)
	var broken_joints := int(sim_result.get("broken_joints", 0))
	var parts_used := int(sim_result.get("parts_used", 0))

	if not completed:
		return {
			"completed": false,
			"score": 0,
			"stars": 0,
			"medal": "Incomplete",
			"elapsed_s": snappedf(elapsed_s, 0.01),
			"cost": total_cost,
			"efficiency_bonus": 0,
			"speed_bonus": 0,
			"integrity_bonus": 0,
			"ruleset_version": RULESET_VERSION,
		}

	var par_time := maxf(1.0, float(challenge.get("par_time_s", 12.0)))
	var budget := maxf(1.0, float(challenge.get("budget", 100)))
	var par_cost := maxf(1.0, float(challenge.get("par_cost", budget * 0.7)))

	var base_score := 1000
	var time_factor := clampf((par_time * 1.8 - elapsed_s) / (par_time * 1.8), 0.0, 1.0)
	var speed_bonus := int(round(time_factor * 500.0))

	var cost_saving := clampf((budget - float(total_cost)) / maxf(budget * 0.65, 1.0), 0.0, 1.0)
	var efficiency_bonus := int(round(cost_saving * 600.0))

	var integrity_penalty := mini(broken_joints * 60, 240)
	var integrity_bonus := maxi(0, int(round(intact_ratio * 350.0)) - integrity_penalty)

	var total_score := base_score + speed_bonus + efficiency_bonus + integrity_bonus

	var stars := 1
	if float(total_cost) <= par_cost * 1.15 and elapsed_s <= par_time * 1.45:
		stars = 2
	if float(total_cost) <= par_cost and elapsed_s <= par_time and broken_joints == 0:
		stars = 3

	var medal := "Bronze"
	if stars == 2:
		medal = "Silver"
	elif stars == 3 and total_score >= 2050:
		medal = "Jugaad Master"
	elif stars == 3:
		medal = "Gold"

	return {
		"completed": true,
		"score": total_score,
		"stars": stars,
		"medal": medal,
		"elapsed_s": snappedf(elapsed_s, 0.01),
		"cost": total_cost,
		"parts_used": parts_used,
		"efficiency_bonus": efficiency_bonus,
		"speed_bonus": speed_bonus,
		"integrity_bonus": integrity_bonus,
		"ruleset_version": RULESET_VERSION,
	}


static func format_share_summary(challenge: Dictionary, bp: BlueprintModel, score_res: Dictionary) -> String:
	var title := String(challenge.get("title", bp.challenge_id))
	var medal := String(score_res.get("medal", "Incomplete"))
	var score := int(score_res.get("score", 0))
	var elapsed := float(score_res.get("elapsed_s", 0.0))
	var cost := int(score_res.get("cost", bp.compute_total_cost()))
	return "JUGAAD — %s | %s (%d pts) in %.2fs using %d parts (Cost %d) | Blueprint #%s" % [
		title,
		medal,
		score,
		elapsed,
		bp.parts.size() + bp.links.size(),
		cost,
		bp.canonical_hash().left(8)
	]
