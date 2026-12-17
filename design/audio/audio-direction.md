# OpenTower Audio Direction (draft v0.1)

Owner: audio-director. Sources: GDD §13, loop-feel-and-feedback §1.1-1.5, §4.3, §5.3, §10 (Audio); ux-spec §2 (Options).
Detailed SFX lists are delegated to sound-designer; code to gameplay/engine programmers. No audio engine code here.

## 1. Sonic identity

**One line:** a quiet, expensive building at work. Warm, polished, calm; the tower is the instrument.

| Pillar | Meaning in sound |
|---|---|
| Warm | Rounded transients, low-passed highs (soft roll-off above ~9 kHz on UI and ambience), no hiss, no harsh sibilance |
| Polished | Clean, short tails, consistent room tone, matching reverb (one shared "atrium" bus reverb) |
| Calm | Long music phrases, slow tempos, no tension music except rung 3 events; no looping alarms; a bad quarter is information, never a sad sting |
| Tactile | Materials you can name: brass (chimes, buttons, bell tones), glass (clinks, confirms, window hum), lacquered wood (placement thumps, door slides, footsteps) |

Palette: acoustic-leaning synthesis (physical-model strikes, soft mallets, felt piano, warm pad), not chip or glitch. No SimTower sounds or melodies; every motif is ours.

Audio is never the only signal (loop doc §1.3): each informational cue has a visual twin and a caption entry when captions are on. Informational cues repeat a few times per minute at most (cue budget, §3 rule C).

## 2. Mix

### 2.1 Buses (Godot AudioServer names, exact strings)

| Bus | Parent | Default dB | Contents | Notes |
|---|---|---|---|---|
| `Master` | - | 0 | all | Limiter at -1 dBTP; target -16 LUFS integrated for a typical session |
| `Music` | Master | -8 | music tracks, stingers | Low-pass duck target for ceremonies |
| `Ambience` | Master | -10 | tower hum, city bed, crowd beds | Lowest priority; dims on pause |
| `SFX` | Master | -6 | lifts, build, facility cues, money, evaluation | Lift sounds on a send to `Atrium` reverb |
| `UI` | Master | -8 | click, hover, confirm, deny, open, close | Dry, no reverb |

Create bus layout as `default_bus_layout.tres`. Hierarchy: loudest gameplay-critical (SFX lifts/errors) > UI > Music > Ambience.

### 2.2 Ducking and dynamics

| Rule | Trigger | Effect | Timing |
|---|---|---|---|
| D1 Ritual duck | Tier-up, close, Landmark ritual start | Ambience -8 dB, SFX (non-ritual) -4 dB; Music unchanged | 0.3 s attack, 1.0 s release |
| D2 Stinger duck | Any stinger playing | Music bed -6 dB under the stinger | 0.1 s attack, 1.5 s release |
| D3 Pause | Sim paused | Ambience -6 dB and low-pass 4 kHz; music continues; UI full | 0.4 s |
| D4 Urgent | Rung 3 cue | Music -6 dB, ambience -4 dB | 0.2 s attack, 2 s release |
| D5 Speed | 3x / 10x | Individual cues thinned; crowd beds crossfade up (see 3.3) | 1.0 s |
| D6 Zoom | Camera zoom | Crowd/footstep layer gain scales with zoom (far = bed only) | continuous |

Skipping a ritual stops its stinger with a 0.15 s fade and releases ducks at once.

## 3. Audio events

### 3.1 Rules

- **A. File id** follows `[category]_[context]_[name]_[variant].ogg`, mono for point SFX, stereo for music and beds. Variants are numbered `_01`, `_02`.
- **B. Priority** 0 (lowest) to 4 (highest), matching the notification ladder: 4 ritual, 3 urgent, 2 alert/lift critical, 1 normal feedback, 0 ambience. When voices are full, drop lowest priority, oldest first.
- **C. Cue budget:** per-event cooldown stops spam; "Cool" below is the minimum seconds between plays of the same id. Pick variants with no immediate repeat and +/-3% pitch, +/-1.5 dB random.
- **D. Global voice cap:** 24 simultaneous voices (web safe).

### 3.2 Event list

Type: L = loop, O = one-shot. Pri = priority, Vox = max voices.

**Ambience (bus Ambience)**

| File id | Trigger | Type | Var | Pri | Vox | Notes |
|---|---|---|---|---|---|---|
| `amb_tower_hum_loop` | Always in game | L | 1 | 0 | 1 | Soft HVAC, ducts, distant machinery; gain scales with floors built |
| `amb_city_day_loop` | 07:00-18:00 | L | 1 | 0 | 1 | Far street, birds, light traffic |
| `amb_city_evening_loop` | 18:00-22:00 | L | 1 | 0 | 1 | Softer traffic, crickets begin |
| `amb_city_night_loop` | 22:00-05:00 | L | 1 | 0 | 1 | Near-silent, occasional far siren-free hush |
| `amb_crowd_morning_loop` | 06:00-10:00 | L | 1 | 0 | 1 | Murmur, rolling bags, coffee cups; swells at rush |
| `amb_crowd_midday_loop` | 10:00-15:00 | L | 1 | 0 | 1 | Fuller, lunch chatter, cutlery hints |
| `amb_crowd_evening_loop` | 15:00-22:00 | L | 1 | 0 | 1 | Relaxed, lower register, event-hall glow |
| `amb_crowd_night_loop` | 22:00-06:00 | L | 1 | 0 | 1 | Sparse, a few distant voices |
| `amb_crowd_busy_10x_loop` | Speed 10x | L | 1 | 0 | 1 | Aggregated "busy building" tide that swells and fades with the day |

City and crowd beds crossfade over 6 s at boundaries; one city and one crowd bed active at once (plus 10x bed). Weekend uses the same beds with -3 dB crowd and music weekend variant (see §4).

**Lifts (bus SFX)**

| File id | Trigger | Type | Var | Pri | Vox | Cool |
|---|---|---|---|---|---|---|
| `sfx_lift_ding_std` | Standard car arrives (on-screen or within view floors) | O | 3 | 2 | 3 | 0.4 |
| `sfx_lift_ding_service` | Service lift arrives | O | 2 | 1 | 2 | 0.6 |
| `sfx_lift_ding_express` | Express lift arrives | O | 2 | 2 | 2 | 0.6 |
| `sfx_lift_door_open` | Car doors open | O | 3 | 1 | 3 | 0.2 |
| `sfx_lift_door_close` | Car doors close | O | 3 | 1 | 3 | 0.2 |
| `sfx_lift_motor_loop` | Car moving, on-screen only | L | 2 | 1 | 4 | - |

The ding is the signature sound (loop doc §10): soft brass-bell plus felt tone; three families, distinct by pitch and timbre (standard bright, service dull and lower, express two-note). Test at 1x for 30 minutes before approval. Beyond 4 visible cars, nearest wins; at 3x only the selected/visible lift dings; at 10x no dings (bed only). Motor loops attenuate with distance and pitch-follow car speed.

**Crowd and people (bus SFX)**

| File id | Trigger | Type | Var | Pri | Vox | Cool |
|---|---|---|---|---|---|---|
| `sfx_people_steps_wood_loop` | Zoomed close in quiet area | L | 2 | 0 | 2 | - |
| `sfx_motif_welcome` | New tenant/guest arrival (hotel check-in, move-in) | O | 2 | 1 | 1 | 20 |
| `sfx_motif_depart` | Tenant departs / check-out (reverse of welcome) | O | 2 | 1 | 1 | 20 |

**UI (bus UI)**

| File id | Trigger | Type | Var | Pri | Vox | Cool |
|---|---|---|---|---|---|---|
| `sfx_ui_button_click` | Any button press | O | 3 | 1 | 2 | 0.05 |
| `sfx_ui_button_hover` | Hover/focus (very quiet) | O | 2 | 0 | 1 | 0.08 |
| `sfx_ui_confirm` | Confirm, accept, Keep settings | O | 2 | 1 | 1 | 0.15 |
| `sfx_ui_deny` | Refused action in UI (soft, never buzzer) | O | 2 | 1 | 1 | 0.25 |
| `sfx_ui_panel_open` | Window/panel/menu opens | O | 2 | 1 | 1 | 0.1 |
| `sfx_ui_panel_close` | Window/panel/menu closes | O | 2 | 1 | 1 | 0.1 |
| `sfx_ui_toast_soft` | Rung 2 toast (one soft cue) | O | 2 | 2 | 1 | 4 |
| `sfx_ui_tick_note` | Rung 1 feed note (optional, off by default) | O | 2 | 0 | 1 | 5 |

**Build (bus SFX)**

| File id | Trigger | Type | Var | Pri | Vox | Cool |
|---|---|---|---|---|---|---|
| `sfx_build_place` | Facility placed (wood-and-brass settle thump) | O | 4 | 1 | 2 | 0.1 |
| `sfx_build_place_structure` | Lobby/slab run committed | O | 2 | 1 | 1 | 0.2 |
| `sfx_build_bulldoze` | Demolition (dry crumble plus dust puff, short) | O | 3 | 1 | 2 | 0.15 |
| `sfx_build_error` | Can't build here (soft muted knock, not a buzzer) | O | 3 | 2 | 1 | 0.3 |
| `sfx_build_drag_tick` | Drag-sizing step (per grid cell, pitch rises) | O | 1 | 0 | 1 | 0.06 |
| `sfx_build_lift_shaft` | Shaft cell added | O | 2 | 1 | 1 | 0.1 |

**Money and evaluation (bus SFX)**

| File id | Trigger | Type | Var | Pri | Vox | Cool |
|---|---|---|---|---|---|---|
| `sfx_money_in` | Income received (glass-coin chime, quiet) | O | 3 | 1 | 2 | 1.5 |
| `sfx_money_out` | Large spend/upkeep (lower, brief) | O | 2 | 1 | 1 | 1.5 |
| `sfx_eval_badge_flip` | Badge flip during close | O | 3 | 1 | 3 | 0.08 |
| `stg_eval_close_pos` | Quarter close, net positive (ledger motif, rising) | O | 1 | 4 | 1 | - |
| `stg_eval_close_neg` | Quarter close, net negative (same motif, level, gentle) | O | 1 | 4 | 1 | - |
| `sfx_eval_critic_arrive` | Critic visit (rung 2) | O | 1 | 2 | 1 | - |
| `sfx_eval_good_review` | Good review | O | 1 | 2 | 1 | - |

Short close (always at 10x): skip the wave and per-badge flips, play ledger stinger at -4 dB.

**Facilities (bus SFX; one-shot, positional by facility, only when on-screen at 1x)**

| File id | Trigger | Type | Var | Pri | Vox | Cool |
|---|---|---|---|---|---|---|
| `sfx_hotel_checkin_bell` | Guest checks in (reception bell) | O | 2 | 1 | 1 | 6 |
| `sfx_hotel_checkout` | Guest checks out (door, case roll) | O | 2 | 1 | 1 | 6 |
| `sfx_hotel_cleaning` | Crew cleans room | O | 2 | 0 | 2 | 8 |
| `sfx_phone_ring_soft` | Office phone, office busy | O | 3 | 0 | 2 | 8 |
| `sfx_office_typing_loop` | Office zoomed in | L | 1 | 0 | 2 | - |
| `sfx_snackbar_clink` | Snack Bar/Bistro lunch | O | 3 | 0 | 2 | 6 |
| `sfx_apartment_door` | Resident arrives/leaves home | O | 3 | 0 | 2 | 6 |
| `sfx_cinema_swell` | Cinema/Event Hall evening start | O | 1 | 1 | 1 | 60 |
| `sfx_security_beep` | Security Post dispatch (rung 2) | O | 1 | 2 | 1 | 10 |
| `sfx_event_urgent` | Fire, security scare, power cut (rung 3: distinct, short, never looped) | O | 3 | 3 | 1 | 20 |
| `sfx_power_cut_down` / `sfx_power_cut_up` | Lights/lifts stop and return | O | 1 each | 3 | 1 | - |
| `sfx_event_capsule` | Time capsule found | O | 1 | 2 | 1 | - |

Misc facility cues obey rung 0: they only play within view at 1x and fall away at 3x and above.

**Stingers**: see §4.

### 3.3 Speed behaviour

| Speed | Individual cues | Beds |
|---|---|---|
| Pause | UI only | Ambience -6 dB, low-passed |
| 1x | All cues within cooldown | Normal beds |
| 3x | Facility cues off; lift dings for selected lift only | Crowd bed +2 dB |
| 10x | No individual cues except stingers, UI, errors | `amb_crowd_busy_10x_loop` replaces time-of-day crowd bed, level follows population/clock |

## 4. Music plan

All original, composed as synthesized/sequenced material by us. Calm, long phrases, no percussion-heavy drive. Music never shows tension for problems (only a soft duck for rung 3). Loops 70 to 100 s, seamless, stereo OGG ~64 kbps.

| File id | Slot | Tempo | Key | Instrumentation | Feel |
|---|---|---|---|---|---|
| `mus_day_calm_loop` | Dawn to 10:00, and weekend day | 72 BPM | C major / A minor | Felt piano, soft vibraphone, warm pad, upright bass hints | Opening shutters, coffee |
| `mus_day_busy_loop` | 10:00-16:00 weekdays | 92 BPM | F major | Pizzicato strings, marimba, brushed shaker, soft bass | Busy but unhurried, "building at work" |
| `mus_evening_loop` | 16:00-22:00 | 66 BPM | D major | Electric-piano tone, clarinet-like reed pad, muted brass, slow bass | Golden light, going home |
| `mus_night_loop` | 22:00-05:00 | 54 BPM | E minor (open fifths) | Sparse piano, glass pad, low sine bass, airy chimes | Lit windows, near-silent city |
| `stg_tier_motif_I..V` | Tier-up (6 to 8 s, §5.3 of loop doc) | 80 BPM | G major | Same melody each tier; one more layer per tier (I: celesta; II: +piano; III: +strings; IV: +brass; V: +full pad, choir-like synth) | Doors opening; grows per tier |
| `stg_landmark_full` | Landmark finale | 80 BPM | G major | Full motif, all layers, resolved chord | Topping-out |

Stingers are also `stg_eval_close_pos/neg` (ledger, 3 to 4 s, C major, rising or level) and optional `stg_milestone` (2 s, first office, new record; small brass-and-bell).

Total tracks: 4 beds + tier motif (5 layered stems from one source: ship as 5 files, each under 150 KB) + landmark + 3 small stingers. Core request is 4 to 6 original tracks; the 4 beds plus tier and landmark are the 6.

Transitions: crossfade 4 s at the next bar between beds (time of day), never mid-phrase if under 2 s from the bar; weekend swaps busy for `mus_day_calm_loop`. Pause keeps music. Silence gaps of 20 to 40 s between tracks are allowed (calm, not wall-to-wall).

## 5. Production approach and budget

**Sourcing rules (in order):** (1) original, procedurally synthesized by us with a Python script (`tools/audio/synth_*.py`, numpy/scipy, fixed seeds so output is reproducible), output released CC0; (2) CC0 recordings; (3) properly licensed (CC-BY with attribution acceptable only if credited in-game). No SimTower sounds, melodies, or anything derived. No AI-generated audio unless the director approves and its licence is recorded.

**Licence record:** `assets/audio/LICENSES.md`, one row per file or pack: file id, source (synth script + commit, or URL), author, licence, date added, attribution needed (Y/N). A file with no row fails review. Pending: this file does not exist yet; create it with the first import.

**Formats:** OGG Vorbis; SFX mono 44.1 kHz q3 (~96 kbps); beds stereo 44.1 kHz q2; music stereo 44.1 kHz ~64 kbps. Loops authored to loop at zero crossings, import Loop on, no loop point click. Peak -1 dBTP; loudness targets: UI -22 LUFS short-term, SFX -18, ambience -28, music -20 LUFS integrated.

**Size budget (web, total under 8 MB):**

| Group | Budget |
|---|---|
| Music beds (4 x ~600 KB) | 2.4 MB |
| Tier stems, landmark, stingers | 1.2 MB |
| Ambience loops (9 x ~150 KB, 20 to 30 s, mono or narrow stereo) | 1.4 MB |
| SFX and UI (about 120 files, 5 to 15 KB avg) | 1.2 MB |
| Reserve | 1.8 MB |
| **Total** | **~8 MB cap, target 6.2 MB** |

No streaming of large files: music loops load fully (each under 1 MB); load ambience and the active music slot first, others lazily after the menu. Web audio starts only after first user input (menu click), so start music/ambience from the first click.

**Review gate:** lift dings tested 30 min at 1x; close/tier stingers played 60 times back to back (must stay pleasant); every cue checked at 3x and 10x aggregation; loudness check on the final mix.

## 6. Settings contract (for the separate settings thread)

Settings file is separate from the tower save (ux-spec §2); applied live.

| Key | Type | Default | Maps to |
|---|---|---|---|
| `audio.master` | float 0..1 | 1.0 | bus `Master` |
| `audio.music` | float 0..1 | 0.8 | bus `Music` |
| `audio.ambience` | float 0..1 | 0.8 | bus `Ambience` |
| `audio.sfx` | float 0..1 | 0.9 | bus `SFX` |
| `audio.ui` | float 0..1 | 0.8 | bus `UI` |
| `audio.mute` | bool | false | mutes `Master` (restores prior volume) |
| `audio.mute_unfocused` | bool | true | mute when window loses focus |
| `audio.captions` | bool | false | sound-cue captions (UI/accessibility) |

Volume to dB: `db = linear_to_db(v)` with v 0 treated as bus mute; the per-bus default dB in 2.1 is the baseline, the slider only adds a user offset relative to it (bus_dB = default_dB + linear_to_db(v)).

**Mismatch to resolve (ux-spec §2 Audio tab):** it lists Master, Music, Effects, Ambience, **Lift chimes**, not our `UI` bus. Proposal: rename "Effects" to "Sound effects" (`audio.sfx`), add "Interface" (`audio.ui`), and fold "Lift chimes" under SFX unless the director wants a dedicated `Lift` sub-bus (child of `SFX`, key `audio.lifts`). Ux-designer to decide; keys above are the contract either way.

Reduced-ceremonies option (loop doc §5.3) shortens stingers: the `stg_tier_motif_*` files must support an early cut at 3 s.

## 7. Open questions for the director

1. Dedicated Lift chime slider (extra bus) or fold under SFX?
2. Music during pause: keep (current) or lower further?
3. Is optional rung-1 tick sound on by default (recommended off)?
4. Any synth-only constraint on music, or hand-sequenced/MIDI-rendered allowed?
