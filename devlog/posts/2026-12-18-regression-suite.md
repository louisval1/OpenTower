---
title: A safety net for everything we fixed
date: 2026-12-18 15:00
tags: quality, testing, tooling
summary: Every fix from the second playtest, from walking pace to seating to the tablet top bar, now has an automatic check that runs on every change.
cover: rt-lobby-people-1x.jpg
---
After the second playtest we fixed a lot: people walk at a believable pace, everyone sits in their
own seat, the lobby runs as one long hall, and the top bar and build bar fit tablet screens. Fixes
like these are easy to undo by accident later, so we wrote checks for them.

Now, whenever we change the game, the computer rebuilds small towers and confirms that a person
still walks at the same speed, a lift still takes the same time per floor, two diners never share a
seat, and each tier unlocks at exactly its population. It also checks that the same trip ends the
same way at every game speed, and that saving and loading mid-walk puts the person back where they
were. For the tablet layouts it measures the buttons to make sure they are big enough to tap.

A second set of checks will drive the real web build in a browser and keep screenshots. Those
will run alongside the main checks without blocking changes until they prove steady.

One rule we hold to: if a check fails, we fix the problem. We do not switch the check off. These
checks cover behaviour, not balance, because balance numbers are still being tuned.

Image: real build screenshot.
