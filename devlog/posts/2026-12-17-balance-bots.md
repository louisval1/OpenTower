---
title: Robot players: finding out if the game is fair
date: 2026-12-17 14:50
tags: balance, testing, design
summary: We built bots that play whole games overnight, and they keep finding problems before humans have to.
cover: ui-hud-neutral-finance-report.jpg
---
A tower game lives or dies on pacing. If money is too easy you are bored; if it is too tight you are
stuck. We cannot ask a person to play 30 in-game quarters every time we change a number, so we built a
**balance simulator**: a program that plays the game with no screen, following a simple strategy, and
writes down what happened each quarter.

It has three personalities: an office-heavy builder, a residential builder and a hotel builder. They
play like a competent but unexceptional player, not a genius. They never change the game's numbers
themselves. They just report.

![The finance report](ui-hud-neutral-finance-report.jpg "Real build screenshot: the Finance report, the screen our bots' numbers are checked against")

## What the first runs told us

- **Tier II came too fast.** Every bot earned it in quarter 2, but the design target was quarters 3 to 5.
  That was a real pacing problem, not a bot mistake, and it led to a first tuning proposal.
- **Lift waits blew up** as towers grew, until we taught the bots to add cars faster. After that, waits
  came back to 25 to 50 seconds. A good sign that lifts are the main thing to tune.
- **The residential tower got stuck at about 480 people.** The tower was physically full at 29 floors.
  Later runs showed why: sky lobbies and express lifts only unlock at Tier III, so houses and hotels
  could not climb past 29 floors before then. We changed how the bots build before Tier III, and wrote it
  down as a design finding as well.
- **Tier II and III landed on target** for the office bot in later runs (about quarters 3 and 13). But
  an all-office tower can never meet the later "mixed population" rule, which is fair: that rule is
  meant to push you toward homes or hotels.

## What the bots cannot tell us

## The latest runs

- A pure office tower reached 4,000+ people on a 99-floor tower, so the Tier IV size gate is reachable.
  But happiness collapsed as it filled (down to 0.30), and tenants left the next quarter, a boom and
  bust cycle.
- A **mixed office-and-condo bot** passes the Tier IV mix rule (largest group about 56 percent against
  a 60 percent limit) and reaches the size gate with 4,639 people. But happiness fell from 0.77 to 0.37
  and lift waits rose from 49 to 105 seconds as it filled. Lift capacity at 4,000+ people looks like a
  genuine design limit, and we are not changing game data until it is looked at properly.
- The bots also pointed at a bug-shaped question: a Critic Suite is built but never gets a good review.
  The cause turned out to be that a visit needs a clean, vacant suite and a cleaning crew, so the bot
  now builds a crew. It is still not resolved, and we are checking whether one crew is enough.

They cannot judge fun, feel or art. And they play the same way every time, so they are only as smart
as we make them. Real playtesters are still the final judge.
