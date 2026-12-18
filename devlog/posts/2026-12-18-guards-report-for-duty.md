---
title: Guards report for duty
date: 2026-12-18 03:40
tags: feature, simulation
summary: Security Posts now have real guards on day and night shifts, the Finance report shows what staff cost, and we fixed a bug that had random events firing at half their intended rate.
cover: guards-report-for-duty.jpg
---
Security Posts used to be an empty room with a name. Now somebody works there.

![A uniformed guard standing in a Security Post](guards-report-for-duty.jpg "Real build screenshot: a guard on duty in a Security Post")

## Guards

Each Security Post has two guards: one on the day shift (6am to 6pm) and one at night. They stand at
the Post while they are on duty. Guards are staff, not residents, so they do not count toward your
population.

They are groundwork. Burglars and security desks are coming later, and guards are who they will need.
We also approved a design plan for utilities, maintenance and services, but nothing from it is in the
game yet: no utility lines and no outages.

The Cleaning Crew room now seats 4 staff.

## A Staff block in Finance

The Finance report has a new Staff block. It splits what staff cost into cleaning, security, technical
and service. Technical and service show zero until those rooms exist. It is view only: nothing new is
charged.

![The Finance report with the new Staff block](staff-ledger.jpg "Real build screenshot: the Finance report with the new Staff block")

## A bug, and a change you will notice

While planning this work we found that random events were firing at half the rate we designed. A
quarter in the game lasts 2 days, but the formula behind events assumed 4. So events were rarer than
intended.

We fixed it, and that reverses how the game has behaved so far. **Fires, scares and power cuts now
happen about twice as often as in the last build.** Expect a rougher ride than before. We have not
re-tuned anything around this yet. That comes in the next balance run, so if events feel too harsh for
now, that is why.
