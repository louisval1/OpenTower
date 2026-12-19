---
title: The Transit Hub and the Sky Garden come alive
date: 2026-12-19 12:00
tags: simulation, visitors, fix, qa, balance
summary: A QA round found that the Transit Hub and the Sky Garden felt dead. The garden turned visitors away because of a fixed cap, and the hub had no visit settings and a bug that dropped every visit. Both now get visitors; two follow-ups are still open.
cover: glossy-critic-transit-night.jpg
---
Our QA team ran another round today, and two of the big late-game rooms felt dead. The Sky Garden
had empty benches all evening. The Transit Hub had nobody in it at all. Both are fixed now. Here is
what was wrong, in plain terms.

![Transit Hub art at night](glossy-critic-transit-night.jpg "Real build screenshot: the Transit Hub on its art, from an earlier forced test scene, before this fix")

## The Sky Garden: a cap that did not grow

The game limits how many visitors can be in the building at once. That limit was fixed at **40**.
In a small tower that is fine. In a tower of about **600 people**, those 40 places were always
taken by visitors to other rooms. Every garden visit had to wait in line, and by the time its turn
came, the garden's evening window had closed. So the benches stayed empty.

Now the cap grows with the size of the tower. In our test tower, the garden serves **154 visits**,
turns **none** away, and has **22 people** on its benches at the busiest moment.

## The Transit Hub: no settings, and a wrong floor

The hub had two problems on top of each other.

- **It had no visit settings at all.** Other visitor rooms say when people come and how long they
  stay. The hub said nothing, so nobody came.
- **A bug dropped every visit anyway.** Before a visit is booked, the game checks that visitors can
  actually reach the room. For the hub, that check looked at its basement floor, not the floor
  where its stair arrives. The answer was always "no".

Now the hub has commuter hours, **06:30 to 09:30** and **16:30 to 19:30**, short stays and
**12 seats**. The reach check looks at the right floor, and our automated test now sees the hub
earning visit income.

## Caveats and what is next

- **More visitors means more lift traffic.** Big towers will now carry more visitors than before.
  The next automated balance run will check whether the lifts keep up.
- **Parking totals at the hub still use the old reach check.** This is a small follow-up, and we
  will fix it next.
