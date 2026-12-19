---
title: A polish pass on people, menus and reports
date: 2026-12-18 02:00
tags: polish, people, ui, tablet
summary: We audited rooms, people and screens, then fixed the worst of it. People no longer pop into their seats, cleaners clean, and reports, toasts and the tablet top bar got clearer. Since then: bigger touch targets, six new wide-room layouts with night glow, and residents who sit on the couch.
cover: polish-topbar-tablet-1024x600.jpg
---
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

Apartments and shops followed, and they are in the next section.

## Shops and homes: less of the same, part two

The art for shops and homes is drawn. It is not yet wired into the game, so you will not see it in
a tower until that is done.

**Twelve new shop looks.** Four new boutiques, four new snack
bars and four new bistros. Each one has a clear spot behind the counter where staff can stand, and
places for customers to sit or browse. That is what lets us add clerks later without redrawing the room.

**Six new apartments.** A harbour flat, an alpine cabin, a lighthouse, a camera loft, a conservatory
and a desert modern home. **Four new condos** join them. Every home follows the rule we set: a bed, a
shower, a kitchen and a living area with a couch. The order of those four zones is different in each
home, so two neighbours do not read as the same room. Each has a night glow, so lamps and TVs light up
after dark.

**A regression, caught and fixed.** A test on main that checks seat heights started failing: the kinds of
seat did not match their anchors. We caught it in review and fixed it.

## Since then: touch, wide rooms and couches

Three more changes have merged.

**Interface leftovers (PR 218).**
- Pagers, Dismiss, rent buttons and the footer links on the menu are now 48 px tall or wide, so they
  are easier to hit with a finger.
- Screens now share one set of colour tokens, so the same kind of thing looks the same everywhere.
- Keyboard and controller focus now shows a cream-and-brass ring, so you can see where you are.

**Wide rooms and night glow (PR 220).** Six wide rooms now have a third layout: the cinema, transit
hub, sky garden, event hall, clinic and recycling plant. The new layouts have a night glow. So do the
empty floors, the escalators, the transit hub and the sky garden, which were dark after sunset before.
On the empty floors the glow is faint, a thin line along the baseboard.

**Residents sit on the couch (PR 230).** Before, a resident at home perched on a round pouf. Now they
sit on the couch to watch TV, have a drink, read or use the phone. All 26 characters have new art for
it, so each one still looks like themselves.

![A resident on an apartment couch at 21:30](polish-couch-poses.jpg "A resident on an apartment couch at 21:30")

**What we have not checked.** We have not looked closely at the couches in condos. Seats for the
cinema, transit hub and sky garden are not wired in yet, so people there still stand.

**A real icon set.** Thirty-three glossy icons now replace the placeholder glyphs in the menu, tool
column, speed keys, top bar, report and build tabs, and the attention log. The four attention states
differ by shape as well as colour, so they hold up for colour-blind players. The main menu backdrop
moved to the same charcoal and brass, and the build tabs got clearer hover, pressed and locked states.
One catch: the new icons made the top bar squeeze "Tower" and "Finance" down to "T" and "F" at 1280
wide. We fixed it so the icons drop first and the words stay.


## Next

The rooms were the biggest gap, and the wide rooms and escalators now look less stamped out. What
is left is wiring: seats for the cinema, transit hub and sky garden, and a closer look at condo
couches. The fish tank and neon sign art (AR-027) has landed in four rooms, so the room-detail
animations have something to show.
