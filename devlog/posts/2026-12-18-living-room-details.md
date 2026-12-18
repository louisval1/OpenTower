---
title: Clocks that tell the time, screens that do things
date: 2026-12-18 16:00
tags: art, offices, polish
summary: Office wall clocks now show the in-game time, computer screens switch between a spreadsheet, a browser, a chat and a screensaver, a second round adds coffee steam, blinking lights and cafe clocks, a third adds restaurant candles, hotel and shop clocks, and a switch to turn it all off, a fourth turns on the TVs in apartment living rooms, a fifth adds fish tanks and flickering neon signs, a sixth spreads clocks, TVs and candles to most homes, snack bars, bistros and the penthouse, and a seventh puts working clocks in the service rooms.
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

## Update: candlelight, more clocks, and an off switch

A third round of small touches landed later the same day.

**Restaurant candles flicker.** The candles on restaurant tables now flicker softly, each at its own pace, so a
dining room in the evening feels warm rather than frozen.

**Hotel rooms and shops have working clocks.** Wall clocks in hotel rooms and in the boutiques now follow the game
clock, like the ones in the offices and cafes.

![A restaurant, hotel rooms and shops at 22:50](room-details-bistro-night.jpg "Real build screenshot: at 22:50, candles lit on the restaurant tables (bottom), with hotel rooms (top) and shops (middle)")

**A switch to turn it all off.** There is a new *Room details* setting under Options, Display. It is on by default.
If the game feels slow on an older computer or tablet, switch it off and all of these little animations stop:
clocks, screens, steam, blinking lights and candles. This was on our "what might come next" list above, and it is in now.

![The Room details switch in Options](room-details-option.jpg "Real build screenshot: Options, Display page, with the new Room details switch set to On")

**What is not in yet.** Apartments do not have any of these details so far. Apartment artwork is being redrawn,
and we would rather add clocks and TVs to the new rooms than to ones that are about to change. The fish tank and
the neon "OPEN" sign are also still waiting: their animations are built, but there is no tank or sign in the
artwork for them to sit on yet.

**Speed.** Still about 0.3 milliseconds per redraw on average on a desktop computer, the same as before this round.

## Update: the TVs come on in the evening

A fourth round brings the first of these details to apartments, now that the new apartment artwork is in.

**Living-room TVs come on.** The TV on the living-room wall now plays something when someone is home in the
evening: the news, a colourful show or a film, switching programme every few seconds and flickering gently. After
dark the set also throws a soft glow onto the wall around it. Some households switch the TV on for a while in the
morning too, before work.

**Standby the rest of the time.** When nobody is home, everyone is asleep, or it is the middle of the day, the
screen goes dark with a small red standby light in the corner, like a real TV.

![Apartments at 21:00 with the TVs on](room-details-tv-evening.jpg "Real build screenshot: apartments at 21:00, the living-room TVs on the right showing a programme")

**Still waiting for artwork.** The fish tank and the neon "OPEN" sign are built but still need a tank and a sign
drawn into the room artwork before they can appear. The *Room details* switch in Options turns the TVs off along
with everything else.

## Update: fish tanks and neon signs

A fifth round finally gives the fish tank and the neon sign something to sit on. Our art team painted new room
versions with a tank and a sign drawn in, and the animations that were waiting now play on them.

**Fish tanks come alive.** The office with a big aquarium wall, and the apartment with a fish tank, now have small
fish swimming back and forth in the water and bubbles drifting up to the surface. Each fish keeps its own pace.

![An office with an aquarium wall at 22:00](room-details-tank-office-night.jpg "Real build screenshot: the aquarium-wall office at 22:00, fish swimming and bubbles rising in the tank, the wall clock showing ten o'clock")

**Neon signs flicker at night.** One bistro and one snack bar design now have a neon sign in their artwork. After dusk the
sign lights up and flickers now and then, the way an old neon tube does. In the daytime it stays off.

**Still only some rooms.** These details only appear in the room versions that have a tank or a sign painted in:
one office design, one apartment design, one bistro design and one snack bar design. Every other version of
those rooms looks the same as before. As always, the *Room details* switch in Options turns the fish, bubbles and neon off along with everything else.

## Update: most homes join in

A sixth round spreads these details across most of the places people live and eat.

**Apartments and condos.** Most apartment and condo designs now have wall clocks that follow the game clock, TVs
that come on in the evening, and, where a tank is painted in, the swimming fish. Before, only a handful of designs
had any of this.

**Snack bars, bistros and the penthouse.** Snack bars and bistros now get the same working clocks, bistro tables
get flickering candles like the restaurants, and the hotel penthouse has a wall clock that keeps time too.

![Apartments and condos at 21:00](room-details-homes-evening.jpg "Real build screenshot: apartments and condos at 21:00, wall clocks showing nine o'clock and a living-room TV on")

**Some rooms stay still, on purpose.** A detail can only move if there is something in the artwork for it to sit
on. A few designs simply have no clock, screen or candle drawn in, for example the loft with an easel and the condo
with bunk beds, so they look exactly as before. We would rather leave them calm than paint a clock onto a wall
where it does not belong.

**What might come next.** The service rooms: the cinema, the clinic, the security office and the transit rooms.
As always, nothing here is promised yet, and the *Room details* switch in Options turns all of it off.

## Update: clocks in the service rooms

A seventh round reaches the rooms that keep the tower running.

**Working clocks almost everywhere.** The wall clocks in the cinema, the clinic, the event hall, the security post,
the cleaning crew's room, the plant room, the car park, the recycling plant and the critic's penthouse now follow
the game clock, like the ones in the offices, shops and homes. With this round, nearly every kind of room in the
tower has at least one small detail that moves.

**Does it slow the game down?** A little, and we want to be straight about how much. We put a ceiling on the work:
no matter how big the tower gets, the game draws at most 400 of these little details at a time. On a desktop
computer in our test setup, a redraw takes about 0.3 to 0.5 milliseconds on average, and up to about 1.5
milliseconds in the busiest views, zoomed out over a crowded tower. These details redraw four times a second. On a
tablet we estimate 5 to 12 milliseconds per redraw, but we still have not measured that on a real tablet. If the
game feels slow, the *Room details* switch under Options, Display turns all of it off.

**No picture this time.** Our test screenshot of these rooms has debugging outlines drawn around each clock, and we
would rather show you nothing than a picture full of boxes. A clean one will come with a later post.
