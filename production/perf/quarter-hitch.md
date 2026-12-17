# Quarter-boundary hitch that grows each quarter

Browser fact (10x, 100 floors, 9,650 people): hitch at each quarter boundary of 136, 208, 276, 336 ms.

## Root cause
`SaveSystem._pick_autosave_slot` (src/save/save_system.gd, called from `begin_autosave_job` and `autosave`)
chose the slot to overwrite by calling `_read_meta(id)` for every existing autosave slot. `_read_meta`
-> `_read_file` reads and `JSON.parse`s the WHOLE save (MBs, plus thumbnail) just to get `saved_at`.
Each quarter one more slot file exists, so the hitch gains one full parse per quarter until all
`autosave_slots` (default 3, max 5) are filled: 0, 1, 2, 3 parses = 136, 208, 276, 336 ms (about +70 ms each in wasm),
then plateaus. It runs in the single frame that `SaveSession.pump` starts the deferred job.

Not the cause (measured, tests/perf/quarter_bench.gd, 14 quarters): serialized sim state does not grow
(people 0.7 to 2.2 MB oscillating with time of day; tower 111 KB constant); Settlement history grows about 230 B/quarter,
tier_state history about 190 B/quarter, event_log/problem_feed/events constant. Settlement step 4 to 17 ms, flat.

## Growth table (headless, 2,500 people target, 3 autosave slots, native build)
| Quarter | slot-pick before | slot-pick after | begin_autosave_job total before | after |
|---|---|---|---|---|
| Q1 | 0.1 ms | 0.3 ms | 42 ms | 43 ms |
| Q2 | 96 ms | 0.8 ms | 108 ms | 49 ms |
| Q3 | 177 ms | 0.2 ms | 175 ms | 22 ms |
| Q4 | 224 ms | 0.2 ms | 241 ms | 34 ms |
| Q5 | 227 ms | 0.8 ms | 286 ms | 35 ms |
| Q6 | 222 ms | 0.3 ms | 236 ms | 26 ms |

Before: Q1..Q4 shape matches the browser (growth until slots fill, then plateau). After: flat; the remaining
cost is the one-frame `to_dict` capture (about 20 to 45 ms at 2,500 people, scales with population).

## Fix
`_saved_at_of(id)` reads only the first `HEADER_BYTES` (2 KB) of the slot file and regexes `"saved_at"`
(IncrementalJson and `JSON.stringify(..., sort_keys)` write keys sorted, so it precedes `state` and `thumbnail`).
Falls back to the full parse when absent. Save format unchanged, so old saves load as before.
Behaviour difference: a slot that is truncated after its header is now treated as a valid (old) slot rather than
as empty; saves are written to `.tmp` then renamed, so this is not expected.

## Remaining (not fixed)
- Capture frame: `SaveSession.pump` first call runs `_snapshot` -> `to_dict` of tower and sim in one frame
  (20 to 45 ms headless, scales with people; `people` section is 75 to 90 percent of the bytes). Next option: slice or
  delta-serialize the people section. Owner: gdscript/engine programmer.
- Settlement and tier history grow without bound but trivially (under 0.5 KB/quarter).
- Bench `stringify_ms` (80 ms) is the synchronous cost only for non-deferred saves; the game uses IncrementalJson.

## Reproduce
`godot --headless -s res://tests/perf/quarter_bench.gd -- --target=2500 --quarters=6` (about 40 s).
