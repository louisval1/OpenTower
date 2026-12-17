# QA Review: Balance Simulator (2026-12-17)

Verdict: CONCERNS (1 blocking defect, 3 minor)

## 1. Test results
- tests/unit/balance: 3 suites, 16 cases, 0 failures. PASS.
- tests/integration/balance: 2 cases, 1 failure (31.9 s). FAIL.
  - test_s1_four_quarters_twice_is_identical: pass.
  - test_unimplemented_strategy_reports_not_implemented: FAIL at
    tests/integration/balance/balance_s1_determinism_test.gd:27-28. Expected `not_implemented`, got
    `incomplete`. Cause: the test treats S2 as a stub, but `BalanceStrategy.create("S2")`
    (tools/balance/strategy.gd:32) now returns StrategyResidential, which plays. The test is stale.
    Fix: assert against a strategy that is still a stub (for example `StrategyStub.new("S0")`),
    or update the test to match the S2 behaviour.

## 2. Write safety and determinism
- Writes: the only writer is tools/balance/balance_runner.gd:206 (make_dir_recursive_absolute) and
  :215-219 (FileAccess WRITE). Reads of res://assets/data/*.json (balance_config.json:3-5,
  balance_runner.gd:27,37) are read-only. No writes to assets/, design/ or src/ in the code as
  written. PASS.
- Weakness: nothing enforces this. `out_dir` is unchecked (balance_runner.gd:202-206), so
  `--out=res://assets/...` would write there. The default is /tmp/bal (run_balance.gd:8).
  Recommend a guard that rejects res://assets, res://design and res://src.
- Determinism: two CLI runs (S1, seed 20261217, 4 quarters, separate out dirs) gave byte-identical
  quarters.csv and verdict.csv. summary.json differs only in wall_seconds and wall_ms_per_quarter
  (balance_runner.gd:168-169), which is timing data. PASS for the model output.
- Concern: the wall limit (balance_runner.gd:73) is wall-clock based. A slow machine can end a run
  at a different quarter, so the result is machine-dependent. Keep wall data out of any
  byte-compare, and record `end_reason=wall_limit` as non-comparable.

## 3. Test standards (.claude/rules/test-standards.md)
- File names follow `[system]_[feature]_test.gd` and function names follow
  `test_[scenario]_[expected]`. Placement is correct: tests/unit/balance and tests/integration/balance.
  PASS.
- Minor: the unit and integration tests have no Arrange/Act/Assert comments. Not enforced, but the
  rule says "every test".
- Minor: the integration test writes under user://balance_test (balance_s1_determinism_test.gd:5)
  and never cleans up. The rule says integration tests must clean up after themselves. Add
  `after()` with DirAccess removal.
- Minor: the integration test takes about 32 s. Consider 2 quarters, or tag it as slow.

## 4. .godot
- .godot/ is not fully ignored. .gitignore:61 ignores `**/.godot/*`, but :67 un-ignores
  global_script_class_cache.cfg on purpose. That file is tracked (`git ls-files .godot` returns it)
  and is modified (+80 lines), because the balance class_names were registered. Commit it with the
  balance work, or the next fresh clone parses wrongly. The reports/ directory created by the
  test runs is gitignored.

## Defect list
1. BLOCKING: tests/integration/balance/balance_s1_determinism_test.gd:27-28, stale S2 stub assumption.
2. tools/balance/balance_runner.gd:202-206, no guard on the output path.
3. tests/integration/balance/balance_s1_determinism_test.gd:5, no cleanup of user://balance_test.
4. .godot/global_script_class_cache.cfg, modified and tracked; include in the commit.
