---
title: A polish pass on people, menus and reports
date: 2026-12-18 02:00
tags: polish, people, ui, tablet
summary: We audited rooms, people and screens, then fixed the worst of it. People no longer pop into their seats, cleaners clean, and reports, toasts and the tablet top bar got clearer.
cover: polish-topbar-tablet-1024x600.jpg
---
<!-- TODO(images): the README wants a real screenshot. Source is production/qa/evidence/polish/polish-topbar-tablet-1024x600.png.
     Resize to about 1200 px wide JPG under 300 KB, save as devlog/images/polish-topbar-tablet-1024x600.jpg.
     The cover and the figure below point at that file and will not render until it exists. -->
Before adding more, we spent a day looking hard at what we already have. We wrote three audits, one
each for the rooms, the people and the screens, and then worked through the worst items. This post
covers what got fixed and what is still open.

## People

- **No more popping.** Before, a worker finished their walk and then jumped to a chair that could be
  hundreds of pixels away. The same happened on the way out. Now people walk to the seat or the spot
  at home, and walk away from it.
- **Cleaners clean.** Cleaners used to be drawn like residents relaxing in the room they were meant to
  clean. They now work. Hotel guests no longer sweep the floor either.
- **More chairs in offices.** Some office layouts had one chair for six workers, so the rest stood
  around the room all day. More layouts now have seats for the people who work there.
- **A more varied crowd.** People no longer walk in step with each other, so a group moving together
  looks like individuals.
- **Animation matched to the pace.** The walking and idle animation had been timed for the old, slower
  game. At the on-screen pace we chose, legs flickered and seated workers shimmered. Tsuda chose to
  match the animation to the 15x pace the player actually sees, and we retimed it to that.

## Screens

![The top bar on a 1024 by 600 tablet](polish-topbar-tablet-1024x600.jpg "Real build screenshot: the top bar at tablet size, with its tier meter")

- **Tablet top bar.** On small screens the report buttons had shrunk to a bare "T" and "F", and the
  tier meter looked like an empty pill. The tier meter now stays visible and thicker; the report buttons now keep "Tower" and "Finance" at 1280 virtual width (a follow-up fixed the earlier "T" and "F" fallback).
- **Reports.** Requirement lines used text markers such as "[OK]" and "[NO]". They are now shaped
  jewel markers, so you do not have to rely on colour alone.
- **Toasts.** The pop-up messages are clearer about what kind of message they are.
- **Lift editor.** It now uses the same theme as the rest of the game instead of stock controls.
- **Lift queue text.** The numbers over waiting lifts are bigger, since they were hard to read on a
  small screen.
- **Main menu.** It now uses the neutral palette, with the loud orange and burgundy buttons gone.

## Smaller things

- Floor tile variants are wired in. Some existing empty-floor art was never being used.
- A new test checks the room variant data, so a missing or orphaned variant gets caught.

## What is still open

The audits found more than we fixed. Things we know are not done:

- Rooms such as the cinema, clinic and plant room have no seats, so their people still stand around.
- Lift riders still vanish at the door instead of being drawn inside the car.
- Hover, pressed and focus states have not been captured and checked on screen.
- Much of the audit work came from reading code, not from running the game. We want to confirm the
  fixes by watching the build, especially on tablets.

## Offices, stairs and escalators: less of the same

Tsuda's playtest feedback was blunt: offices, apartments and shops all look alike. Offices are the
first to get a fix. Six new corporate layouts now join the eight we had:

- an open-plan office with a shared bench,
- two desk pods with lockers,
- a glass meeting room,
- an executive suite,
- headset booths for a call centre,
- a studio with a server rack.

Stairs got two new looks and escalators got two more, and every new piece has a night glow, so it
lights up after dark like the rest of the tower.

Apartments and shops are not done. Apartments are waiting on the home-layout rework, which puts a
bed, shower, kitchen and couch in every home, so we would rather draw them once. Shops are being
drawn now, with spots for staff to stand and work, to match the staff work already in the game.

## Next: new room art

The biggest gap is the rooms. Stairs and escalators have one look each, and the widest rooms have
only two layouts, so they start to look stamped out as a tower grows. The next request, AR-023, asks for:

- stairs and escalator variants,
- third layouts for the wide rooms,
- vacant twins, the empty look for homes,
- glow masks, so the new rooms light up at night.
