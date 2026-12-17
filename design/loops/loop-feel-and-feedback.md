# OpenTower: Loop Feel and Feedback (draft v0.1)

> **Owner:** creative-director. **Status:** draft for director (Tsuda) review, 2026-12-17.
> **Scope:** the *experience* of the four loops in GDD §3: emotion, feel, feedback, pacing,
> ritual, failure tone, readability, risk. **Not in scope:** mechanics, thresholds, costs, rates.
> Those live in [core-loops.md](core-loops.md) (game-designer), and where this file needs a
> number it points there instead of inventing one. Timings in this file are *presentation*
> timings (how long a ceremony or animation lasts in real seconds) and are tunable.
> **Source of truth:** [../GDD.md](../GDD.md). If this file and the GDD disagree, the GDD wins
> until the director approves a change.
> **Originality:** OpenTower plays like the classic tower sims but every name, look, sound and
> line of text here is ours. Nothing in this file describes or imitates another game's art,
> audio, UI or copy.

---

## 0. The through-line

**Core fantasy:** *you are the quiet genius behind a building that works.* Nobody in the tower
knows your name. They just notice that the lift came quickly, the lunch queue was short and the
room was clean. The reward is watching thousands of small lives run smoothly because of choices
you made.

**The one feeling we are selling:** *the tower hums.* Every loop is built to move the player from
"it jams" to "it hums", over and over, at bigger and bigger scales.

**Pillars (proposed in the game brief, used here as the test for every choice):**

| # | Pillar | Short test |
|---|---|---|
| P1 | **Movement is the game.** | If a feedback element does not help the player see or improve how people move, it is decoration and must be cheap. |
| P2 | **A tower with neighbours.** | Feedback for a facility always shows its relationship to what is above, below and beside it. |
| P3 | **Calm, readable, fair.** | No feedback shouts. Every problem is visible before it hurts and names its cause and a lever. |

**Target aesthetics (MDA, ranked):**
1. **Challenge** (logistics puzzle: the lift and layout problem).
2. **Expression** (my tower, my stack order, my skyline).
3. **Submission** (calm, watchable, a sim you can leave running and enjoy).
4. **Discovery** (new facilities, new behaviours each tier; "oh, that's why they're stressed").
5. **Fantasy** (builder of a city landmark).

Sensation, Narrative and Fellowship are supporting only. We do not build a story campaign.

**Psychology anchors.** Competence is the main need (P1, the puzzle); Autonomy comes from
free layout and lift programming; Relatedness is light and comes from the people: watching a
named office worker get to their desk on time is a small, real warmth. Flow is held by letting
the player choose the tempo (pause and four speeds) and by never forcing a reaction faster than
the slowest speed allows.

---

## 1. Feedback language (shared by all loops)

Before the loops, the rules that every loop speaks in. Specialists should read this section first.

### 1.1 The four channels and what each is for

| Channel | Job | Never used for |
|---|---|---|
| **In-world** (sprites, lighting, people, the building itself) | The truth. Everything important is first visible *in the tower*. | Text walls, numbers floating everywhere |
| **Audio** | Rhythm and texture of the day; tells you something happened off-screen | Alarms that loop; the only signal for anything |
| **UI** (top bar, docks, overlays, panels) | Precise numbers, causes, levers | Celebrations that block play (except the rituals in §6) |
| **Notifications** (problem feed, toasts) | "Look here" with a jump-to | Nagging, repeating, stacking the same issue |

### 1.2 The notification ladder

Every event in the game is assigned exactly one rung. Rungs are the main defence against nagging.

| Rung | Name | Form | Interrupts? | Examples |
|---|---|---|---|---|
| 0 | **Ambient** | In-world only (animation, light, sound) | No | A lift arrives; a shop gets busy; a resident comes home |
| 1 | **Note** | Line in the problem feed, no sound or a soft tick, groups with similar notes | No | A queue is getting long; a room is dirty |
| 2 | **Alert** | Feed line plus a short toast near the top bar, one soft cue | No | Tenant has given notice; pests found; critic arrives |
| 3 | **Urgent** | Toast plus feed plus a distinct cue; speed drops to 1x if above it (option, default on) | Slows only | Fire; security scare; power cut |
| 4 | **Ritual** | A short authored sequence (§6) | Pauses sim briefly, always skippable | Tier-up; Landmark; first-time quarter close |

Ladder rules:
- **One issue, one line.** A feed line updates in place (count, severity) instead of adding new lines.
  "3 floors with long lift waits" beats three lines.
- **Escalate, do not repeat.** A Note becomes an Alert only when its state gets worse (for example an
  office goes from amber to red), never because time passed.
- **Cool-down.** After the player inspects or dismisses an issue, it stays quiet until its state
  changes. The exact cool-down is a tuning knob (UI programmer and game-designer).
- **Nothing above rung 2 is caused by normal play.** Rush hour is not a problem; it is the day.
- **Rung 3 must be rare.** Target: on average no more than one Urgent per in-game quarter in a
  normal tower. If playtests show more, the event rates are wrong, not the player.

### 1.3 The three "never alone" rules (readability)

1. **Never colour alone.** Every colour-coded state also has a **shape**, an **icon** or a
   **pattern**, and a text label on hover. Required pairings are in §8.
2. **Never sound alone.** Every audio cue that carries information has a visual equivalent
   (an icon pulse, a feed line, a caption when captions are on).
3. **Never motion alone.** Anything signalled by animation (shaking, flashing, bouncing) also
   has a static form, so "reduce motion" loses no information.

### 1.4 Palette discipline

GDD §12 reserves **signal amber `#F2B33D` for selection and "interactive"** and **alert red
`#D9534F` for problems only**. The evaluation scale (green, amber, red in GDD §3) collides with
the first rule. Recommendation (see Open Questions): the evaluation "warning" state uses a
separate **caution ochre** that is clearly not the selection amber, always paired with its
triangle shape, and the UI word stays "amber" only if the director prefers it. Red stays
problems-only: no red in decoration, branding or celebrations.

### 1.5 Speed-aware feedback

The player will spend much of a session at 3x or 10x. Feedback must scale:

| Speed | In-world | Audio | Notifications |
|---|---|---|---|
| Pause | Everything frozen, overlays and panels fully usable, a calm "paused" frame | Ambience dims to a soft bed, music continues | Feed fully usable |
| 1x | Full animation detail | Individual cues (single chimes, footsteps in quiet areas) | Normal |
| 3x | Small per-person animations simplified | Individual cues thinned; crowd beds carry the texture | Normal |
| 10x | People read as flows; per-event animations shortened or skipped | Aggregated: no individual chimes, a "busy building" bed that swells and fades with the day | Rung 1 batches until speed drops; rung 2+ shown |

At 10x the tower should look like a time-lapse of a real building: light rolling across the
windows, crowds as tides. That is a beautiful image in its own right, and part of Submission.

---

## 2. Loop 1: Minute to minute (place, tune lifts, read problems, fix them)

### 2.1 Emotional arc and pillars

**Arc (one cycle, 30 seconds to 5 minutes):**
*Intent* ("this floor needs homes") -> *craft* (placing, aligning, the satisfying snap) ->
*anticipation* (unpause, watch the first people find it) -> *diagnosis* ("why is that queue
growing?") -> *insight* ("the lift does not stop at 12") -> *relief and pride* (the queue melts).

**Pillars:** P1 most of all (lifts, stairs, queues), P2 (placement shows neighbour effects
before you commit), P3 (pause is always available; no action needs reflexes).

**Aesthetics:** Challenge, Expression.

**Experience target (the moment we design for):** *It is the player's first weekday morning.
Office workers spill out of the lobby and bunch at a single lift. The player pauses, opens the
lift editor, adds a car, unpauses. Within the same rush the crowd thins and the floor tiles under
the waiting spot fade from warm to cool. The player did not read a tutorial. They saw it and
fixed it.*

### 2.2 Feel goals

- **Placement is tactile.** Ghosts snap to the grid with a short, soft click; valid ghosts are
  bright, invalid ones are hatched with an icon saying why (no support, no room, tier locked,
  no funds). The commit has weight: a short construction beat (scaffold or frame drawn in,
  then the interior cutaway "fades up" with the lights coming on).
- **Consequences are previewed, not discovered after.** While a ghost is held, its neighbour
  effects show on the facilities around it as small like and dislike glyphs (P2). Cost shows at
  the cursor. Lift ghosts show their reach (which floors they span).
- **Fixes show results inside one day.** Any lever the player pulls (adding a car, changing stops,
  moving a snack bar) should produce a visible change within the same in-game day at 1x, ideally
  within the current rush. If a mechanic's payoff is slower than that, the feedback must show the
  trend starting (an arrow, a fading tint) even if the number has not moved yet.
- **Undo is guilt-free.** Undo is fast, silent and complete (GDD §9 says 100 % refund). Players
  experiment more when mistakes are cheap.
- **Inspecting is a pleasure, not a chore.** Clicking a facility opens the right dock with the
  interior visible in a zoomed vignette, the people inside, and the "why" of its state.

### 2.3 Feedback by key event

| Event | In-world (visual) | Audio | UI | Notification rung |
|---|---|---|---|---|
| **Hover / ghost** | Ghost with soft outline; neighbour glyphs light up on adjacent units; invalid = hatched + reason icon | Very quiet tick on grid snap (off at 10x) | Cost and size at cursor; locked items show tier needed | 0 |
| **Place a facility** | Frame-in, then interior fades up room by room; lights come on; a small dust puff | Short build "thunk" plus a light rising tone; varies per category so offices and homes sound different | Funds tick down in top bar with a small delta | 0 |
| **Place a floor slab** | Slab slides in, skyline behind shifts subtly as the tower gets taller | Low structural thud | Height indicator in mini-map grows | 0 |
| **Facility gets its first occupant** | Tenant arrival: movers or a small group arrive, the room picks one of its **visual variants** (different furniture set, wall art, plants) so each unit becomes "someone's" | A friendly two-note "welcome" cue, quiet | Info panel shows the tenant | 0 (first-ever of a type: 1, as a positive note) |
| **A lift arrives** | Car settles with a tiny ease; doors open; people step out then in; floor indicator above the doors updates | Original soft chime, different timbre per lift type (standard, express, service); pitch rises slightly with floor height | Lift panel shows car load | 0 |
| **Queue grows** | People bunch at the shaft; their posture changes (shifting weight, checking watch); floor tile under the queue warms in the lift overlay | Crowd murmur gets a little denser near that shaft when zoomed in | Lift overlay; shaft panel shows wait time | 1 when over the designer's threshold |
| **Fix works** | The bunched crowd boards and the warm tint fades | A small resolving chord when a long-standing Note clears (once, not every time) | The feed line ticks to "resolved" and fades | 0 |
| **Bulldoze** | Interior lights go out, then a quick dismantle | Muted, not destructive-sounding | Refund shown | 0 |
| **Undo** | Instant reverse, no animation | Nothing | Funds restored | 0 |

### 2.4 The lift editor feel

The lift editor is where P1 lives and is the most likely place to become opaque.
- **Show intention, not just state.** Each car shows a small arrow and its next stop. Dispatch is
  "simple and visible" (GDD §7), so the player should be able to predict any car's next move.
- **Edits preview live.** Toggling a stop immediately greys or lights that floor on the shaft in
  the world, not only in the panel.
- **Time blocks read like a day.** The time-block row (weekday morning, midday, evening, night,
  weekend) is drawn as a strip with sky colours behind it, so the player connects "morning mode"
  to "the morning rush" they just watched.
- **Presets first, detail second.** Offer named presets (for example "office tower", "homes",
  "hotel") that fill the time blocks; the full grid is one click deeper. Names are ours.

### 2.5 Pacing across a 10-hour playthrough

| Hour | What minute-to-minute feels like |
|---|---|
| 1 | Discovery. Every placement is new. One or two lifts. Problems are single and obvious. |
| 3 | Juggling. Several shafts, hotels need cleaning, first neighbour conflicts. Pausing to think becomes a habit, and that is good. |
| 6 | Mastery. Sky lobbies and express lifts turn the puzzle into network design. The player places whole floors at once and tunes lifts by time block. |
| 10 | Stewardship. Fewer, larger, more deliberate actions. Small tweaks with big effects. The player spends more time watching and less time fixing. |

### 2.6 Risks and mitigations

| Risk | Why it hurts | Mitigation |
|---|---|---|
| Lift micromanagement becomes busywork in big towers | Tedium; the main skill turns into data entry | Presets; copy settings from one shaft to another; multi-select shafts; editing one block can apply to all weekdays |
| Dispatch feels random | Breaks trust (P3) | Visible next-stop arrows; "why is this car going there" on hover |
| Placement mistakes found only after a quarter | Feels unfair | Neighbour preview on the ghost; likes and dislikes always in the info panel (GDD §8) |
| Too many tiny problems | Nagging | Grouping and cool-downs (§1.2); the feed sorts by impact, not by time |
| Repetitive build actions at scale (filling 30 identical floors) | Tedium, hand strain | Drag to place a row; "copy floor" (proposal, needs game-designer and producer costing) |

### 2.7 Design test

We will know this loop feels right if, in a first-session playtest, players **fix their first
lift queue without being told how**, and describe the fix in their own words ("it needed to stop
there"). If they cannot say why the queue formed, the feedback has failed.

---

## 3. Loop 2: The day (morning rush, lunch, evening rush, night; weekdays vs weekend)

### 3.1 Emotional arc and pillars

**Arc (one day, about 2 real minutes at 1x):**
*Quiet dawn* (calm, the tower waking) -> *morning rush* (tension, the test) -> *settled
morning* (relief, the tower working) -> *lunch* (a smaller, playful test; food and shops come
alive) -> *afternoon lull* (a breathing space, the natural time to build) -> *evening rush*
(second test, flows reversed) -> *evening life* (warm lights, residents home, events and cinemas
on later tiers) -> *night* (rest, the "postcard" moment, a natural place to pause or speed up).

The weekend is a different shape: no office rushes, a slower, warmer mood, more visitors and
leisure. It should feel like the tower exhaling.

**Pillars:** P1 (the day is a rhythm of movement tests), P2 (neighbours matter more at certain
times: lunch noise beside offices, evening crowds beside homes), P3 (rushes are predictable
every day, so the player can prepare).

**Aesthetics:** Challenge (rushes), Submission (the rhythm itself), Sensation (light and sound
across the day).

**Experience target:** *At 10x the player watches a full weekday go by: the window lights roll on
at dusk floor by floor, a cinema fills up, then the tower dims to a few lit homes and a night
guard's office. They slow to 1x just to watch a single lift carry the last resident home.*

### 3.2 Feel goals

- **You can read the time without the clock.** Sky colour, window light, which rooms are busy,
  the density of people and the soundscape all tell the time of day. The clock confirms it.
- **Rushes are a known test, not an ambush.** The player learns the shape of a day within the
  first few days. A subtle pre-rush cue (sky brightening, lobby doors opening, the first commuters
  arriving outside) gives a moment to pause and check before the peak.
- **The tower has a personality per time.** Offices are the stars of the morning; food at lunch;
  homes, hotels and entertainment in the evening; the tower at night belongs to residents.
- **Weekend is a reward, not a dead time.** Different music, more families and visitors, shops
  and leisure busy, offices dim. A player who only builds offices sees a quiet, slightly lonely
  weekend: an invitation to diversify, not a penalty.

### 3.3 Feedback by key event

| Event | In-world (visual) | Audio | UI | Rung |
|---|---|---|---|---|
| **Dawn** | Sky warms; first window lights; lobby staff arrive | Ambience shifts from night to early city; birds or distant traffic, original recordings or synthesis | Clock; time-block strip in the top bar highlights "morning" | 0 |
| **Rush hour starts** | Commuters stream in from the street (and later the transit hub and car park); lobby fills; queues form at shafts | Crowd bed rises; lift chimes get more frequent; music gains a light rhythmic layer | A small "rush" marker on the time strip (not a warning) | 0 |
| **Rush handled well** | Queues stay short; people walk briskly with neutral posture | Crowd bed is busy but even | Nothing extra; good is the default | 0 |
| **Rush struggling** | Queues bunch; people show impatience poses; stress tint rises on the people in queues | Crowd murmur gets slightly more restless near the jam (zoomed in only) | Lift overlay hot spots; one grouped feed Note for the worst shafts | 1 |
| **Lunch** | Office workers flow to snack bars and bistros; tables fill in the cutaways | Cutlery and chatter in food rooms (zoom dependent) | Food rooms show "busy" icon in the info panel | 0 |
| **Evening rush** | Flow reverses: offices empty top to bottom, homes fill; lights switch from office white to home warm | Crowd bed rises, then softens | Same as morning | 0-1 |
| **Night** | Most windows dark; a few homes lit; hotel corridors dimmed; street lamps; cleaning crews visible on hotel floors | Quiet bed, an occasional lift chime, a soft night music layer | Time strip "night" | 0 |
| **Weekend morning** | Late start; families, visitors; shops open; offices dark with a security light | Lighter, brighter music variant | Day name shows "weekend" | 0 |

### 3.4 People as feedback

People are the most important feedback element in the game. Rules for them:
- **Stress shows in three ways at once:** a body cue (posture, pace, a small gesture), a colour
  tint, and above a high threshold a small icon above the head. Colour alone never carries it (§1.3).
- **Calm people look content,** not just "not stressed": a small idle (reading a phone, chatting
  in pairs) makes a healthy tower look alive.
- **Roles are readable by silhouette** (office worker, resident, hotel guest, visitor, staff), not
  only by colour. Clothing shapes and carried items do the work.
- **Click any person** to see their role, where they are going, their stress and its main cause.
  Following one person through a day is an optional pleasure (proposal: a "follow" camera button
  in the person panel; game-designer and UI to cost).

### 3.5 Pacing across 10 hours

| Hour | What the day feels like |
|---|---|
| 1 | A small daily rhythm with a few dozen people. The player learns the shape of a day. |
| 3 | Rushes are real tests. Hotels add a second rhythm (check-in, check-out, cleaning). |
| 6 | The day is layered: offices, homes, hotels, shops and entertainment peak at different times. The player now designs *for* the day (time-block lift modes). |
| 10 | Thousands of people. The day is a tide. The player mostly reads it at 10x through overlays and only zooms in for detail or pleasure. |

### 3.6 Risks and mitigations

| Risk | Mitigation |
|---|---|
| Days become identical and boring by hour 5 | Each tier adds a new daily rhythm (hotels, evening entertainment, transit commuters); weekends differ; cosmetic seasons and the year-end skyline event vary the look |
| At 10x nothing is readable | Overlays are designed for 10x first; people become flows; the overlay legend is always visible when an overlay is on |
| Rushes feel like constant emergencies | Rushes are never Alerts; only persistent, worsening jams make a Note |
| Night is dead time | Night is the natural build and plan window; the "postcard" view rewards it; at 10x night passes quickly by design |

### 3.7 Design test

Show a playtester a screenshot with the clock hidden. They can tell the rough time of day and
whether it is a weekday. Show them a 10x clip; they can point to the worst shaft.

---

## 4. Loop 3: The quarter (settlement and evaluation)

### 4.1 Emotional arc and pillars

**Arc (one quarter, 4 in-game days):**
*Fresh start* (new quarter, plans) -> *working days* (watching amber spots) -> *the weekend*
(a gentler day, last chance to fix things) -> *the close* (anticipation, then the reveal) ->
*verdict* (pride or "I know what to fix") -> *reinvest* (new funds become the next floor).

**Pillars:** P3 above all (the close is a fair, visible judgement with no surprises), P2
(evaluations show neighbours as causes), P1 (most bad evaluations trace back to movement).

**Aesthetics:** Challenge (a scorecard), Expression (the finance graph as a story of my tower).

**Experience target:** *The quarter closes. A soft wave rolls up the tower from the lobby, and
evaluation badges flip on one floor after another: mostly green, two amber. The funds counter
rolls up. The player clicks one amber badge and reads "Long lift wait (main cause), noisy
neighbour: Snack Bar below." They already know what they will do next quarter.*

### 4.2 Feel goals

- **No surprise reds.** A facility should never show red at a close without having shown amber
  during the quarter (where the mechanics allow it). The live "trending" state in the info panel
  is the forecast; the close is the confirmation.
- **The close is a small treat, not an interruption.** It lasts a few seconds, never blocks
  input, and gives one clear headline.
- **Money feels earned.** Income arrives as a visible flow into the top bar, not just a number change.
- **Every verdict has a "why".** Each evaluation can be expanded into its top causes (the
  designer decides how many and how they are weighted; we present them in plain words).

### 4.3 The quarter close ritual ("the close")

The close is our most frequent ritual. It must stay pleasant on the 60th repetition.

**Full version** (first close of a session and the first few closes of a new game; also on demand):
1. Sim keeps running at the current speed (no pause), unless the player turned on "pause at
   quarter close" in Options (default off; see Open Questions).
2. A soft light wave rises from the lobby to the top floor over about 2 seconds of real time.
3. As it passes each facility, its evaluation badge flips in (shape plus colour, §8).
4. Coins or a light trail flow from income facilities toward the funds counter; upkeep is a
   smaller trail out. The counter rolls to the new value with a net delta (+ or -).
5. A small summary card slides in at the edge (not centre screen) with exactly three lines:
   **Net result**, **Biggest win**, **Biggest worry**, each with a jump-to. "Open report" opens
   the full finance report (GDD §9).
6. The card fades on its own after a few seconds or on any click. It is never a modal.

**Short version** (default after the player has seen a few closes, or always at 10x):
the badge flip and funds roll happen without the wave; the summary card still appears.

**Audio:** a warm, short "ledger" motif (original): a few notes, rising when net is positive,
level and gentle when negative. **Never a sad or harsh sting.** A bad quarter is information,
not punishment.

### 4.4 Evaluation colours and their presentation

| State | Colour (overlay palette) | Shape | Icon | In-world cue on the room | Plain-word label |
|---|---|---|---|---|---|
| Good | Leaf green | Circle | Check | Room looks lived-in: lights warm, plants healthy, a tenant detail visible | "Doing well" |
| Warning | Caution ochre (not signal amber, see §1.4) | Triangle | Exclamation | Subtle: a tenant looking at a clock, a stack of papers, a dim lamp | "Needs attention" |
| Failing | Alert red | Octagon | Cross | Packing boxes start to appear; one light off | "At risk of leaving" |
| Vacant / not rated | Neutral grey | Dashed square | None | Vacant variant with dust sheets | "Vacant" |

Rules:
- Badges are hidden in normal view and appear in the evaluation overlay and at the close, so the
  beautiful interiors are not covered by icons all the time. The in-world cues carry the state
  quietly in normal view.
- Each badge shows a **trend arrow** (up, flat, down) since last quarter, so improvement is visible
  even before the colour changes. Improvement is the feeling we most want to reward.
- The colour-blind palette (GDD §11) changes hues only. Shapes, icons and labels never change.

### 4.5 Pacing across 10 hours

| Hour | What the quarter feels like |
|---|---|
| 1 | The first close is a delightful surprise: "I get paid!" Full ritual, clear explanation of what an evaluation is, the first quarter is forgiving by design (mechanics in core-loops.md). |
| 3 | The close becomes a check-up. The player starts reading the finance graph and the biggest worry line. |
| 6 | The close is a management review: the player checks trends and the categories, and plans big projects quarter by quarter. |
| 10 | The close is a heartbeat. Short version, quick glance, the graph is a history of the tower. |

### 4.6 Risks and mitigations

| Risk | Mitigation |
|---|---|
| Report fatigue (the close is skipped and ignored) | Three-line summary only; full report opt-in; short version after the first few |
| Evaluations feel opaque or arbitrary | Plain-word top causes; trend arrows; a live "if the quarter ended now" state in the info panel |
| A red evaluation feels like punishment | Red is shown as "at risk", with the cause and a lever; tenants leave only after a second red (GDD §6), and the first red says so plainly |
| Waiting for money is boring (a known genre criticism) | Make waiting watchable (10x time-lapse beauty), always show the next affordable goal, and keep the cost and income tuning that shortens waits (game-designer) |
| Too many closes per hour at 10x | Short version; never more than one card on screen; cards from consecutive closes merge |

### 4.7 Design test

After a playtester's third quarter, ask "what is your tower's biggest problem right now?". They
answer correctly and name the cause. If they need to open three windows to find it, the summary
card is wrong.

---

## 5. Loop 4: Long term (Prestige tiers I to V, then the Landmark)

### 5.1 Emotional arc and pillars

**Arc (the whole playthrough):**
*Humble start* (an empty lot, a lobby, "can I make this work?") -> *first growth* (I) ->
*opening up* (II: hotels, a second daily rhythm, the first real events) -> *becoming a city*
(III: entertainment, express lifts, sky lobbies, services) -> *prestige* (IV: the critic, the
penthouse, the tower is now famous) -> *connected* (V: the transit hub, the tower joins the city)
-> *crowning* (the Landmark) -> *the afterglow* (keep playing; the tower lives on).

**Pillars:** all three. Each tier should add a new **movement** problem (P1), a new
**neighbour** relationship (P2), and a clear, visible checklist (P3).

**Aesthetics:** Fantasy (builder of a landmark), Discovery (each tier unlocks new behaviour),
Expression (the skyline is mine).

**Experience target:** *The population crosses the line and the last requirement ticks. Time
slows. The camera pulls back to frame the whole tower against the sky. The tower's crown changes
shape and lights up. New buttons unfold in the build bar. The player immediately zooms back in
to try one.*

### 5.2 Feel goals

- **The goal is always visible.** The top bar shows the current tier and progress to the next.
  The Tower report lists every requirement as a checklist with ticks, each with "how to get it"
  text. The player is never confused about what to do next.
- **Progress is felt between tiers, not only at them.** Population milestones within a tier get
  small, ambient recognitions (a rung 1 positive note, a new background skyline detail, a
  new lobby decoration). The gaps between tiers grow, so these small beats matter more later.
- **The tower itself shows its tier.** Proposal: a **crown** element always sits on the topmost
  floor and changes per tier (for example a simple flag, then a lit sign, then a spire, then a
  beacon, then a larger lit crest). It rises with the tower as floors are added. At a glance, in
  the world, you know your tier. (Art cost: 5 crown designs. The Sky Garden need not be on the top floor, GDD §5, so it cannot replace the crown; whether the Landmark changes the crown is for the art director to decide.)
- **Unlocks feel like doors opening, not lists growing.** A new facility type introduces itself
  once with a short info card (what it does, who uses it, what it likes and dislikes) and an
  example interior.
- **Required services feel like care, not chores.** Security, clinic and recycling are framed as
  the tower looking after its people, with visible benefit (a guard walking the halls, a clinic
  with a calm waiting room), not as taxes.

### 5.3 The tier-up ceremony

Length target: about 6 to 8 seconds of real time, **skippable** with any click or key after the
first second, and shorter for players who choose "reduce ceremonies" in Options.

1. **Hold.** The sim pauses (or drops to 1x and holds; see Open Questions). Ambience dims.
2. **Pull back.** The camera eases out to frame the whole tower (or the top of it if the tower is
   very tall), with the sky behind.
3. **The crown.** The old crown lowers or folds away and the new one rises and lights.
   Light runs down the tower's edges from the crown to the lobby.
4. **The city notices.** A small, local reaction in the skyline background: windows in nearby
   buildings light, birds lift, street traffic briefly brightens. Never fireworks (those belong
   to year end and the Landmark).
5. **Title card.** "Prestige II" (our name), with one line naming what this tier opens up, in
   plain words. No boasting copy.
6. **Doors open.** The camera eases back to where the player was. The build bar tabs with new
   items get a gentle glow and a "new" tag that disappears when hovered.
7. **Control returns** at the speed the player had.

**Music:** a short original **tier motif**. The same melody each time, with one more instrument
or harmony layer per tier, so tier V sounds like the fullest version of tier II. The motif later
returns in the Landmark finale in full.

**The tier-up must never land in the middle of an Urgent event.** If a fire is active, the
ceremony waits until it is resolved (the top bar shows "Prestige II reached" meanwhile).

### 5.4 The Landmark finale

This is the end of the main arc and the single biggest moment in the game. It should feel like
a **topping-out**: the building is complete and the city celebrates it.

1. **The trigger** (the Landmark check passes at quarter close: tier V held, 11,000 people and
   80 % content for 4 quarters, 3 Sky Lobbies, and a Sky Garden on floor 50 or higher with an
   Express Lift stop; conditions in GDD §5 and core-loops.md 4.3). The ceremony plays at the next
   06:00 and the sim pauses.
2. **Dusk.** The sky shifts to golden hour regardless of the real in-game time (a presentation
   choice, restored after).
3. **Lights from the ground up.** Starting at the lowest underground floor, every facility's
   lights come on in a rising wave, floor by floor, to the top, with the people inside visible
   in the cutaways: workers, residents, guests, staff.
4. **The garden opens.** The camera arrives at the Sky Garden as it blooms: trees, lights, the
   first visitors stepping out of the express lift.
5. **The city answers.** The whole background skyline lights up in response and a fireworks or
   light display (distinct from the year-end one: different colours and shapes) frames the tower.
6. **Full tier motif**, all layers, ending in a resolved chord.
7. **The tower's story card.** A calm, scrollable card with stats about *this* tower: days
   played, people who called it home, the busiest lift, the longest-serving tenant, the
   floor count, a few personal highlights (first office, first critic review). Optionally a
   screenshot postcard the player can save.
8. **"The tower lives on."** The player returns to the tower; Landmark status shows in the top
   bar for good. Play continues with no new mechanics required; the game does not end.

### 5.5 Pacing across 10 hours (the long arc)

These are **feel targets**, not tier timings. The game-designer owns when tiers land; if their
numbers put the player somewhere very different at these hours, we should reconcile together.

| Hour | Player feeling | Likely place in the arc | What we must deliver |
|---|---|---|---|
| 1 | Curiosity and first competence: "I get how this works and I want more." | Tier I, close to II | Clear first goal; first close; first lift fix; first tier-up in reach or just reached |
| 3 | Growing ambition and juggling: "There's more here than I thought." | Tier II, approaching III | Hotels and cleaning; first fire handled well; Security Post as an obvious next step |
| 6 | Mastery and scale: "I'm designing a city, not a building." | Tier III to IV | Sky lobbies and express lifts; first critic visit as a tense, fair test; tower becomes visually impressive |
| 10 | Pride and stewardship: "Look at what I built." | Tier V to Landmark | The final climb has visible progress; the finale lands; the player wants to screenshot and keep going |

**The danger zone is hours 5 to 8**, where tier gaps are widest and novelty is lowest. Mitigations
in §5.6.

### 5.6 Risks and mitigations

| Risk | Mitigation |
|---|---|
| Mid-game plateau (waiting for population) | Visible sub-milestones; each tier introduces a new rhythm and problem; optional events give variety; the 10x time-lapse is itself a pleasure |
| Requirements unclear (classic genre problem: rules found only by play) | Tower report checklist with plain "how to get it"; requirements also shown in the tier tooltip; the critic visit explains afterwards what went well or badly |
| A failed critic visit feels like a wall | The review card names the causes (trip too long, room not clean) and the next visit is clearly signposted; framed as "come back" not "failed" |
| Landmark too far away to feel motivating | The Sky Garden appears early in the build bar as a locked, visible goal with its requirement list |
| The finale is a dead end | "The tower lives on": continued play, sandbox, and the story card as a save-worthy memory |
| Ceremonies become annoying on replay | All rituals skippable and shortenable in Options; never repeat the long version for the same tier in one save |

### 5.7 Design test

At the end of a full playthrough, players can name their tier progression in order and recall
the Landmark moment unprompted. In a satisfaction survey, the finale rates as the high point,
and at least some testers keep playing after it.

---

## 6. Ritual and celebration summary

| Ritual | Frequency | Length (real time) | Interrupts | Skippable | Key motif |
|---|---|---|---|---|---|
| First occupant of a new facility type | A few times per game | ~1 s | No | n/a | "Welcome" two-note cue |
| Quarter close (full) | First few, then on demand | ~3 to 4 s | No | Yes (any click) | Ledger motif |
| Quarter close (short) | Every quarter | ~1 s | No | n/a | Shortened ledger motif |
| Population sub-milestone | Several per tier | ~1 s | No | n/a | Small chime, lobby decoration appears |
| Critic review result | Once or a few times | ~3 s card | No | Yes | Short neutral motif, warm if good |
| Tier-up | 4 times | ~6 to 8 s | Brief hold | Yes | Tier motif, one more layer each time |
| Year-end skyline | Once per in-game year | ~3 s ambient | No | n/a | Seasonal theme (original) |
| Landmark finale | Once | ~30 to 45 s plus story card | Yes | Yes (after first few seconds) | Full tier motif |

Rule of thumb: **the rarer the ritual, the longer and grander it may be.** Anything that happens
every few minutes gets at most a second.

---

## 7. Failure states: tone and communication

**Principle.** Failure in OpenTower is a slow drift you can always see coming (brief, P3). We
communicate it like a good building manager's assistant: calm, specific, solution-first. Never
guilt, never sarcasm, never alarm for its own sake.

**Copy rules (for writers; examples are illustrative, final text belongs to the narrative side):**
1. **Cause, then lever.** Say what happened, why, and what the player can do. "Office on floor 8
   is at risk of leaving. Main cause: long lift waits in the morning. Try adding a stop or a car."
2. **No blame words.** Not "you failed", "your mistake", "poor management".
3. **No exclamation marks** in problem text. Exclamation marks are for celebrations only, and rarely.
4. **Short.** One line in the feed; details in the panel.
5. **Name the tenant kindly** where we have a name: people leaving are people, not numbers.

### 7.1 Event by event

| Event | Visual | Audio | UI and rung | Tone |
|---|---|---|---|---|
| **First red evaluation** (tenant at risk) | Packing boxes appear in the cutaway; one light off | No sting; the close motif is level | Rung 2: "at risk" with cause and lever; info panel says leaving happens after another red quarter | Warning with time to act |
| **Tenant leaves** (second red) | A small moving van or movers carrying boxes out through the lobby; the room returns to its vacant variant with dust sheets; never instant disappearance | A soft, slightly wistful two-note cue (the "welcome" cue in reverse) | Rung 2 feed line with the cause; the vacancy becomes an opportunity: "Floor 8 office is vacant and can be rented again" | Gentle, a little sad, then forward-looking |
| **Hotel bookings drop** | Fewer guests in the lobby; some hotel rooms dark | None | Rung 1 grouped note | Informational |
| **Dirty rooms** | Visible clutter in the cutaway; unmade bed | None | Rung 1 grouped note with "Cleaning crew can reach these floors?" hint | Practical |
| **Pests** | Small, stylised and non-gross critters (cartoonish, not realistic) in the affected rooms | A small scuttle cue, once | Rung 2 with jump-to and the cleaning cause | Mildly comic, never disgusting |
| **Fire** | Contained orange glow and stylised smoke in one room; people calmly leave by stairs; a security guard heads there | A distinct but not piercing alarm cue, played once (with a short repeat if the player has not looked), never a looping siren | Rung 3: speed drops to 1x (option); toast offers "Security is on the way" or "Call the city fire brigade (cost)" | Serious but controlled: "this is handled or handleable" |
| **Fire out** | Room shows scorch marks, then a repaired variant after repair | A relieved resolving cue | Feed resolves; cost or loss stated plainly | Relief |
| **Security scare** | A guard approaches a highlighted package (generic bag or box, never weapon or bomb imagery); evacuated floors go dim and people file out | Tense low music layer, no alarm | Rung 3 decision toast: search with Security or evacuate; clear consequences of each | Tense but grounded; no fear-mongering |
| **Power cut** | Lifts stop; emergency lighting (dim, cool); people take stairs or wait | Ambience drops out, a low hum | Rung 3; shows duration and the Plant Room as the long-term fix | Atmospheric, brief |
| **Funds run low** | Nothing in-world | None | Funds counter changes shape and colour (icon plus colour); a rung 2 note with the main costs, once per threshold | Advice, not alarm |
| **Bad critic review** | Critic leaves in a neutral pose | Neutral motif | Review card names what went wrong and what would make it good | Constructive |

### 7.2 Things we will never do

- Flash the whole screen red or shake the camera for a problem.
- Loop an alarm until the player acts.
- Show a "game over" for money or tenants. (If the economy allows bankruptcy, that is a
  game-designer and director decision; if it happens, it is framed as "the tower is paused while
  you reorganise", with clear options.)
- Show realistic injury, death or panic. People are always fine; fires are about the building.
- Use guilt to drive engagement (no sad faces staring at the camera, no "your tenants miss you").

---

## 8. Readability rules (consolidated)

1. **Never colour alone.** Required pairings:

   | Signal | Colour | Plus |
   |---|---|---|
   | Evaluation good / warning / failing / vacant | Green / caution ochre / red / grey | Circle-check / triangle-exclamation / octagon-cross / dashed square; plain label on hover |
   | Person stress low to high | Cool to warm tint | Posture and pace change; icon above head at high stress |
   | Lift overlay wait time | Cool to warm floor tint | Bar length or dot count on each floor at the shaft; numeric wait on hover |
   | Invalid placement | Hatched ghost | Reason icon and text |
   | Selection and interactive | Signal amber | Outline and a handle shape; cursor change |
   | Funds low | Red | Icon plus shape change on the counter |
   | Neighbour like / dislike | Green / red | Plus and minus glyphs, different shapes |

2. **Never sound alone.** Every informational cue has a visual twin and an optional caption.
3. **Never motion alone.** Static equivalents exist for every animated signal.
4. **Overlays have legends.** Any overlay on screen shows its legend in a corner.
5. **The world first.** Interiors must read their state from their art (lived-in, struggling,
   vacant) without icons, at the default zoom. Icons are a second layer, mainly in overlays.
6. **Smallest zoom test.** At the furthest zoom, facility type, occupancy, and the worst problems
   must still be readable. Detail can drop; meaning cannot.
7. **Hover explains everything.** Any number, icon or badge explains itself on hover in plain words.
8. **One accent per screen.** If everything is highlighted, nothing is. The problem feed is the
   only place problems are listed; the world shows them quietly.

---

## 9. Cross-loop risk register

| Risk | Loop(s) | Severity | Mitigation | Owner |
|---|---|---|---|---|
| Notification spam in large towers | 1, 2, 3 | High | Ladder, grouping, escalate-not-repeat, cool-downs (§1.2) | UI programmer, game-designer |
| Opaque causes ("why is this red?") | 1, 3, 4 | High | Plain top causes, trend arrows, live forecast state, Tower report checklist | Game-designer, UI |
| Waiting for money or population is dull | 3, 4 | High | Shorter waits via tuning; watchable 10x; sub-milestones; next-goal always visible | Game-designer |
| Ceremonies become tiresome | 3, 4 | Medium | Short versions, skip, "reduce ceremonies" option | UI, audio |
| Beautiful interiors become unreadable clutter | All | Medium | State cues built into the art; icons only in overlays; smallest zoom test | Art director |
| Audio fatigue (chimes, crowd) over long sessions | 1, 2 | Medium | Aggregation at speed; strict cue budget per minute; no loops; music with long, quiet stretches | Audio director |
| Colour conflicts (amber selection vs evaluation warning) | 3 | Medium | Separate caution ochre plus shapes (§1.4) | Art director, director decision |
| Failure tone reads as punishing | 3, 4 | Medium | Copy rules (§7), no red flashes, "at risk" before loss | Writing, UI |
| 10x hides everything that matters | 2, 3 | Medium | Overlays designed for 10x; rung 3 slows to 1x | UI, game-designer |

---

## 10. Creative guardrails for specialists

### Art (art-director, technical-artist, Codex art collaborator)

- **Interiors are the hero.** Rooms are shown as interior cutaways: back wall, furniture, people.
  HD, beautiful, hand-crafted feel. Every room should reward a zoom-in.
- **Multiple visual variants per room type.** A new tenant picks a variant (furniture set, wall
  colour within palette, plants, art). Variants must differ at the default zoom, not only at
  the closest. Target: enough variants that a floor of the same type does not look copy-pasted
  (count to be set by art-director with producer).
- **State lives in the art.** Every rentable room needs at least: vacant, occupied day,
  occupied night (already in AR-002), and a light "struggling" overlay layer (boxes, dim lamp)
  that can sit on any variant. Fire, pest and repair states are separate overlay layers, not
  new rooms.
- **Calm palette, one accent.** Signal amber means "you can interact with this". Alert red means
  "problem". Neither appears decoratively. The evaluation warning uses a distinct caution ochre.
- **Silhouettes first.** People roles read by shape; facilities read by silhouette at the
  furthest zoom.
- **Light tells time.** Day and night lighting is part of each room's look, and night is the
  tower's postcard moment: plan for warm window light.
- **Never copy.** No names, layouts, characters, sprites or palettes taken from other tower sims.
  References are real buildings, real interiors and our own designs.
- **Open conflict:** GDD §12 says "clean flat 2D sprites with simple shading"; the director's
  note says "HD, beautiful". See Open Questions.

### Audio (audio-director, sound-designer)

- **The tower is the instrument.** Ambience is built from the building: lifts, footsteps, crowd,
  street, each scaled by zoom and density.
- **Calm music,** long phrases, with a time-of-day palette (dawn, day, evening, night) and a
  weekend variant. Music never reacts to problems with tension except during rung 3 events.
- **Motifs:** welcome (arrival), its reverse (departure), ledger (quarter close), tier motif
  (grows per tier, full at the Landmark). All original.
- **Cue budget:** no informational cue repeats more than a few times per minute; at 3x and 10x
  cues aggregate into beds. No looping alarms.
- **Lift chimes** are the signature sound: original, soft, distinct per lift type, pleasant
  when heard thousands of times. Test them at 1x for 30 minutes before approving.
- Free or original sources only (GDD §13).

### UI (ux-designer, ui-programmer)

- **Never colour alone, never sound alone, never motion alone** (§1.3, §8).
- **The notification ladder is law** (§1.2). New event types must be assigned a rung by the
  game-designer and approved by the creative-director before shipping.
- **Nothing blocks play except rung 4 rituals, and those are skippable.**
- **Every number explains itself on hover.** Every problem has a jump-to.
- **Overlays are designed for 10x** and always show a legend.
- **Dock layout from GDD §11** is ours; do not drift toward a floating palette.
- Test at 1280x720 and 1024x600 (GDD §11), with the colour-blind palette on.

### Writing (narrative-director, writer)

- **Voice:** a calm, competent, slightly warm building manager's assistant. Plain words. British
  or American spelling to be fixed once and applied everywhere (see Open Questions).
- **Cause, then lever,** in one line (§7). No blame, no sarcasm, no exclamation marks in problems.
- **Celebrations are brief and sincere.** One line, no hype words.
- **People have small names and roles,** not backstories. A touch of humour is fine in flavour
  text (tenant names, shop names, critic notes) but never in problem text.
- **All names are ours.** Facility, tier, event and landmark names must not echo another tower
  sim's terms.

---

## 11. Alternatives considered

- **Modal end-of-quarter report every quarter.** Rejected: it interrupts flow and becomes a
  click-through chore within an hour. The three-line card plus opt-in report keeps the ritual.
- **Alarm-style alerts for queues and rush hours.** Rejected: rushes are the daily rhythm, not
  emergencies; constant alarms break P3.
- **Fully silent failure (numbers only).** Rejected: tenants leaving should be felt a little.
  The gentle departure beat gives meaning without punishing.
- **No tier-up ceremony, just an unlock toast.** Rejected: the tier climb is the long-term spine
  of the game. Four short, skippable ceremonies cost little and mark the arc.

---

## 12. Open questions for the director

1. **Evaluation warning colour.** GDD §3 calls it amber, but §12 reserves signal amber for
   selection. Recommend a separate caution ochre plus the triangle shape. Approve?
2. **Art style wording.** GDD §12 says "clean flat 2D sprites with simple shading"; the brief for
   this task says "HD, beautiful art, interior cutaways, multiple variants". Should §12 be updated
   to "detailed, painterly or richly shaded HD interiors" (which costs more per variant), or
   keep flat shading and get richness from variants and lighting?
3. **Pause behaviour for rituals.** Should the tier-up fully pause the sim (recommended) and
   should "pause at quarter close" exist as an option (recommended: yes, default off)?
4. **Tower crown per tier.** Approve the proposal of a rooftop crown that changes each tier as
   the in-world tier indicator (5 art pieces)?
5. **Follow-a-person camera and copy-floor tool.** Both are proposals here; worth costing for M2+?
6. **Bankruptcy.** Is there a failure end state at all? This file assumes no "game over".
7. **Spelling standard** for in-game text (the GDD uses "lift", British; confirm).
8. **Hour targets.** The feel targets in §5.5 assume a roughly 10-hour run to Landmark. The
   game-designer's tier timings in core-loops.md should be checked against them.
