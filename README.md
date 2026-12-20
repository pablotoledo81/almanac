# Almanac

A place for keeping track of things that need doing without losing sight of things that matter. It is designed to help us make conscious choices about how we spend our time, and attend to the different areas of our lives in a more balanced way. It's a simple system of notes, built around Obsidian templates and views.

## Why it exists

Most productivity systems are built around tasks and projects. The things that matter most over a lifetime, such as health, money, relationships and spirituality, only get a place in them when there's a project to do or something to 'fix'. But often they don't need doing. They need thinking about, checking in on and looking after.

The Almanac holds both: the projects and tasks that are part of life and have to be managed, and the lasting areas that matter whether or not there's anything to do.

They belong together because time and attention are finite. The areas we give most to, often work, tend to flourish, and the ones we neglect tend to wither. We all favour some over others, mostly without noticing. The Almanac won't fix that, but it makes it visible, and if you use it honestly it can help you bring back some balance.

That's why it's a garden. Life is less like a factory line and more like something you grow and tend. [ADR 1](docs/adr/0001-garden-language.md) has the full story.

The Almanac has four goals:

1. **A trusted place to capture thoughts.** Getting a thought in costs a title and nothing more.
2. **Balance.** You can see when time, attention or energy goes disproportionately to one area while another is neglected.
3. **Less overwhelm.** Dormant helps most so far: it's an agreement with yourself not to do something for now. How else to reduce overwhelm is [an open question](docs/open-questions.md).
4. **Light enough to keep going.** Above all, the Almanac must not create more work and admin. A little is fine: one or two Visits, maybe 20 minutes a week. There's no long review to fall behind on.

## What it won't do

It won't give you balance by itself. It nudges you to stop and look, and the looking is up to you. Without it, the Almanac is just another task tracker, and there are plenty of those. The value is in the reflection.

It isn't for hard deadlines and appointments, which belong in a calendar, or for admin nudges, which belong in a task app. Something you care about with no hard deadline belongs here.

## How it works, in short

The lasting areas of your life are **Trees**. Attention is the water. A Tree can be Healthy, Thirsty (not enough water) or Drowning (too much water). Projects are **Shoots** and tasks are **Leaves**, and they feed the Trees they're for, where that helps. A Tree can be perfectly healthy with neither.

You **Visit** a Tree to check in on it, and now and then take a **Seasonal walk** past all the big ones together. A new thought lands as a **Seed**, to sort later.

The same design serves a personal Almanac and a work one. Only the Trees differ.

## What it must always be

- **Simple and low-tech.** At its core it's notes in a vault that carry states and gently nudge you when they need a look. That's all.
- **Manual first.** Everything works by hand, on desktop and phone. Command-line tools and assistant skills are sugar on top, never something it depends on.
- **Nothing to run.** No servers, services or APIs to deploy or keep alive.
- **Cross-platform.** Mac, Windows, iPhone and Android: anywhere Obsidian runs.
- **Core Obsidian only.** No community plugins, and no cost to performance or stability.
- **A model, not a method.** It defines kinds of note, links, states and dates. How you use them is up to you.

## Start here

Needs **Obsidian 1.10.3 or later**. [SETUP.md](SETUP.md) covers opening the vault and using it day to day.

- [GLOSSARY.md](GLOSSARY.md): what the words mean
- [docs/adr/](docs/adr/): the main decisions, and why
- [docs/design.md](docs/design.md): how it looks, and why
- [docs/open-questions.md](docs/open-questions.md): what we don't know yet
- [docs/research/](docs/research/): what we've learned about Obsidian, and about using Claude with a vault
- `vault/`: a ready-to-open vault, with its templates, views and settings
- `scripts/`: `sort-notes`, which files notes into folders by kind (optional)

Versions are git tags. Open work is in [GitHub issues](https://github.com/pablotoledo81/almanac/issues).

**This repo holds nothing personal or work-related, ever. Examples are generic.**
