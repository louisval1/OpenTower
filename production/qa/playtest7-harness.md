# Playtest 7 evidence harness: shop placement

Worktree /tmp/wt-h7 on origin/main 1a2b25b plus the shopdetails changes in src/main.gd. Native run (xvfb-run, lavapipe), driver /tmp/p7/p7.gd. Evidence: production/qa/evidence/playtest7/.

| Flag | Status | Notes |
|------|--------|-------|
| `--evidence-shop-staff-close` | PASS | Log: bistro, boutique, snack bar all place OK (boutique at bistro width + 2, clear of the utility shaft x_lo+20..21). shop-staff-close-1300.png (crop): boutique clerk plus a visitor at 13:00, snack bar clerk behind the counter. No snack bar visitor in frame at 12:30 or 13:00. |
| `--evidence-visit-shops` | PASS (boutique); snack bar not in scope | Boutique places OK on floors 1 and 2 at x_lo+22 (log), clerk visible (visit-shops-1300.png, crop). This flag places bistro and boutique only, never a snack bar, by design; the snack bar is covered by shop-staff-close. Clerk and visitor both in the boutique crop at 13:00. |

BUG-H1 is no longer reproducible on this tree: the main-branch fixes already moved the placements off the shaft. The uncommitted diff in src/main.gd concerns `--evidence-shopdetails` (tall late-tier rooms: transit hub, sky garden), not these two flags.
