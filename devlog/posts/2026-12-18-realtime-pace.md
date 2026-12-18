---
title: The tower now runs in real time
date: 2026-12-18 09:00
tags: feature, simulation, lifts, reversal
summary: At 1x a game day now lasts a real day. Lifts, walking and the clock were rebuilt so the tower moves at a believable pace, with faster speeds when you want them.
cover: rt-lift-travel.jpg
---
Until now the tower ran fast. At 1x a whole game day flew past in two minutes, and lift cars jumped
between floors rather than moving. It read as a simulation, not a building full of people. We want
the tower to feel real: you should be able to pick one person and follow them from the street to
their desk. So we changed the pace of the whole game.

## What changed

**1x is now real time.** One second on your screen is one second in the tower, so a game day at 1x
lasts a full real day. That is slow on purpose: it is the speed for watching your tower live. The top
bar now has five speeds, **1x, 5x, 20x, 60x and 240x**, and the number keys 1 to 5 pick them. At 240x a
day takes six real minutes.

![The ground-floor lobby at 1x](rt-lobby-people-1x.jpg "Real build screenshot: the lobby and nearby offices just before 9 in the morning at 1x, with the new five-speed ladder in the top bar")

**Lifts move like lifts.** A car takes about 2.5 seconds per floor, express cars about 0.8 seconds,
and the doors take 4 seconds. People board and leave one at a time. A car now glides smoothly between
floors, and you can see the riders inside it. A full car holds 13 people.

![A lift car carrying 12 people between floors](rt-lift-travel.jpg "Real build screenshot: a lift car between floors with 12 riders on board, at 1x")

**People walk at a human pace**, arrive from the street rather than appearing in the lobby, and do
not all leave at the exact same second any more, so the morning rush builds up instead of arriving
in one burst.

**Rooms hold fewer people.** Offices were packed like sardines. An office suite now has 3 workers
instead of 6, and every other kind of room was thinned out too. With fewer people per floor, the
population needed for each tier came down to match: 60, 250, 800 and 1,700, with the Landmark at 1,900
instead of 9,500.

![A block of office suites](rt-offices-3-desks.jpg "Real build screenshot: office suites at 6 in the morning, before anyone has arrived for work")

## Reversal: the old fast clock

This undoes one of our earliest choices. We first tuned everything around a very fast day, so you
could see a lot happen in a short session. It made the tower feel like a simulation running in the
background rather than a place. The old ladder was 1x, 3x and 10x on top of that fast day. We
still want fast play, and 60x and 240x give you that; the difference is that slow is now truly
slow, and lifts and people look right at every speed.

A full quarter (the period rent is paid on) is now 2 game days instead of 4.

## Old saves

Saves made before this update cannot be loaded. The clock, the lifts and every trip in progress work
differently now, and there was no safe way to carry them over. The save list still shows those saves,
marked "Saved before the real-time update; cannot be loaded". We are sorry if that costs you a tower;
the game is not released yet, and we would rather break saves now than later.

## Known gaps

- **Balance is not re-done yet.** Rent, upkeep, stress and the other numbers were all tuned for the old
  pace. Our automated balance runs still need to be repeated at the new pace, so expect money and
  ratings to feel off for a while.
- **The office art still shows more desks than workers.** Office rooms draw four to six desks, but only
  three people now sit in each. New art to match is on the list.
- **Big towers at high speed** are slower to run than we would like. We will measure and tune that next.
