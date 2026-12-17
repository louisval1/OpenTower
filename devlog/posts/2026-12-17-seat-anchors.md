---
title: Workers now sit on their chairs
date: 2026-12-17 18:00
tags: art, people, offices
summary: Seated office workers are drawn on the desk chairs instead of beside them.
cover: people-seat-anchors.png
---
A playtest caught seated workers floating next to the desks, because a person's spot in a room was any x inside it.

Each of the eight office looks now lists where its chairs are. A seated worker picks one of those chairs
(a fixed pick per person, so the same worker keeps the same seat, and two can share) and is drawn there.
This only changes where the figure is drawn, never the simulation.

![Seated workers](people-seat-anchors.png "Real build screenshot: workers at their chairs in three office looks")

A follow-up fixed two leftovers. Workers in one office now take different chairs (ranked by id, with a per-room
starting chair, so only a full room shares), and every seated worker sits on the same line at the desk instead of
sliding forward with the walking lanes, drawn behind anyone standing or walking.

![Distinct chairs](people-seat-assign.png "Real build screenshot: seated workers on separate chairs, same seat line")
