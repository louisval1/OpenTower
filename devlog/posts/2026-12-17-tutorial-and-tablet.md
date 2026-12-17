---
title: Learning to play: the tutorial and tablet controls
date: 2026-12-17 10:38
tags: tutorial, touch, accessibility
summary: A guided first tower in 16 steps that reacts to what you actually do, and a full set of touch controls for tablets.
cover: tutorial-in-hud-v2.jpg
---
Two things for new players, one for people who learn by doing and one for people who play with
their fingers.

## The tutorial

The tutorial is a coach panel that guides you through your first tower in 16 steps. It starts by
asking you to look around, then raises floors, places an office, adds stairs, and runs your first
morning. It then adds a lift, shows you a queue, and has you tune the lift. After that come reading
stress, the problem feed, your first quarter rating and how to fix it.

![The tutorial coach panel](tutorial-in-hud-v2.jpg "Real build screenshot: step 1 of 16 with the top-bar numbers highlighted")

It watches the game rather than a script. A step finishes when you did the thing, for example when
your office is actually reachable, or when the lift wait really improved. It can seed some money and
set the clock, pause at the right moments, and fast-forward when you only need to wait. You can hide
it, go back or skip any step. A Help button in the top bar opens it any time.

We also tested the tutorial by playing it through in an automated test. That turned up nine real
problems (one blocking: a quarter-rating step that never completed, plus stuck steps and missing
signals). Those are fixed, and the full guide is now a regular test.

## Tablets

The game is web-only, so tablets matter. Touch is not just mouse on a finger:

- **Place, adjust, then confirm.** The ghost of a room floats above your finger so you can see where it
  lands, and nothing is built until you press Confirm.
- **Pinch** to zoom, **two fingers** to pan, **long-press** to inspect something.
- A second finger landing mid-drag cancels the build, so no accidental floors.
- Targets are 48 pixels or bigger, with Zoom plus and minus buttons for people who cannot pinch.
- The tutorial's wording changes on touch ("tap" instead of "click").

![Tutorial text on touch](tutorial-coach-touch.jpg "Real build screenshot: the tutorial coach panel with touch wording")

Testing in a real browser exposed more issues: high-resolution screens, hovers that stuck after a tap,
overlaps on small layouts and the compact phone top bar. Those were fixed in follow-ups. We have not
tested on a wide range of real devices yet, and phone-sized layouts are still secondary.
