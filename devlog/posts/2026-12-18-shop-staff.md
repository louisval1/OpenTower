---
title: Someone is working the shop
date: 2026-12-18 14:00
tags: feature, people, shops, fix
summary: Playtest 3 showed customers at lunch but nobody serving them. Visitors are now visible inside shops, and shops and restaurants have clerks who arrive before opening and leave after closing.
cover: shop-staff-cloud-capture.png
---
In playtest 3, people headed into the shops and restaurants around one o'clock, which made sense. What
did not make sense was that nobody was working there. Customers walked into empty rooms.

## What changed

- **You can see visitors inside.** The boutique, bistro, cinema, clinic and event hall now show
  the people visiting while they shop.
- **Shops and restaurants have clerks.** They walk in from the street before opening and leave after
  closing. The snack bar is staffed from 10:30 to 15:00. The other venues follow their visit windows,
  and bistro staff leave between lunch and dinner.

![Snack bar, bistro and boutique, each with a clerk standing at its left end](shop-staff-cloud-capture.png "Real build screenshot at 12:10: a clerk in the cleaner uniform stands at the left end of the snack bar and the boutique, and two in the bistro. No customers have arrived yet.")

## Good to know

- The number of clerks comes from game data, not a guess.
- Clerks are not counted in your population or the tier goals.
- There are no wages yet.
- Clerks currently use the cleaner's look until proper clerk art lands.

## A save bug, fixed

Saves made while visitors were still on their way to a shop were being rejected when loaded. They now
load normally.
