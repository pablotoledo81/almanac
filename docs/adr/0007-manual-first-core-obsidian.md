# 7. Manual first, in core Obsidian

Accepted 2026-12-01, updated 2026-12-29.

## Context

Trees last for decades, so the Almanac has to last too. Plugins get abandoned, scripts break and assistants change. A system that depends on them stops working when they do.

It also has to be there when a thought or a spare moment turns up, which is often on a phone. And if it takes effort to run, it becomes one more thing to keep up with, which is what it's meant to relieve.

## Decision

Everything works by hand, on desktop and phone, with no script or assistant running and no community plugins. Those can make it nicer, but nothing may depend on them. A view that core Obsidian can't do comfortably is dropped, not engineered.

At its core the Almanac is notes in a vault that carry states and nudge you when they need a look. It needs no servers, services or APIs, and works anywhere Obsidian does.

What follows from that:

- **Views go by `type`, not folder.** Filing notes by hand was a real drag, above all on the phone. Now folders are only for tidiness, and `sort-notes` fills them if you run it.
- **The body is there before you write.** People write first and choose a kind after. When a kind's template held the header and lists, they landed below the text, and moving them was a real pain on the phone. Now one default template, Seed, gives every plain new note the same header, Description and Related, and a kind's template only sets properties. There are no other headings and no optional layouts, because nobody used them.
- **Calm pages, not a dashboard.** One crowded page felt like a productivity tool, and was worse on the phone. There are several small pages instead.
- **The Almanac sets no hotkeys.** It used to put Insert template on Ctrl+T, which is Obsidian's own shortcut for a new tab. Choosing your own takes seconds.
- **Property names are 9 characters or fewer.** The mobile app cuts off longer ones.

## Rejected

- **A service or app of its own**, even a small one. It would need hosting, updating and keeping alive, and would stop working when it did.
- **Community plugins.** Many would make it nicer, but each one can be abandoned or break on an update.

## What it costs

Creating a typed note takes two steps, and nothing is enforced. The default template needs Obsidian 1.16, and notes made with Quick capture or the share sheet don't get it, so their body has to be added by hand.
