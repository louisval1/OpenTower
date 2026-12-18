class_name BalanceRunner
extends RefCounted
## Runs one (strategy, seed) session headlessly and writes quarters.csv, summary.json and verdict.csv
## under <out>/<run_id>/. Steps Simulation.step_minute() directly; the bot acts once per day at 00:00 (before
## the minute-0 step, the same staging the tier-3 test uses). Quarter numbers follow BalanceBands (the raw
## `quarter_settled` argument, 0-indexed).

const CONFIG_PATH: String = "res://tools/balance/balance_config.json"
const DIAG_HEADER: String = "q,def_id,n,green,amber,red,grey,mean_stress,mean_service,wait_min,long_stress,crowd_stress,failed_trips"
const VERDICT_HEADER: String = "strategy,seed,tier,award_q,band_lo,band_hi,verdict,delta_q"

var cfg: Dictionary = {}
var bands: BalanceBands
var rows: Array[Dictionary] = []
var diag_lines: PackedStringArray = PackedStringArray([DIAG_HEADER])
## Optional test/observer hook, called with the 1-based count of quarters after each per-quarter flush.
var on_quarter_flushed: Callable = Callable()

var _stop: String = ""
var _neg_streak: int = 0
var _max_neg_streak: int = 0
var _min_funds: int = 0
var _peak_pop: int = 0
var _wall_ms: Array[int] = []
var _q_start_ms: int = 0
var _money_streak: int = 0
var _out_dir: String = ""
var _run_dir: String = ""
var _cols: Array[String] = []
var _summary: Dictionary = {}
var _strategy: BalanceStrategy = null
var _t0_ms: int = 0
var _diag_flushed: int = 1


## Loads tools/balance/balance_config.json (empty dictionary on failure).
static func load_config(path: String = CONFIG_PATH) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


## Name of the `variants` entry of the config merged over the base keys by run() ("" = none); set by run_balance.gd.
static var variant: String = ""
## Optional event_rate_scale override for the next run; NAN (default) leaves the sim event config untouched.
static var event_rate_scale: float = NAN


## Returns `p_cfg` with the keys of `p_cfg["variants"][name]` laid over it (run-009 lift variants).
static func apply_variant(p_cfg: Dictionary, name: String) -> Dictionary:
	var out: Dictionary = p_cfg.duplicate()
	if name != "" and p_cfg.has("variants") and (p_cfg["variants"] as Dictionary).has(name):
		out.merge(((p_cfg["variants"] as Dictionary)[name]) as Dictionary, true)
	elif name != "":
		push_error("BalanceRunner: unknown variant %s" % name)
	return out


## First 8 hex chars of SHA-1 over the three data files plus the seed override.
static func data_hash(p_cfg: Dictionary, seed_value: int) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA1)
	var d: Dictionary = p_cfg["data"] as Dictionary
	for k: String in ["catalog", "simulation", "prestige"]:
		ctx.update(FileAccess.get_file_as_bytes(str(d[k])))
	ctx.update(("seed=%d" % seed_value).to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 8)


## True when `out_dir` may be written: "" (no output), or a path outside res:// and outside the project tree
## (so assets/, design/ and src/ can never be written). `..` segments are resolved before the check.
static func is_output_path_allowed(out_dir: String) -> bool:
	if out_dir == "":
		return true
	var p: String = out_dir.simplify_path()
	if p.begins_with("res://") or p == "res:":
		return false
	var root: String = ProjectSettings.globalize_path("res://").simplify_path().rstrip("/")
	var g: String = ProjectSettings.globalize_path(p).simplify_path().rstrip("/")
	return not (g == root or g.begins_with(root + "/"))


## Plays `quarters` quarters (or until the run ends) and writes the files; returns the summary dictionary.
## `wall_limit_s` <= 0 uses the config limit. Pass out_dir "" to skip writing.
## An out_dir inside the project (see is_output_path_allowed) is refused: error pushed, nothing runs,
## end_reason "output_refused".
func run(strategy: BalanceStrategy, seed_value: int, quarters: int, out_dir: String, wall_limit_s: float = 0.0) -> Dictionary:
	if not is_output_path_allowed(out_dir):
		push_error("BalanceRunner: refusing output path inside the project: %s" % out_dir)
		return {"end_reason": "output_refused", "quarters_run": 0, "out_dir": out_dir}
	cfg = load_config()
	cfg = apply_variant(cfg, variant)
	bands = BalanceBands.from_config(cfg["bands"] as Dictionary)
	var t0: int = Time.get_ticks_msec()
	var hash8: String = data_hash(cfg, seed_value)
	var run_id: String = "%s_s%d_%s" % [strategy.id(), seed_value, hash8]
	var summary: Dictionary = {"run_id": run_id, "strategy": strategy.id(), "seed": seed_value, "data_hash": hash8}
	if not strategy.is_implemented():
		summary["end_reason"] = "not_implemented"
		summary["quarters_run"] = 0
		summary["awards"] = {}
		summary["verdicts"] = {}
		_write_files(out_dir, run_id, summary, [] as Array[String])
		return summary
	var s: BalanceSession = BalanceSession.create(seed_value, cfg)
	if not is_nan(event_rate_scale):
		s.set_event_rate_scale(event_rate_scale)
	s.set_rebuildable(strategy.rebuildable_ids())
	_out_dir = out_dir
	_strategy = strategy
	_summary = summary
	_t0_ms = t0
	_cols = _columns(s)
	if out_dir != "":
		_run_dir = out_dir.path_join(run_id)
		DirAccess.make_dir_recursive_absolute(_run_dir)
		_write(_run_dir.path_join("quarters.csv"), BalanceMetrics.header(_cols) + "\n")
		_write(_run_dir.path_join("diag.csv"), DIAG_HEADER + "\n")
	var limit: float = wall_limit_s if wall_limit_s > 0.0 else float(cfg["wall_limit_run_s"])
	var qlen: int = s.sim.config.days_per_quarter * s.sim.config.minutes_per_day
	var mpd: int = s.sim.config.minutes_per_day
	var peaks: Array[int] = []
	for pm: Variant in (cfg["peak_sample_minutes"] as Array):
		peaks.append(int(pm))
	s.sim.quarter_settled.connect(_on_quarter.bind(s))
	_q_start_ms = Time.get_ticks_msec()
	var total: int = mini(quarters, int(cfg["max_quarters"])) * qlen
	var end_reason: String = "complete"
	for i: int in range(total):
		var mod: int = i % mpd
		if mod == 0:
			if float(Time.get_ticks_msec() - t0) / 1000.0 > limit:
				end_reason = "timeout"
				break
			strategy.act(s)
		elif peaks.has(mod):
			s.sample_waits()
		s.sim.step_minute()
		if _stop != "":
			end_reason = _stop
			break
	summary["end_reason"] = end_reason
	_finish_summary(summary, s, strategy, (Time.get_ticks_msec() - t0) / 1000.0, end_reason)
	var cols: Array[String] = _columns(s)
	_write_files(out_dir, run_id, summary, cols)
	return summary


func _columns(s: BalanceSession) -> Array[String]:
	var ids: Array[String] = []
	for d: FacilityDef in s.model.catalog.all_defs():
		if not d.is_structure():
			ids.append(d.id)
	return BalanceMetrics.columns(ids)


func _on_quarter(quarter: int, ledger: Ledger, s: BalanceSession) -> void:
	var row: Dictionary = s.sample_quarter(quarter, ledger)
	_diag_quarter(quarter, s)
	rows.append(row)
	var now: int = Time.get_ticks_msec()
	_wall_ms.append(now - _q_start_ms)
	_q_start_ms = now
	_peak_pop = maxi(_peak_pop, int(row["population"]))
	_min_funds = mini(_min_funds, s.model.funds)
	_neg_streak = _neg_streak + 1 if s.model.funds < 0 else 0
	_max_neg_streak = maxi(_max_neg_streak, _neg_streak)
	_money_streak = _money_streak + 1 if s.model.funds < s.reserve_cash() else 0
	var tier: int = s.sim.tier()
	if _neg_streak >= int(cfg["bankrupt_negative_quarters"]):
		_stop = "bankrupt"
	elif tier >= int(cfg["tier_cap"]):
		# Past the cap the run goes on until the Landmark stands (or --quarters / --wall / bankruptcy ends it).
		if s.sim.tier_state.landmark_achieved:
			_stop = "landmark"
	else:
		var b: Dictionary = bands.band(tier + 1)
		if not b.is_empty() and BalanceMetrics.report_quarter(quarter) >= int(b["stuck_q"]):
			_stop = "stuck"
	_flush_quarter(s)
	print("[balance] q=%d tier=%d pop=%d funds=%d floors=%d wall=%dms" % [BalanceMetrics.report_quarter(quarter),
			tier, int(row["population"]), s.model.funds, s.working_floor, _wall_ms.back()])


## Appends this quarter's quarters.csv / diag.csv rows (opened, flushed, closed) and rewrites the partial
## summary.json (end_reason "running") and verdict.csv. The final _write_files replaces all four.
func _flush_quarter(s: BalanceSession) -> void:
	if _out_dir == "":
		return
	_append(_run_dir.path_join("quarters.csv"), BalanceMetrics.row_line(_cols, rows.back()) + "\n")
	var fresh: PackedStringArray = diag_lines.slice(_diag_flushed)
	_diag_flushed = diag_lines.size()
	if not fresh.is_empty():
		_append(_run_dir.path_join("diag.csv"), "\n".join(fresh) + "\n")
	var partial: Dictionary = _summary.duplicate()
	partial["end_reason"] = "running"
	_finish_summary(partial, s, _strategy, float(Time.get_ticks_msec() - _t0_ms) / 1000.0, "running")
	_write(_run_dir.path_join("summary.json"), JSON.stringify(partial, "\t"))
	_write(_run_dir.path_join("verdict.csv"), verdict_text(partial))
	if on_quarter_flushed.is_valid():
		on_quarter_flushed.call(rows.size())


## Per facility-def grade counts and stress-cause totals of the quarter just settled (diag.csv).
func _diag_quarter(quarter: int, s: BalanceSession) -> void:
	var agg: Dictionary = {}
	for k: Variant in s.sim._states:
		var fs: FacilityState = s.sim._states[k] as FacilityState
		var a: Array = agg.get(fs.def_id, [0, 0, 0, 0, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]) as Array
		a[0] += 1
		match fs.grade:
			FacilityState.Grade.GREEN: a[1] += 1
			FacilityState.Grade.AMBER: a[2] += 1
			FacilityState.Grade.RED: a[3] += 1
			_: a[4] += 1
		if fs.grade != FacilityState.Grade.GREY:
			a[5] += fs.last_stress_avg
			a[6] += fs.last_service
		a[7] += float(fs.last_causes.get("wait_minutes", 0.0))
		a[8] += float(fs.last_causes.get("long_stress", 0.0))
		a[9] += float(fs.last_causes.get("crowd_stress", 0.0))
		a[10] += float(fs.last_causes.get("failed_trips", 0))
		agg[fs.def_id] = a
	for id: String in agg:
		var a: Array = agg[id]
		var rated: float = maxf(float(a[1] + a[2] + a[3]), 1.0)
		diag_lines.append("%d,%s,%d,%d,%d,%d,%d,%.1f,%.3f,%.0f,%.0f,%.0f,%d" % [BalanceMetrics.report_quarter(quarter),
				id, a[0], a[1], a[2], a[3], a[4], a[5] / rated, a[6] / rated, a[7], a[8], a[9], int(a[10])])


## Largest relative shortfall among unmet gates of the next tier (spec 4.2 stuck classifier).
func stuck_cause(s: BalanceSession) -> String:
	if _money_streak >= 8:
		return "money"
	var prog: Dictionary = s.sim.tier_progress()
	var worst: float = -1.0
	var cause: String = ""
	for r: Dictionary in (prog["rows"] as Array):
		if bool(r["met"]):
			continue
		var gap: float = 1.0
		if not bool(r["na"]):
			gap = absf(float(r["target"]) - float(r["current"])) / maxf(absf(float(r["target"])), 1.0)
		if gap > worst:
			worst = gap
			cause = str(r["id"])
	return cause


func _finish_summary(summary: Dictionary, s: BalanceSession, strategy: BalanceStrategy, wall_s: float,
		end_reason: String) -> void:
	var last_q: int = int(rows.back()["q"]) if not rows.is_empty() else -1
	var awards: Dictionary = {}
	var firsts: Dictionary = {}
	for t: Variant in s.sim.tier_state.awarded_quarter:
		awards[str(t)] = int(s.sim.tier_state.awarded_quarter[t])
	for h: Dictionary in s.sim.tier_state.history:
		var row: PrestigeConfig.Row = s.sim.prestige.row_for(int(h["target_tier"]))
		if row != null and float(h["size"]) >= row.size and not firsts.has(str(row.tier)):
			firsts[str(row.tier)] = int(h["quarter"])
	var verdicts: Dictionary = {}
	var cap: int = int(cfg["tier_cap"])
	for tier: int in range(2, cap + 2):
		var implemented: bool = tier <= cap
		var award: int = int(awards.get(str(tier), BalanceBands.NOT_AWARDED))
		var v: String = bands.verdict(tier, award, last_q, implemented)
		if v == "incomplete" and end_reason == "timeout":
			v = "incomplete"
		verdicts[str(tier)] = v
	summary["quarters_run"] = rows.size()
	summary["awards"] = awards
	summary["first_size_met_q"] = firsts
	summary["peak_population"] = _peak_pop
	summary["min_funds"] = _min_funds
	summary["max_negative_streak"] = _max_neg_streak
	summary["verdicts"] = verdicts
	summary["wall_seconds"] = wall_s
	summary["wall_ms_per_quarter"] = _wall_ms
	summary["working_floor"] = s.working_floor
	summary["lifts_state_hash"] = s.sim.lifts.state_hash()
	summary["strategy_name"] = strategy.id()
	summary["final_tier"] = s.sim.tier()
	summary["express_top"] = s.express_top
	summary["sky_note"] = s.sky_note
	summary["landmark"] = s.landmark_state()
	summary["events"] = s.event_counts.duplicate()
	summary["event_rate_scale"] = s.sim.events.config.event_rate_scale
	summary["missing_build_ids"] = s.missing_ids
	var unmet: Array[String] = []
	for r: Dictionary in (s.sim.tier_progress()["rows"] as Array):
		if not bool(r["met"]):
			unmet.append(str(r["id"]))
	summary["unmet_final"] = unmet
	if end_reason == "stuck":
		summary["stuck_cause"] = stuck_cause(s)


## CSV text of all rows (header plus one line per quarter, "\n" separated, trailing newline).
func csv_text(cols: Array[String]) -> String:
	var lines: PackedStringArray = PackedStringArray([BalanceMetrics.header(cols)])
	for r: Dictionary in rows:
		lines.append(BalanceMetrics.row_line(cols, r))
	return "\n".join(lines) + "\n"


## verdict.csv text for the summary of this run.
func verdict_text(summary: Dictionary) -> String:
	var lines: PackedStringArray = PackedStringArray([VERDICT_HEADER])
	var verdicts: Dictionary = summary.get("verdicts", {})
	var awards: Dictionary = summary.get("awards", {})
	for t: Variant in verdicts:
		var tier: int = int(str(t))
		var b: Dictionary = bands.band(tier)
		var aq: int = int(awards.get(str(t), -1))
		var delta: int = 0
		if aq >= 0 and not b.is_empty():
			delta = aq - int(b["lo"]) if aq < int(b["lo"]) else (aq - int(b["hi"]) if aq > int(b["hi"]) else 0)
		lines.append("%s,%d,%d,%d,%d,%d,%s,%d" % [summary["strategy"], int(summary["seed"]), tier, aq,
				int(b.get("lo", -1)), int(b.get("hi", -1)), verdicts[t], delta])
	return "\n".join(lines) + "\n"


func _write_files(out_dir: String, run_id: String, summary: Dictionary, cols: Array[String]) -> void:
	if out_dir == "":
		return
	var dir: String = out_dir.path_join(run_id)
	DirAccess.make_dir_recursive_absolute(dir)
	if not cols.is_empty():
		_write(dir.path_join("quarters.csv"), csv_text(cols))
	_write(dir.path_join("summary.json"), JSON.stringify(summary, "\t"))
	if not cols.is_empty():
		_write(dir.path_join("diag.csv"), "\n".join(diag_lines) + "\n")
	_write(dir.path_join("verdict.csv"), verdict_text(summary))
	summary["run_dir"] = dir


func _append(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		push_error("BalanceRunner: cannot append %s" % path)
		return
	f.seek_end()
	f.store_string(text)
	f.flush()
	f.close()


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("BalanceRunner: cannot write %s" % path)
		return
	f.store_string(text)
