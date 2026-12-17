---
title: A proper menu, a build bar, saves and settings
date: 2026-12-17 07:48
tags: ui, save-load, accessibility
summary: The game now looks and feels like a game you can start, stop and come back to.
cover: ui-main-menu.jpg
---
This is the "everything around the tower" update.

## A look for the interface

After the art direction settled (see the earlier post), the interface got a theme to match: dark
charcoal panels with brass edges, a serif font for titles and a clean one for numbers. The top bar has
real plates for funds and population, and the Tower and Finance reports look the part.

![The main menu](ui-main-menu.jpg "Real build screenshot: the main menu with Continue, New tower, Load, Options, How to play and Quit")

The main menu shows your most recent save, with a thumbnail, funds, population and when you last played.

## The build bar

The build bar was rebuilt around icon tabs: Structure, Work, Living, Food and Shops, Transport, Hotel,
Services and Visitors. Cards show a price chip. Locked tabs show a padlock and the tier that unlocks
them. If you cannot afford something it says by how much it falls short. Each card has an (i) button
that opens a detail popup, new items are tagged NEW, and every target is at least 48 pixels so it works
on touch. A floor ruler and a small, collapsible minimap help you find your way up a tall tower.

## Saving, loading and settings

- **Save slots and autosave.** You can keep several towers. In the browser, saves are stored in the
  browser itself, and we tested that a save survives a page reload.
- **Careful with bad files.** If a save is from a newer version or cannot be read, the list says so
  instead of crashing.
- **Options.** Separate volume sliders for music, ambience, effects and the interface.
- **Key rebinding.** A Controls tab lets you change any key. If you pick one that is already in use, the
  game tells you what it clashes with and lets you swap or cancel.
- **Esc** now backs out of the current action (a drag, a tool, a selection) first, and only opens the
  pause menu when nothing is left to cancel.

![The load list](ui-load-list.jpg "Real build screenshot: three saves with thumbnails, one marked autosave, plus rows for a newer-version save and an unreadable one")

## What is still rough

At 1280 pixels wide the top bar was briefly too crowded and clipped one button. We have fixed several of
these as they turned up, and we will keep checking narrow windows.
