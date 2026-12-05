extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := args[0] if args.size() > 0 else "../server/src/generated_catalog.json"
	var components: Dictionary = {}
	for cid in ComponentCatalog.get_ordered_ids():
		components[cid] = ComponentCatalog.get_def(cid)
	var challenges: Dictionary = {}
	for ch in ChallengeRegistry.get_all():
		challenges[String(ch["id"])] = ch
	var payload := {
		"ruleset_version": ScoringEngine.RULESET_VERSION,
		"components": components,
		"challenges": challenges,
		"ordered_challenge_ids": ChallengeRegistry.get_all().map(func(c: Dictionary) -> String: return String(c["id"]))
	}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		push_error("Cannot open output path: " + out_path)
		quit(1)
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	print("EXPORTED_CATALOG ok challenges=%d components=%d" % [challenges.size(), components.size()])
	quit(0)
