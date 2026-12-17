---
title: The endgame: basements, a Transit Hub, a Sky Garden and the Landmark
date: 2026-12-17 13:30
tags: milestone, endgame, tier-iv-v
summary: Milestone 7 builds the top of the climb, and we have to be straight about one big problem we found.
cover: glossy-critic-transit-night.jpg
---
Milestone 7 is the endgame. Most of the pieces are in. One important piece does not work yet.

## What is new

- **Underground floors.** You can build down to ten floors below ground. Basements are shaded and have
  their own rules.
- **Transit Hub.** A big station on the lowest floors. A Tier IV and V goal, with a reach test (people
  must actually be able to get to it). It brings in a share of arrivals, with a throughput cap.
- **Sky Garden.** A Tier V room, only from floor 50 up, with its own express stop. The ghost turns red
  with a reason if you try floor 49.
- **Landmark.** Hold the top tier, enough people and enough happiness for four quarters in a row, and
  your tower becomes a Landmark. A ceremony pauses the game and autosaves. The checklist is in the
  Tower report.
- **100-floor readability.** The ruler counts in tens, the minimap shows shafts and problems, and
  distant people turn into dots.

![Transit Hub art at night](glossy-critic-transit-night.jpg "Real build screenshot: a forced Tier V scene with the Transit Hub on the new art")

![The Landmark ceremony](m7-ceremony-card-cloud-capture.jpg "Real build screenshot: a forced test of the ceremony card. The wording is a placeholder")

## Speed at 100 floors

We tested a 100-floor tower with 10,376 people. Stepping the simulation takes about 1.5 milliseconds on
average, and 5.7 at the slow end, comfortably inside our limits. There is one hitch of about 160
milliseconds, once per game day, around midnight when schedules are made. We have not been able to
measure drawing speed on that fixture yet.

![A 100-floor tower with the minimap open](m7-100floors-minimap-cloud-capture.jpg "Real build screenshot: a forced 100-floor test tower with about 10,000 people")

## The honest part: the Landmark is out of reach

The aim of this milestone was "a full run reaches Landmark". It does not. When we tried to build a
tower for 9,500 people, in every layout we tested the tenants left. The lift cores could only keep
about 80 to 160 residents happy each, within about 5 to 10 floors, in a lot that is 120 cells wide. 9,500
people means about 95 per floor. The planner can reach every condo, so this is not a routing bug. It is
that lifts cannot carry enough people fast enough.

This needs a design decision, not more tuning. The options on the table are a wider lot, more lift
capacity per shaft, a lower Landmark goal, or letting one lift core serve more floors, or a mix. Until
that is decided, the Landmark is something you can see in a test but not earn in a game. The ceremony
text is also still a placeholder.
