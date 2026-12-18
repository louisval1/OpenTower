---
title: A third slower, and lunch is back
date: 2026-12-18 17:00
tags: balance, simulation, lifts, fix, reversal
summary: Movement at the 15x look was still too fast, so people, lifts and doors now move a third slower. That broke lunch for office workers, which led us to a lift wait estimate that was far too pessimistic and a save bug that turned the clock back a minute.
cover: sl-snack-bar-lunch.jpg
---
This morning we split the clock in two: people and lifts moved at the pace the old clock showed at
15x, and a game day lasted 5 real minutes. After playing it, our director found the movement still too fast.
Everyone looked hurried. The call was **a third slower**. Movement now matches the old 10x look, and
the day stays at 5 real minutes at Normal speed.

## The new pace

- **Walking:** 12.5 cells per second on screen
- **Lifts:** a quarter of a second per floor
- **Lift doors:** 0.4 seconds to open or close
- **Patience, give-up and stress** were scaled by the same factor, so people put up with the slower
  trips instead of giving up sooner.

Slower people mean fewer trips per day, so a tower holds fewer people again. The population needed
for each tier is now **20, 80, 270 and 580**, with the Landmark at **620** (this morning they were 30,
120, 400, 870 and 930).

## Office workers stopped going to lunch

After the change, office workers stopped visiting the snack bar. They ate at their desks instead,
even with a snack bar a few floors away and a lift to reach it.

The cause was in how people decide where to go. Before a trip, each person estimates how long it will
take, including the wait for a lift. If the estimate is over their limit, they skip the trip. That
estimate assumed the lift stops and cycles its doors at **every floor** it passes. A car rarely does
that. The planner was predicting a wait of about **165 minutes** against a trip limit of **40**. The
waits we measured in the game were far lower.

The fix charges a door cycle at about **22%** of the floors in between, which is closer to how often
a car actually stops. Estimates now land within roughly **1.1 to 1.35 times** the waits we measure,
still a little cautious, but no longer by a factor of several. A new automated test checks both
sides: in a tower with a lift, the snack bar serves lunch; in a tower with no lift, nobody walks
many floors to reach one.

![Diners seated in a snack bar at lunchtime](sl-snack-bar-lunch.jpg "Real build screenshot: diners seated in a snack bar at lunchtime, with office suites above and beside it")

## A save bug we found on the way

While testing lunch we saved and loaded in the middle of a trip, and things went wrong. The game
dropped the last finished minute when saving. After loading, the clock was one minute behind, and
people riding a lift went back to walking. It is fixed: a saved game now resumes on the same minute,
with everyone where they were.

![A lunchtime crowd on stairs and in food venues](sl-lunch-crowd.jpg "Real build screenshot from an earlier build (older speed buttons): office workers heading to lunch by the stairs and eating in the food venues")

## Still open

- **Balance is being re-checked.** Our automated balance runs are repeating on the new numbers.
- **The Landmark at 620 is not yet proven reachable.** Those runs will tell us.
- **The office art still draws more desks** than the workers each suite now holds.
