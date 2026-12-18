---
title: Clocks that tell the time, screens that do things
date: 2026-12-18 16:00
tags: art, offices, polish
summary: Office wall clocks now show the in-game time, computer screens switch between a spreadsheet, a browser, a chat and a screensaver, and a second round adds coffee steam, blinking lights and cafe clocks.
cover: room-details-A.jpg
---
Tsuda loved seeing the office workers type at their desks, so we kept going in that direction: small
details that make a room look lived in, without new artwork.

**Wall clocks tell the time.** Every clock on an office wall now has hands that follow the game clock.
If the top bar says 10:10, the clocks on the wall say ten past ten too, and they keep moving as the day goes on.

**Computer screens are busy.** Each monitor now shows one of four things: a spreadsheet, a web page, a
chat window or a screensaver. Screens change every so often, and neighbouring desks are out of step, so a
row of desks never flips all at once. When nobody is sitting at a desk, or the working day is over, its screen goes dark.

![Office floor at 10:10](room-details-A.jpg "Real build screenshot: office suites at 10:10, wall clocks showing ten past ten")

![The same floor at 14:40](room-details-B.jpg "Real build screenshot: the same offices at 14:40, clock hands moved on")

These are the same offices four and a half game hours apart. Look at the clock faces: the hands have moved.

## Update: steam, blinking lights and cafe clocks

A few hours later, a second round of small touches landed.

**Coffee machines steam.** The espresso machines in the cafes, and the coffee makers in the offices, now give
off thin wisps of steam that rise and fade every few seconds.

**Little lights blink.** Some office desks have a small green light that blinks on and off, the way a router or
a printer does. Each one keeps its own rhythm, so they never pulse together.

**Cafes have working clocks too.** The wall clocks in the cafes now follow the game clock, just like the ones in
the offices.

![A cafe at 12:50](room-details-food-day.jpg "Real build screenshot: a cafe at 12:50, steam over the espresso machine and the wall clock showing ten to one")

![The same cafe at 22:00](room-details-food-night.jpg "Real build screenshot: the same cafe at 22:00, the clock now showing ten o'clock")

**Neon signs are not in yet.** We built a gentle flicker for "OPEN" signs that only switches on after dusk, but
we could not line one up neatly with a sign in the shop artwork in time, so we took that sign out rather than
ship one floating in the wrong place. The flicker is ready and waiting for a sign to sit on.

**Does it slow the game down?** Very little. These details redraw about four times a second. In our largest
test tower, 100 floors tall, they cost about 0.3 milliseconds per redraw on a desktop computer on average, and
always under 1 millisecond. On a tablet we estimate about 7 milliseconds, but we have not measured that on a
real tablet yet.

**What might come next.** TVs on apartment walls (we are lining this up with other apartment work), a fish tank
with swimming fish, and a settings switch to turn these little animations off if you prefer a calmer tower.
As before, nothing here is promised yet.
