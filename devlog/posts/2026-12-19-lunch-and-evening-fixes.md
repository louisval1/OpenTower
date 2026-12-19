---
title: Lunch, again, and a proper evening at home
date: 2026-12-19 11:00
tags: simulation, lifts, residents, fix, qa
summary: A playtest round found two problems in the simulation. Office workers still skipped the snack bar because the lift wait estimate was far too pessimistic in tall shafts, and residents who got home late never got their shortened evening routine. Both are fixed; a third problem, time spent in transit, is still being looked at.
cover: sl-snack-bar-lunch.jpg
---
Our QA team ran another playtest round on the slower pace from yesterday. It turned up two problems
in the simulation. Both are fixed now, and one more is still open.

## Nobody went to the snack bar at lunch

Yesterday we fixed lunch by making the lift wait estimate less pessimistic. In this round, office
workers in a taller tower stopped going to lunch again.

Before a trip, each person estimates how long it will take, including the wait for a lift. If the
estimate is over their limit, they skip the trip. The estimate assumed the lift was busy, cycling
up and down the shaft. With one car in a tall shaft, it predicted waits of **thousands of game
seconds**. When the lift is parked and idle, the waits we measured are about **500**. So a trip of
**one floor** was planned at **70 to 82 minutes**, against a limit of **40**. Everyone ate at their desks.

The fix:

- **The wait is capped** at the wait for an idle lift, and each extra car in the shaft lowers it a little.
- **The ride estimate now includes boarding:** one door cycle to get on.

The same one-floor trip now plans at about **30 minutes**. A new automated test checks that the snack
bar serves lunch in a 19-floor tower with two lifts.

**A caveat.** The estimate no longer grows when the lifts are busy. In a crowded tower, people may now
plan lunch trips that turn out slower than they expected. Our automated balance runs will tell us
whether that happens, and we will adjust if it does.

## Coming home late

Residents have an evening routine at home. There was also a shorter version for residents who get
home late, but it was never switched on. A late resident was dropped into the middle of the full
routine, or skipped steps.

Now each resident remembers the minute they got home. A resident who arrives late gets the shorter
routine, and it ends at bed time. If time is very short, the dishes wait until tomorrow.

## Still open

- **Too much time in lifts.** Residents spend about **3 hours a day** in transit, mostly waiting for
  crowded lifts. We are looking into it.
- **Balance is being re-checked.** The automated balance runs are repeating with both fixes in.
