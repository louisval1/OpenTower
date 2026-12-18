# Utilities 10: Tier Loans (start loan, repay to advance, credit, "losing the building")

Status: DRAFT rev 2 for Tsuda (economy-designer, 2026-12-18). Design only, nothing built. Supersedes rev 1 (one 1M loan, 29-quarter schedule, no gate). All numbers are tunables in `assets/data/loan.json`.

**WARNING: no number here is bot-tested; tier pacing needs the balance re-run.** Repay-to-advance moves every award quarter. Quarters below are estimates from 03's rates (run-013/014 `quarters.csv` are not in the repo; confidence medium to low). Do not use them as pacing targets until R7 is re-run.

Time: a **quarter is 2 sim days**; q0 is the opening quarter.

## 1. Decision and recommendation

Tsuda (2026-12-18), option A: **a loan per tier, repay to advance.**
1. The **tier I loan is mandatory** at start and must be **fully repaid before the tier II award**.
2. From tier II on, a loan is the player's **optional choice, never forced**. Each tier award offers a new, larger, per-tier-limit loan to those who want it.
3. A player who took a tier loan must **fully repay it before the next tier award**. No loan, no gate.
4. One loan at a time, one draw per tier.

Recommended start: **1,400,000 own cash + 600,000 tier I loan = 2,000,000 liquid** (matches GDD s9). The loan can be cleared from cash in one action, so the gate costs build budget (1.4M left, above the old 1M baseline), not a stall. Schedule: three equal principal payments (200,000) at close of q1, q2, q3 plus 1 % interest on the balance, **prepayable from q1**; total interest 12,000. Debt service is a Finance line outside the 12 % cost cap.

## 2. Start-funds model

| Item | Value |
|---|---|
| `start_cash` / `start_loan` | 1,400,000 / 600,000 (replaces `start_funds` in `facilities.json`) |
| Liquid at q0 | 2,000,000: the one baseline for 03 D9 |
| Starter core | Free (03 D8 A); loan card line 1 reads "Opening package: starter core and first floors" |

Consequences: old award quarters (II q1, III q4, IV q14, V q18, Landmark q19) were set at 1M and no debt; they are void. **II at q1 is impossible** with a loan to clear first (earliest bill close is q1, prepay opens q1, award fires at the next close): the sensible tier II target is **about q2** (range q2 to q3), to be set by the re-run. R7 runs four configs: loan off, loan on with no optional loans, with half, with max. Debt service is excluded from `util_share_pct` and the 12 % cap.

## 3. Loan sizes and terms per tier

| Loan | Offered | Max principal (before grade) | Term | Rate per quarter | Forced |
|---|---|---|---|---|---|
| Tier I | Game start | 600,000 fixed | 3 q, equal principal | 1.0 % | **Yes** |
| Tier II | At tier II award | 800,000 | 4 to 12 q (default 6) | 1.0 % + grade adj. | No |
| Tier III | At tier III award | 1,200,000 | 4 to 12 q (default 8) | same | No |
| Tier IV | At tier IV award | 1,800,000 | 4 to 16 q (default 8) | same | No |
| Tier V | At tier V award | 2,400,000 | 4 to 16 q (default 8) | same | No |

Optional loans: amount = `tier_limit x grade_multiplier` (section 5), in steps of 50,000; fixed rate, equal principal, no interest-only period, no fee; bills from the next quarter close. The offer lasts until the next award; declining is free. Rates never float, so a loan cannot spiral.

**The player must see before drawing:** "Debt free in N quarters. Tier [next] is locked until then." The gate checks only that the balance is 0, not that the schedule is on time; prepaying unlocks it at once. With old gaps (II to III 3 q, IV to V 4 q) a long term can delay an award; that is the price of the loan and the term is the player's pace dial.

## 4. How the tier gate shows

- The tier checklist gets a **"Loan: repaid"** requirement (shown when a loan exists; tier I from q0). States: grey "No loan", amber with a **progress bar** (repaid / original principal) and "N q at current bill", green "Repaid".
- It blocks like any requirement; the next-tier summary names it ("Blocked by: Loan"). A **Pay off now** button opens the prepay card prefilled, showing "Funds after: X".
- When only the loan is left: one calm toast, "Tier II is ready; only the loan remains. Pay off 412,000 to advance." Never auto-pause.
- Loan card (top bar, Finance tab): balance, rate, next bill, grade, ladder colour (green, amber, orange; red only at step 3), Prepay, Draw. Forecast of the next 8 bills; "Debt service is N % of last quarter's operating margin" (under 25 % neutral, to 40 % amber, above orange). Finance report: "Debt service: interest" and "Late fees" as lines; "Principal repaid" below the line. Calm-warning rules of 04 apply.

## 5. Credit rating and limits

Score 0 to 100, starts 55 (B). Grades: A 80+ (rate -0.3 pts, offer x1.0); B 55 to 79 (0, x0.8); C 30 to 54 (+0.3, x0.5); D under 30 (+0.6, no offer).

| Event | Change |
|---|---|
| Bill paid on time | +1 |
| Tier award | +8 |
| Loan cleared | +4 |
| Cleared 2+ quarters early (not in the draw quarter) | +3 |
| First missed bill / each further consecutive | -12 / -8 |
| Rooms sold by the bank (per step) | -10 |
| Cured bill after a miss | +4 |

Rating never changes a loan already drawn (anti-spiral); it changes only the size and price of later offers. The tier I loan ignores grade. The gate means the player holds zero debt at each award, so a punctual player reaches A by about the tier III award (est.).

## 6. Early repayment incentives

- Prepay any time from q1, steps of 10,000 or "pay all", no penalty. Default shortens the term; toggle "lower my bill" re-amortises.
- **Gate incentive (core):** paying off unlocks the next tier sooner; the checklist says "Pay off now: tier II N quarters sooner".
- **Early-bird rebate:** a loan cleared 2+ quarters early refunds 25 % of its interest paid (`early_rebate_pct`); tier I cleared by close of q1 refunds all (max 6,000). Rating +3.
- Payment holiday (optional loans, once per 8 q, no arrears): skip one principal payment, 1 % fee; does not open the gate.

## 7. Foreclosure ladder with the gate

Bills are charged **only from funds above zero**, never into the m6 -50,000 event floor. A shortfall becomes **arrears**.

| Step | Trigger | Effect | Tools |
|---|---|---|---|
| 0 | Bill paid | Nothing | |
| 1 Late notice | 1 short | Fee 2 % of shortfall (cap 10,000), rating -12, banner; checklist line "Loan: arrears X" | Pay, prepay, sell a room |
| 2 Bank review | 2 short | Rating -8, no offers, **hardship bill** (interest only), one free restructure (+4 q term, tier I +3 q, 1 % fee) | Restructure, sell, pay |
| 3 Recovery plan | 3 short | 2-quarter notice with a **room picker**: choose rooms to sell (50 % refund) against arrears; unresolved, the bank sells | Pick rooms, restructure |
| 4 Foreclosure | 5 short, or arrears over 25 % of principal after step 3 | Game over: Retry from last quarter autosave or Continue as sandbox | |

**Gate rules:**
1. Ladder trouble never lifts the gate. Restructure and hardship bills extend the debt, so they delay the award; the next-tier summary says "clear arrears first".
2. A blocked gate never advances the ladder, only unpaid **bills** do. A player who meets bills but will not pay the balance is safe.
3. **Rescue:** from step 2 the picker offers "Sell to clear the loan" (refunds apply to arrears, then balance). A tier I loan that no funds plus sellable value can clear is **written off at q12** (rating D, a hardship log line), so no save is locked out of tier II.
4. Protection: `protect_q` 8 (ladder stops at step 2, no bank sale or foreclosure); optional loans get `draw_protect_q` 3.
5. Disaster relief: a shortfall the quarter after a major m6 event does not advance the ladder.
6. No interest on arrears; fee flat and capped; bills only shrink under stress.
7. **Bank sale:** lowest `build_cost x refund_ratio` first, vacant before occupied; never lobby, lifts, stairs, shafts, plants or the last room of a tier-gate requirement; at most 10 % of rooms per step; occupied rentable floors last. Cure: each paid bill moves one step down; clearing arrears resets to 0.

## 8. Offer card

At a tier award, after the award toast: "Tier II reached. The bank offers up to 640,000 at 1.0 % per quarter. Debt free in N quarters; tier III is locked until then." Buttons: **Take it** (amount and term), **Not now**. Never auto-pause; one re-offer after 2 quarters, then the Finance tab keeps a Draw button until the next award.

## 9. Worked example: tier I and II (estimates)

Start 1.4M cash + 600k loan; margin 650 per person per quarter (03 s1); population from run-014.

| q | Event | Est. margin | Bill | Balance | Note |
|---|---|---|---|---|---|
| 0 | Build core, utilities, first floors | 26,000 | none | 600,000 | Loan blocks II; rating 55 B |
| 1 | Close: bill 200,000 + 6,000, player prepays the remaining 400,000 | 58,000 | 206,000 | 0 | Rating 59; early-bird rebate 6,000 if cleared at this close |
| 2 | **Tier II award** (est. q2, was q1) | 98,000 | none | 0 | Rating 67; offer 640,000 (800,000 x 0.8) |
| 2 | Optional: take 400,000 for 6 q | | | 400,000 | Tier III locked |
| 3 to 7 | Bills 66,667 + about 4,000 falling | 137,000 to 306,000 | ~70,000 | 0 at q8 | III cannot fire before q8 |
| | No-loan path | | | | III at the old pace (about q4 est.) |

Reading: the tier I loan costs at most 12,000 and moves II from q1 to about q2. The optional II loan buys 400k of build funds when construction runs 230k to 410k per quarter (03) at the cost of delaying III by up to about 4 quarters; the re-run must say whether that trade is worth taking. Tier I bill (206k) against margin (58k) shows it is meant to be paid from cash. Stress: a player who spends all 2M in q0 is short at q1: step 1 at q1, step 2 at q2, step 3 at q3, no sale before q9; hardship, restructure and rescue apply and tier II waits.

## 10. Balance-bot changes

1. `loan_policy`: `repay_asap` (default: clear tier I at q1 after queueing checklist-critical spend), `schedule_only`, `hold_for_gate` (pay only when the loan is the last unmet requirement).
2. `take_optional_loans`: never, half, max; all three in R7.
3. Gate-aware: reads the Loan line; if it blocks, prepays when funds minus a reserve (one average construction quarter, about 300k per 03) allow, else logs `gate_wait_loan`.
4. `quarters.csv` adds `loan_balance`, `debt_service`, `ladder_step`, `credit_score`, `arrears`, `loan_tier`, `loan_gate_blocked`.
5. R7 gate: no `negative_funds`, no foreclosure, 3 seeds, Standard. The old "within +1 of baseline" rule is replaced: loan-on award quarters become the new targets and II q1, III q4, IV q14, V q18, Landmark q19 are retired. Escalate to Tsuda if any award moves more than +3 quarters.
6. Soft-lock canary: log when the loan blocks a tier for over 6 quarters.

## 11. Presets, tutorial, sandbox, saves

Relaxed: tier I loan 400,000 (cash 1.6M), 0.6 %, `protect_q` 12, no game over (step 4 = bank takes management, rating D). Standard: as above. Tough: 800,000 (cash 1.2M), 1.3 %, `protect_q` 4, foreclosure at 4 short. Tutorial: no loan, no gate; a coaching step afterwards explains the Loan line. Sandbox: no loan, no gate, optional toggle. Existing saves load as `loan: none` (no gate); a one-time card offers a loan at the current tier limit, declining is permanent.

## 12. Edge cases

- Prepay and bill in one quarter: prepay first, bill recomputed; over-balance capped. Funds equal to the bill: paid, not short.
- Loan cleared at the same close the other requirements are met: loan first, then checklist; the award fires that close.
- Draw and clear in one quarter: allowed, no fee, no rating gain.
- Landmark is a tier award: a tier V loan must be cleared first (reverses rev 1 D7 A); end screen shows net worth.
- Only an event can take funds below 0 (floor -50,000); the next bill is then short unless disaster relief applies.
- Bills at 10x speed charge at the same close tick: same `state_hash`. `loan_enabled` false mid-game waives the balance and the gate.

## 13. Acceptance criteria (gdUnit4, `tests/unit/sim/`)

1. Tier I: 200,000 principal at q1, q2, q3, total interest 12,000, balance 0 after 3 bills.
2. Gate: with the loan open and all else met, the award does not fire; clearing it fires at the same close; no-loan runs have no loan requirement.
3. Optional loans: capped by `tier_limit x grade_multiplier`, term 4 to 12 (16 at IV and V), one draw per tier, next tier blocked until balance 0.
4. A bill never takes funds below 0; m6 floor tests still pass.
5. Ladder: 1, 2, 3, 5 short bills reach steps 1 to 4, a paid bill steps down, nothing past step 2 before `protect_q`, a blocked gate never advances it.
6. Restructure and hardship keep the gate closed; "Sell to clear the loan" opens it; q12 write-off opens it.
7. Bank sale never removes protected rooms; at most 10 % per step.
8. Rating and rebate arithmetic match sections 5 and 6; rate adjustment applies to new draws only.
9. Same `state_hash` at 1x and 10x with the loan on.
10. UI: retained screenshots in `production/qa/evidence/` of the checklist Loan line (three states), offer card, loan card and each ladder step.
11. Balance gate per section 10, item 5.

## 14. Build stage placement (relative to 09)

- **L1** (S to M): `loan.json`, start model, tier I loan, quarter-close bill, gate line, rating, loan card, Finance lines, bot loan policy. Lands with Stage A, before the R7 baseline.
- **L2** (M): optional tier loans and offer card, restructure, bank picker, foreclosure, presets, write-off. After Stage E, before G; cuttable without breaking L1.
- README, 03 and 09 do not currently cite loan terms, so no edits were made there; producer adds a pointer when L1 lands.

## 15. Open choices [D] (recommended first)

**D1 Tier I loan.** A 600k, cash 1.4M (**recommended**: II about q2); B 1,000,000 (rev 1; not repayable from income before about q4, II slips later); C 400k (nearly decorative).
**D2 Tier I schedule.** A 3 equal quarters, prepayable (**recommended**); B interest-only then lump sum; C annuity.
**D3 Optional limits.** A 800k / 1.2M / 1.8M / 2.4M (**recommended**); B flat 1M; C scaled to tier grants (needs 03).
**D4 Landmark gate.** A same rule, debt-free Landmark (**recommended**); B exempt.
**D5 Losing.** A foreclosure after 8 protected quarters (**recommended**); B sales only, no game over; C from q1.
**D6 Early-bird rebate.** A as section 6 (**recommended**); B none; C larger.
**D7 Tier I write-off at q12.** A yes (**recommended**); B no.
**D8 Debt service in the 12 % cap.** A excluded (**recommended**); B included.
**D9 Presets.** Standard only in v1 (**recommended**), or all three.

Hand-offs: systems-designer (ladder and gate state machine), UX (checklist line, cards), QA (property tests), producer (stage order), analytics-engineer (columns, re-run).
