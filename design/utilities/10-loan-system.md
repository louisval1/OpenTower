# Utilities 10: The Opening Loan (start funds, repayment, credit, "losing the building")

Status: DRAFT for Tsuda (economy-designer, 2026-12-18). Design only, nothing is built. Reads: README, 03 (sections 1, 8, 9 D8/D9), 00 (headings), 09 (stage plan), GDD s5 and s9, `assets/data/facilities.json` rules, m6-events (funds floor), run-014 and the run-012 rates that 03 quotes. Every number is a tunable in a new `assets/data/loan.json`. **No number is bot-tested.** Run-013/014 `quarters.csv` are not in the repo, so the worked example uses 03's estimated rates (confidence: medium to low).

Tsuda's idea: "you start the game with a bank loan that allows you to set up the utilities and other things. This loan needs to be paid back or you risk losing your building."

Time unit: a **quarter is 2 sim days**. A "rate per quarter" is a game-time rate, not an annual one. All schedules below are in quarters (q0 is the opening quarter, as in run-014).

## 1. Recommendation in one paragraph

Open every standard game with **1,000,000 own cash plus a 1,000,000 bank loan = 2,000,000 liquid**. That honours GDD s9 and Tsuda's quoted 2M, keeps the data file's 1M as the "own money" half, and makes the loan the explanation for why the player can afford the utilities. Interest-only for 4 quarters, then equal principal over 25 quarters at 1.0 % per quarter on the balance. Missing a bill walks a calm ladder (late notice, bank review, recovery plan, foreclosure) that cannot reach foreclosure in the first 8 quarters and never fires twice for one disaster. Credit rating rises with prestige tier and sets the price and size of later top-ups. Debt service is a new Finance line outside the 12 % running-cost cap.

## 2. The one resolved start-funds model (for the balance re-run)

| Item | Value | Why |
|---|---|---|
| `start_cash` | 1,000,000 | The sim baselines (run-011 to 014) were measured here. |
| `start_loan` | 1,000,000 | Brings opening liquidity to the GDD's 2,000,000. |
| Liquid at q0 | 2,000,000 | One number for 03's D9: the re-run baseline is **2M liquid with the standard loan paid by the bot**. |
| Starter core | Stays free (03 D8 option A) | It is the tutorial for drawing lines; at 2M the 17k to 35k branch spend is under 2 %. Plant upkeep waiver while tier I stays. The loan card's first line reads "Opening package: starter core and first floors". |
| `facilities.json` | `start_funds` is replaced by `start_cash` and `start_loan` | One edit; the code reads both. |

Consequences to state plainly. (1) Old award quarters (II q1, III q4, IV q14, V q18, Landmark q19) were made at 1M and no debt. A 2M start moves them earlier (core-loops C-1: about 2 quarters of pacing), and debt service pulls them later; the net is unknown until the re-run. (2) The R7 baseline in 09 must be taken **with the loan on**. Run a second baseline with the loan off (`loan_enabled` false) so a regression can be told apart from a loan effect. (3) Debt service is excluded from `util_share_pct` and from the 12 % cap in README "Economy and costs", and is reported on its own line.

## 3. The loan terms

| Tunable | Standard | Notes |
|---|---|---|
| `principal` | 1,000,000 | Equals `start_loan`. |
| `rate_q` | 1.0 % per quarter of the balance | Fixed for the life of a loan or tranche; never floats, so it cannot spiral. |
| `interest_only_q` | 4 | Bills in q1 to q4 are interest only (10,000 each). Matches m6 `grace_quarters` 4. |
| `amort_q` | 25 | Bills q5 to q29: principal 40,000 plus interest on the balance. |
| First bill | Close of q1 | q0 is bill-free: the bot and the player spend the opening cash first. |
| Bill timing | Quarter close, auto-debited | No "pay now" button needed; the player may add one (section 5). |
| Total interest if paid on schedule | 170,000 (17 % of principal) | 40,000 interest-only plus 1 % x (25 x 1,000,000 - 40,000 x 300) = 130,000. |
| Origination fee | 0 | Fees only on top-up and refinance (section 5). |

Peak bill is 50,000 (q5: 40,000 + 10,000), falling by 400 each quarter. Landmark in run-014 is q19, so a successful player still owes about 500,000 at the end (balance after q19 bill: 1,000,000 - 15 x 40,000 = 400,000). **Winning does not require payoff**; the end screen shows net worth (funds minus debt).

## 4. Credit rating (simple model)

One score, 0 to 100, shown as a letter. Starts at 55 (B).

| Grade | Score | Rate adjustment on new or refinanced money | Top-up size multiplier |
|---|---|---|---|
| A | 80 to 100 | -0.3 points | 1.0 |
| B | 55 to 79 | 0 | 0.8 |
| C | 30 to 54 | +0.3 | 0.5 |
| D | 0 to 29 | +0.6 | 0 (no new credit) |

| Event | Score change |
|---|---|
| Bill paid in full and on time | +1 |
| Prestige tier award (II, III, IV, V) | +8 each |
| Prepay at least 10 % of the original principal in one action | +2 |
| Loan fully repaid | set to at least 90 |
| First missed bill | -12 |
| Each further consecutive missed bill | -8 |
| Rooms sold or bulldozed by the bank | -10 per recovery step |
| Cured bill after a miss (full payment of arrears) | +4 |

The rating never changes the rate of the existing loan. It changes only top-ups, refinance and the size of the limit. That is the anti-spiral rule: being in trouble cannot make the current bill larger.

Prestige link: a tier award is the bank's trust in a bigger building. The credit **limit** (max outstanding principal) is `limit = tier_limit[tier] x grade_multiplier`, with `tier_limit` I 1,000,000, II 1,200,000, III 1,600,000, IV 2,400,000, V 3,200,000 (about 1.5x the tier grant scale; tunable). Top-up room is `max(0, limit - balance)`.

## 5. Early repayment, top-up, refinance

- **Prepay**: any time, in steps of 10,000 (or "pay all"). No penalty. Default effect: the **term shortens** and the bill stays the same (the player sees "debt free in N quarters"). A toggle "lower my bill" re-amortises instead.
- **Top-up**: needs rating B or better, no arrears, and top-up room. Fee 1 % of the amount added. The new total balance gets the rate for the current grade; term resets to a chosen 8 to 32 quarters (default 25), with no new interest-only period. Max 1 top-up per 4 quarters.
- **Refinance** (no new money): allowed when today's rate is at least 0.2 points below the loan's rate. Fee 0.5 % of the balance. Lets a tier-V A-rated player cut their rate.
- **Payment holiday** (once per 8 quarters, needs no arrears): skip one principal payment; interest is paid, 1 % of the skipped principal is added as a fee. It is the voluntary version of the restructure in section 6 and teaches the safe way out.
- **Decision card** (top-up offer): appears when funds fall below one average construction quarter (about 300,000 at tiers II to III per 03) and top-up room is at least 100,000. "The bank offers up to X at Y % per quarter. Your next bill would be Z." Buttons: Take it, Choose an amount, Not now. A calm card, never an auto-pause; dismissing is not an answer and re-offers after 2 quarters at most once.

## 6. "Losing your building": the warning ladder

Bills are charged **only from funds above zero**. The loan never pushes funds negative and never uses the m6 `funds_floor` -50,000, which stays an event-only rule (guard 6 in m6). If funds are short, the bank takes what is there and the rest becomes **arrears**.

| Step | Trigger | What happens | Player tools |
|---|---|---|---|
| 0 Current | Bill paid | Nothing | |
| 1 Late notice | 1 bill short | Late fee 2 % of the shortfall (cap 10,000), no interest on arrears, rating -12. A toast and a loan card banner: "Payment short by X. The bank will try again next quarter." | Pay now, prepay, sell a room |
| 2 Bank review | 2 consecutive short | Rating -8. Top-ups blocked. **Hardship bill**: bills drop to interest only until cured. One free **restructure** card: +8 quarters of term, 1 % fee. | Restructure, sell rooms, pay arrears |
| 3 Recovery plan | 3 consecutive short | A 2-quarter countdown notice with a **picker**: the player chooses which rooms to sell to the bank (refund 50 % per `refund_ratio`, applied to arrears). If the countdown ends with arrears left, the bank sells for them (below). | Choose rooms, pay arrears, restructure if unused |
| 4 Foreclosure | 5 consecutive short, or arrears over 25 % of principal after step 3 ends | Game over: "The bank has taken the tower." Quarter-start autosave kept; offer Retry from last good quarter, or Continue as sandbox (no loan, no score). | |

**Bank sale rules (step 3):** sells the lowest-value rooms first, ranked by `build_cost x refund_ratio`, vacant before occupied. Never sells the lobby, lifts, stairs, shafts, plants, or the last room of any tier gate requirement (Security Post, Clinic, Transit Hub and so on). Max 10 % of rooms per sale step and stops as soon as arrears are cleared. Each sold room shows as a demolition with a log line. The player can undo nothing, but sees the full list a quarter ahead in the picker.

**Cure:** each fully paid bill moves the ladder down one step. Rating recovery per section 4. Arrears cleared fully resets the ladder to 0.

**Fairness and anti-death-spiral rules**
1. Opening protection: for the first 8 quarters (`protect_q`), the ladder stops at step 2. Foreclosure and bank sales cannot occur.
2. Disaster relief: if a major event (fire, power cut, critic scare per m6) ended in the last quarter, the next shortfall does not advance the ladder (it still takes the fee-free partial payment).
3. No interest on arrears; late fee is flat and capped.
4. Hardship bill (interest only) from step 2 means the bill can only shrink under stress.
5. A tier gate fail never triggers the ladder; only unpaid bills do.
6. Bank sales never remove rentable floors that hold residents unless nothing else is left (population margin at Landmark is 8 %, 03 s1).
7. Foreclosure needs the player to have ignored three notices over at least 5 quarters, about 10 sim days; it is never one bad moment.

## 7. Difficulty presets, tutorial, sandbox

| Preset | Loan | `rate_q` | `interest_only_q` | `protect_q` | Worst outcome |
|---|---|---|---|---|---|
| Relaxed | 1,000,000 | 0.6 % | 8 | 12 | Step 3 sale only; no game over (step 4 becomes "Bank takes over management": rating D, no new credit) |
| Standard | 1,000,000 | 1.0 % | 4 | 8 | Foreclosure as above |
| Tough | 1,200,000 | 1.3 % | 2 | 4 | Foreclosure at 4 consecutive short |

Own cash is 1,000,000 in all three. **Tutorial**: no loan and no bills; `tutorial.json` funds are unchanged. After the tutorial the loan card is introduced by one coaching step ("The bank lent you 1,000,000 to start; here is the schedule"). **Sandbox**: unlimited funds, `loan_enabled` false, with an option to switch the loan on.

## 8. Interaction with funds floor and events

- Events keep guard 6: an event charge never takes funds below -50,000. Bills never take funds below 0. So only an event can bring funds under 0, and then the next bill takes nothing (funds not above zero) and counts as short, unless disaster relief applies.
- Event losses, rebates and the contractor fee are unchanged; none touches the loan.
- A bill at 10x speed is charged at the same quarter-close tick as at 1x; same `state_hash` (determinism test, section 12).

## 9. UI and Finance report

- **Loan card** (top bar button, Finance tab header): balance, rate per quarter, next bill and date, rating letter, ladder step as a calm colour (green, amber, orange; not red until step 3), "Prepay", "Top up".
- **Repayment forecast**: next 8 bills as bars, plus one line "Debt service is N % of last quarter's operating margin". Under 25 % is neutral, 25 to 40 % amber, above 40 % orange with the reason text.
- **Finance report** gains lines: "Debt service: interest", "Late fees", and below the line "Principal repaid" (a cash flow, not an expense). The category total in README stays "running costs"; debt lines are separate.
- Banner and cards follow 04's calm-warning rules: never auto-pause, touch and mouse the same, accessible text alongside colour.
- The Shortage Report is not used: unpaid bills are not a need of a room.

## 10. Worked example: the first 8 quarters (run-014 mixed economy, estimates)

Population is interpolated through run-014's awards (II q1 at pop 60+, III q4 at 250+); recurring margin is 650 per person per quarter before construction (03 s1, run-012 rates). These are **illustrative**, not bot output.

| q | Est. pop | Est. margin | Bill (interest + principal) | Balance after | Bill / margin | Rating |
|---|---|---|---|---|---|---|
| 0 | 40 | 26,000 | none | 1,000,000 | n/a | 55 B |
| 1 | 90 | 58,000 | 10,000 + 0 | 1,000,000 | 17 % | 64 (+1, +8 tier II) |
| 2 | 150 | 98,000 | 10,000 + 0 | 1,000,000 | 10 % | 65 |
| 3 | 210 | 137,000 | 10,000 + 0 | 1,000,000 | 7 % | 66 |
| 4 | 270 | 176,000 | 10,000 + 0 | 1,000,000 | 6 % | 75 (+1, +8 tier III) |
| 5 | 330 | 215,000 | 10,000 + 40,000 | 960,000 | 23 % | 76 |
| 6 | 400 | 260,000 | 9,600 + 40,000 | 920,000 | 19 % | 77 |
| 7 | 470 | 306,000 | 9,200 + 40,000 | 880,000 | 16 % | 78, A at about q9 |

Reading it: the first bills (7 to 17 % of margin) are lighter than a utilities build-out. The pinch is q5 (23 %), exactly when 03 says construction is 230k to 410k per quarter and tier III (400,000 grant) is in. The player is protected by 2M liquid, not by the bill. A stress case: a player who sits on 60 people at q5 (margin 39,000) pays 50,000 and goes short only if funds are also near zero, which at 2M liquid means they spent everything; the ladder then gives step 1 at q5, step 2 at q6, and the earliest bank sale at q8 (opening protection ends). A tier II grant of 150,000 (paid the quarter after the award) clears a first shortfall in one step.

## 11. Edge cases

- **Existing saves** (no loan): load as `loan: none`, classic mode, no bills. A one-time optional card offers a loan at the current tier limit; declining is permanent.
- **Prepay and bill in the same quarter**: prepay applies first, the bill is recomputed.
- **Prepay more than balance**: capped; "pay all" ends the loan; rating rule applies.
- **Top-up while in arrears or ladder step 1+**: refused with a reason.
- **Funds exactly equal to the bill**: paid in full, funds 0, not short.
- **Rooms with people sold by the bank**: people are rehomed or leave as with a bulldoze today; stress event flagged, excluded from Content as with m6.
- **Everything the bank may sell is exhausted**: ladder stays at step 3 and foreclosure may fire only on its normal trigger.
- **Tier award after step 1**: ladder does not reset; the award rating bonus still applies.
- **Landmark reached with debt**: win is not blocked; end screen shows debt and net worth.
- **Loan_enabled false mid-game** (sandbox switch): outstanding balance is waived and logged.
- **Rounding**: bills round to whole units; the last bill takes the remainder.

## 12. Acceptance criteria (gdUnit4, `tests/unit/sim/`)

1. Standard schedule: total interest 170,000, final balance 0 after 29 bills, bill sequence matches section 3 (the q5 to q7 rows of section 10).
2. A bill never takes funds below 0; the m6 event floor of -50,000 is unaffected (existing tests still pass).
3. Ladder: 1, 2, 3, 5 short bills reach steps 1, 2, 3, 4 in order; a paid bill moves one step down.
4. Before `protect_q`, no state past step 2 can be reached (property test over random fund curves).
5. A bank sale never removes lobby, lifts, stairs, shafts, plants or the last tier-gate room; stops once arrears are cleared; at most 10 % per step.
6. Rating arithmetic matches section 4 for a scripted history; rate adjustment applies only to new or refinanced money.
7. Prepay with "shorten" and "lower bill" modes give the stated results; top-up respects limit, grade multiplier and cooldown.
8. Disaster relief: a shortfall right after a major event does not advance the ladder.
9. Same `state_hash` at 1x and 10x with the same seed, with the loan on.
10. Tutorial and sandbox: no bills; Relaxed has no game over.
11. UI: retained screenshots of the loan card, forecast, top-up decision card and each warning step in `production/qa/evidence/`.
12. Balance gate: R7 with the loan on and off, 3 seeds, both preset Standard: no `negative_funds`, no foreclosure, award quarters within +1 of the loan-off baseline.

## 13. Build stage placement (relative to 09)

- **Stage L1, "start model and bills"** (S to M): `loan.json`, start_cash and start_loan, quarter-close bill, ladder steps 0 to 2, rating, loan card, Finance lines, bot pays bills. It **lands with Stage A** (before the R7 baseline), because it changes opening funds and therefore every award quarter. Without L1 the baseline is taken against the wrong start.
- **Stage L2, "credit and consequences"** (M): top-up and refinance cards, payment holiday, bank sale picker, foreclosure, presets. It lands after Stage E and before Stage G, so late-game cash (tier IV 1.2M grant, shop build waves) is tested with real credit. It can be cut without breaking L1.
- Stage D (power and water lines) keeps its gate at both start funds; with the loan model only the 2M liquid case is run, plus the 1M no-loan control.

## 14. Open choices [D] (recommended first)

**D1 Start model.** A 1M cash plus 1M loan = 2M liquid (**recommended**: matches GDD and Tsuda, one baseline); B 500k cash plus 500k loan = 1M liquid (keeps old award quarters, but re-opens the 1M cash-pressure problem in 03 s1); C 2M cash, no loan (no debt story).
**D2 Starter core.** A stays free (**recommended**); B free but shown as financed in the opening package, still no cost; C player buys it (needs the loan, risks the tutorial).
**D3 Can the player lose?** A foreclosure with Retry and sandbox continue, only after 8 protected quarters (**recommended**, matches "risk losing your building"); B no game over ever, bank sales only; C foreclosure from q1.
**D4 Interest model.** A fixed rate, equal principal (**recommended**, bills only shrink); B annuity (flat bill, harder to read); C floating with rating (spiral risk, not recommended).
**D5 Prepay default.** A shorten term (**recommended**); B lower bill.
**D6 Credit limit by tier.** A as section 4 (**recommended**); B flat 1M cap forever (loan is only an opening mechanic).
**D7 Win with debt.** A allowed (**recommended**); B must be debt free for the Landmark (adds a strong sink and a hard gate: not recommended without a re-run).
**D8 Debt service in the 12 % cost cap.** A excluded, own line (**recommended**); B included (the cap would be breached at q5).
**D9 Presets.** Standard only in v1, Relaxed and Tough later (**recommended**), or all three at ship.

Hand-offs: systems-designer (ladder state machine, bank sale ranking), UX (loan card, cards), QA (property tests), producer (README pointer, stage order), analytics-engineer (quarters.csv gets `loan_balance`, `debt_service`, `ladder_step`, `credit_score`, `arrears`).
