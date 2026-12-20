# 3. Trees relate to each other, with no hierarchy

Accepted 2026-12-08.

## Context

It's tempting to draw life as a neat tree, with big areas at the top and smaller ones beneath. Two versions of the Almanac worked that way. It suited work, where things are well defined, and fell apart on personal life.

A family holiday belongs to Family and to Leisure. Friendships need no sub-areas, while other areas want several. With a fixed hierarchy you had to pick one home for each thing, and then remember which you'd picked. Life turned out to be more like a web.

## Decision

Every lasting area, at any size, is a Tree. Trees link to each other through one property, `related`. The link has no direction: make it from either end, and it shows on both.

A Shoot or Leaf names the Tree it's for, or several. There the kinds give the direction, because a project is always for an area and never the other way round.

## Rejected

- **Branches inside Trees**, first as a checklist and then as notes of their own. Both forced one shape on every area of life.
- **Trees with parent Trees.** Adding a Self-care Tree under Health and Hobbies made those two list it as their child, which wasn't true either way round. What proved useful was seeing related Trees on a Visit, not the hierarchy.
- **Two kinds of link, "part of" and "related".** Every link would need a judgement call.

## What it costs

You can't browse "everything under Family", and balance across related Trees can't be added up in core Obsidian. The Seasonal walk covers that by eye.
