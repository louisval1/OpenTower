extends SceneTree
## CLI: godot --headless --path . -s res://tools/balance/run_balance.gd -- --strategy=office --seed=20261217 \
##     --quarters=14 --out=/tmp/bal [--wall=1500] [--variant=name] [--event_rate_scale=0.0]
## Exit code 0 on a finished run, 2 on bad arguments.


func _init() -> void:
	var opts: Dictionary = {"strategy": "office", "seed": "20261217", "quarters": "14", "out": "/tmp/bal", "wall": "0", "variant": ""}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			opts[kv[0]] = kv[1]
	var strat: BalanceStrategy = BalanceStrategy.create(str(opts["strategy"]))
	if strat == null:
		push_error("unknown strategy %s" % opts["strategy"])
		quit(2)
		return
	BalanceRunner.variant = str(opts["variant"])
	BalanceRunner.event_rate_scale = float(opts["event_rate_scale"]) if opts.has("event_rate_scale") else NAN
	var runner := BalanceRunner.new()
	var summary: Dictionary = runner.run(strat, int(opts["seed"]), int(opts["quarters"]), str(opts["out"]),
			float(opts["wall"]))
	print("[balance] summary ", JSON.stringify(summary))
	quit(0)
