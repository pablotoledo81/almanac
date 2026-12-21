# 7. Manual first, in core Obsidian

Accepted 2026-12-01, updated 2026-12-08.

## Context

Trees last for decades, so the Almanac has to last too. Plugins get abandoned, scripts break and assistants change. A system that depends on them stops working when they do.

It also has to be there when a thought or a spare moment turns up, which is often on a phone. And if it takes effort to run, it becomes one more thing to keep up with, which is what it's meant to relieve.

## Decision

Everything works by hand, on desktop and phone, with no script or assistant running and no community plugins. Those can make it nicer, but nothing may depend on them. A view that core Obsidian can't do comfortably is dropped, not engineered.

At its core the Almanac is notes in a vault that carry states and nudge you when they need a look. It needs no servers, services or APIs, and works anywhere Obsidian does.

What follows from that:

- **Views go by `type`, not folder.** Filing notes by hand was a real drag, above all on the phone. Now folders are only for tidiness, and `sort-notes` fills them if you run it.
- **Templates are bare.** People write first and apply a template after, so one adds properties and views, with no placeholders or headings. Headings were mostly deleted. Optional layouts have them if you want them.
- **Calm pages, not a dashboard.** One crowded page felt like a productivity tool, and was worse on the phone. There are several small pages instead.
- **Property names are 9 characters or fewer.** The mobile app cuts off longer ones.

## Rejected

- **A service or app of its own**, even a small one. It would need hosting, updating and keeping alive, and would stop working when it did.
- **Community plugins.** Many would make it nicer, but each one can be abandoned or break on an update.

## What it costs

Creating a typed note takes two steps, and nothing is enforced.
