---
title: People now show up when you zoom out
date: 2026-12-17 18:00
tags: people, art, fix, playtest
summary: Playtest feedback said the character art was missing. At the farthest zoom people were drawn as dots, so we now draw real sprites unless the crowd is huge.
cover: people-sprites-far-zoom.png
---
## What players told us

A playtester said the character art was not in the game. The sprites were there, but at the farthest
zoom every person was drawn as a small dot to keep things fast.

## What changed

At the farthest zoom, people are now drawn as real characters whenever a modest crowd is on screen.
Dots only come back as a speed fallback when more than 300 people are visible at once.

Walking pace and the lobby and office art are separate feedback items and are still on the list.
