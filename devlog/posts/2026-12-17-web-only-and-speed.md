---
title: Web only, faster, and the grey screen
date: 2026-12-17 15:05
tags: web, performance, fix, reversal
summary: We dropped the Windows version to focus on the browser, spent a day making it fast, and fixed a bug that left the web build grey.
cover: perf-bigtower-overlay-cloud-capture.jpg
---
## Reversal: web only

OpenTower was going to ship as a Windows download as well as a web game. We cancelled the Windows
version. One platform means one thing to test, and the browser is where people can try the game with a
single click. Windows export is gone from our build setup. Touch support and browser saves come from the
same decision.

## Making it fast

A tower game can have thousands of people, and the web is not forgiving. Over the day we:

- found and removed per-frame work in the simulation and the drawing
- grouped people drawing by sprite sheet, so a crowd is a few draws, not thousands
- redrew the tower only when something changed instead of every game minute
- updated the night glow once a minute and capped how often the crowd redraws
- shared the route search so many people leaving a lobby share one calculation. In an 8,000-person
  100-floor test, the average step dropped from about 119 ms to about 13 ms
- made autosave incremental and only read save headers when choosing a slot
- trimmed unused images and turned off unneeded mipmaps on icons

We also looked at squeezing textures with compression, and **did not do it for most art.** The art
director's verdict was to approve it for a small subset after side-by-side screenshots, and reject it
for the rest, because glossy gradients and soft highlights show banding. Nothing lossy has been applied.

![A 100-floor tower with the performance overlay](perf-bigtower-overlay-cloud-capture.jpg "Real build screenshot, software-rendered: a 100-floor tower with the frame-time overlay on. Timings here are not representative of a real GPU")

## Real browser numbers

On a desktop browser with a real graphics card, a 25-floor tower with 900 people ran at about 7.7
milliseconds a frame at 1x, 3x and 10x. That is comfortably above 60 frames per second. The first menu
appeared in about three to five seconds from a cold cache, from a download of about 45 MB. We have
only measured on one strong computer, and tablets are measured in emulation, so please treat these as
a good sign, not a guarantee.

## The grey screen

Late in the day we found the web page was loading to a plain grey screen. The cause was small: the
game's main file reached into the test folder, and the web export leaves tests out. The export could not
read the file, so nothing started. We removed that dependency, and the export now parses cleanly.

![Saves surviving a reload](web-load-list-after-reload.jpg "Real build screenshot: the web build after reloading the page, with the save still listed")

The lesson is the usual one. Checking that the code is correct is not the same as launching the
real thing in the real place. We now launch the browser build and look at it.
