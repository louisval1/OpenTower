---
title: Drawing the building's veins
date: 2026-12-18 12:00
tags: feature, simulation, ui
summary: Rooms now need power and water to work, and a new Lines tool lets you drag both through the tower.
cover: lines-tool.jpg
---
A room with no power or water is just a box. Now the tower knows it.

![Dragging a power line with the Lines tool](lines-tool.jpg "Real build screenshot: dragging a power line, with its cost tag")

## The Lines tool

Press the Utilities button in the left tool column (or the U key) and drag. Power lines are amber and solid. Water lines are blue and dashed. On a tablet, paint with a finger, then confirm. A tag shows the price before you commit, such as "Power branch, 7 cells, $210".

Lines run through a new Utility Shaft. Risers carry them between floors, and branches carry them along a floor to each room.

## Where it all comes from

A power station and a water pumphouse sit in the basement. Every new tower starts with a free set: both plants and an eight-floor shaft. In the early tier, new rooms connect themselves for a small fee. Above floor 8, you extend the shaft yourself.

Plants have a limit. Connect more than they can supply and the farthest rooms are shed and tagged Overloaded.

![Room tags showing connected, no power and overloaded](lines-room-tags.jpg "Real build screenshot: room tags for connected, no power and overloaded")

## What it means for tenants

- A room with no line stays empty. No tenants move in and nothing sells.
- A tenant who loses power or water pays no rent that day and gets stressed.

Each room is tagged so you can see its state at a glance: a tick when connected, "No power" with a cross, or "Overloaded" with a warning triangle.

## Honest notes

- This is the first half of the utilities plan. Outages, repair crews and maintenance rooms come later.
- Saves from before this version cannot be loaded.
- Plant capacity and line prices are first guesses until the balance runs.
