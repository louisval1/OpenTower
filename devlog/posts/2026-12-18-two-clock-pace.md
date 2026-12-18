---
title: Five-minute days, real-looking movement
date: 2026-12-18 10:00
tags: feature, simulation, lifts, balance, reversal
summary: We are reversing the real-time clock. People and lifts keep a believable pace, but a game day now lasts 5 real minutes at Normal speed, so towers hold fewer people and the tier goals came down to match.
cover: tc-lift-rising.jpg
---
Our last post made 1x real time, so a game day lasted a full real day. It did not last long. A
playtester ran the tower at 20x and liked how people moved: walking, queueing and riding the lifts
looked right at that speed. The days were the problem. Even at 20x a single day took over an hour,
and nothing in a tower game happens fast enough to wait that long. So we are reversing it.

## The new rule

**People, lifts and doors move at the pace the old clock showed at 15x, and one game day lasts 5
real minutes at Normal speed.** Those two things used to be the same dial. Now they are separate: how
fast someone walks or how long a lift takes between floors no longer depends on how long a day is.

The top bar has five settings:

- **Pause**
- **x0.25**: a 20-minute day, for watching closely
- **x1 (Normal)**: a 5-minute day
- **x2**
- **x4**: a 75-second day

![A loaded lift car rising through its shaft](tc-lift-rising.jpg "Real build screenshot: a loaded lift car rising through its shaft at the new pace")

## Under the hood

The game keeps one clock, counted in game minutes. Movement is written in "screen seconds", the time
something should take on your screen, and converted to game minutes for the simulation. The
simulation steps every 5 game seconds (12 steps per game minute). A lift car takes about a sixth of a
second on screen to pass one floor.

## What that changes

Because a day is now so much shorter on screen, everything a person does takes a much bigger share of
it. A trip takes about 19 times as many game minutes as before. A lift car used to manage about 150
round trips in a game day; now it is about 8. A building can only move so many people, so:

- **Rooms hold fewer people.** An office suite has 2 workers, and an apartment or condo has 1 resident.
- **The tier goals came down.** The population needed for each tier is now **30, 120, 400 and 870**,
  with the Landmark at **930** (they were 60, 250, 800, 1,700 and 1,900).
- **Patience and stress were rescaled** so people do not give up on a lift the moment they arrive.
- **Workers leave home early** so they reach their desk by their start time.
- **People eat at their desk** when no restaurant or food venue is within reach.
- **Wait limits are shown in screen seconds**, so the number matches what you see.

![Lift waiters queueing beside the shaft](tc-lift-queue.jpg "Real build screenshot: people waiting for a lift stand in a queue beside the shaft; the badge counts the waiters beyond the drawn queue")

## Bugs we found on the way

- **The express lift never picked anyone up.** How long it waits at a stop before leaving was not
  converted to the new clock, so it left before anyone could board.
- **A loaded save was not exactly the same as the saved game.** Small rounding differences crept in
  when numbers were read back. Saves now load identically.
- **Everyone waiting for a lift stood on one spot.** They now form a visible queue, with a count for
  anyone beyond it.
- **Sky lobbies were never counted.** Fixed.
- **Rooms with a single occupant could never be graded**, because grading wanted at least 3 people to
  judge. It now needs 2.

![An office floor with a worker at a desk](tc-offices-seated.jpg "Real build screenshot: an office floor with a worker seated at a desk. The art still draws more desks than the 2 workers each suite now holds")

## Old saves

Saves made before this update will not load. The clock and every trip in progress work differently
again. That is the second time in two days, and we are sorry. The game is not released yet, and we
would rather break saves now than after launch.

## Known gaps

- **Balance is being re-checked.** Our automated balance runs are repeating on the new numbers, so
  money and ratings may still feel off.
- **The Landmark is not yet proven reachable** at the new goals. We will confirm it with those runs.
- **The office art still draws four to six desks** for the 2 workers each suite now holds.
- **Tooltips and the compact top bar** have not been re-captured in screenshots for this change yet.
