---
title: When things go wrong: fires, pests and power cuts
date: 2026-12-17 10:44
tags: milestone, events, gameplay
summary: Milestone 6. A tower now has bad days, and a problem feed that tells you what to do about them.
cover: m6-fire-cloud-capture.jpg
---
A tower that never has problems is not a tower, it is a spreadsheet. Milestone 6 adds events.

## What can happen

- **Major events:** a fire, a security scare, a power cut.
- **Minor events:** pests, a critic's visit, and a time capsule.

A fire shows flames and hatches the closed floor. A power cut dims the tower. The game checks for events
once a day at 06:00, and the roll is deterministic, so the same tower and the same day always give the
same answer. That is how we can test it.

## Fair, not cruel

We built guards so events feel tense but fair. There is a grace period of four quarters at the
start. Only one major event runs at a time, and each kind has a cooldown. When one begins the game
slows down automatically and says so on a banner, so you never find out after the fact.

![A fire in the tower](m6-fire-cloud-capture.jpg "Real build screenshot: a forced fire event with the Attention panel, the order buttons and the auto-slow banner")

## The problem feed

The new Attention panel lists what needs you, most urgent first. Each entry has a Jump button that
frames the spot and the orders you can give: call the brigade, call the police, evacuate, hire a
generator, rush-clean or call the exterminator. Orders cost money, and a countdown shows how long you
have. The Events log (press E) keeps the history. The new **Plant Room** (Tier III) is the long-term
answer to outages, and the Security Post we placed earlier now has a job.

![A power cut warning](m6-power-cut-cloud-capture.jpg "Real build screenshot: the warning phase of a forced power cut, one hour before the outage")

The critic's visit also feeds a Tier IV requirement: a good review on record from a clean, reachable
Critic Suite.

## Caveats

This capture shows the warning phase of the power cut, not the outage itself. These screens come from
forced scenes, because we want a repeatable picture. Automated tests handle the six event types
in two worlds, one where you handle the problem and one where you do not. No human has played through
these yet, so we do not know whether they are fun, only that they work and behave the same every time.
