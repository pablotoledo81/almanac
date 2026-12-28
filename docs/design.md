# How the Almanac looks, and why

The look is called **Ledger**: notes and pages read like a well-kept account book. It should feel calm. If a page starts to feel like a productivity dashboard, something has gone wrong.

That came from use. An early version put everything on one Tending page with tables, filters and toolbars. It was crowded, worse on the phone, and felt like chaos.

## The rules

1. **Colour only ever means state.** It goes on the icon and the state word, and in a note's header on the kind beside it. It never goes on a card, a fill or a background. A Thirsty Tree stands out because nothing else is competing.
2. **Each kind has one icon, everywhere, and so does a Seed.** A tree, a sprout, a leaf and an open book, and an acorn for a Seed. You know what a row is before you read it. A Leaf is outlined while it's open and solid once it's finished. A Reference and a Seed have no state, so theirs are always grey. A plain small dot means the `type` isn't one the Almanac knows, though in Shapes a Seed is a small dot too.
3. **Flags are a clock and a bold word, in the text colour.** A state is your judgement and a flag is a fact ([ADR 5](adr/0005-states-are-judgements.md)), so they look different. A flag with its own colour would break rule 1.
4. **Lists are rows on thin lines.** No cards. Rows line up, so you can run your eye down the names or the states, and a long list stays quiet.
5. **Every note reads in the same order:** title, state and kind, flags, dates, your writing under Description, Related. It's the same on every kind of note, and only the header comes before your writing.
6. **Nothing looks editable.** Properties and toolbars are hidden. Embedded tables felt fragile, and were easy to drag or change by accident.
7. **Phone first.** Desktop is the same layout in a readable column, not a different design. Rows and links are big enough to tap.
8. **It belongs in Obsidian.** One typeface, taken from your theme, along with its text and line colours. Light and dark are equals.

The exact colours and sizes live in `vault/.obsidian/snippets/almanac-ledger.css`. They aren't repeated here, so there's only one place to change them.

## The pages

You choose a page by what you want to look at, so each one answers a single question:

- **Home:** what's due a visit? It shows nothing else except the way to the other pages.
- **Leaves:** where has each action got to?
- **Shoots:** where has each project got to?
- **Trees:** what's the whole picture?
- **Shed:** what needs tidying? Seeds to sort, odd notes and Pruned ones are chores, so they're kept off Home and don't greet you every time.

Shoots and Leaves both run Active, Dormant, Done. Every section is grouped by the first note each one names, so what's resting or finished on a Shoot or Tree sits together. Dormant comes before Done, so a growing Done list doesn't bury it.

Every page except Home ends with the same row of links.

## The icons

Plants is the default, because everything that grows is then a plant. The other sets ship too, and you can switch by turning one snippet off and another on. Monograms spell the kind out, so they don't rely on shape alone. There a Seed is a dot in the square, because S is already Shoot.

## Learned in use

- **Four tables on a Tree were too many**, above all on the phone. Three short ones were still too many, as a Tree with nothing growing on it showed headings over blank space. Now every note has one list, Related.
- **Group names mustn't look like section headings.** On the Leaves page you couldn't tell the two levels apart, so group names became small, quiet labels.
- **Resting notes need to be where you already look.** They had a page of their own. It went unused, so what was on it was forgotten.

## Adding something new

Ask these first:

- Does it use colour for anything except state?
- Can it be a row, like everything else?
- Does it have an icon in all four sets?
- Does it keep the reading order, with your writing before Related?
- Is it calm on the phone, in light and dark?
- Can core Obsidian do it ([ADR 7](adr/0007-manual-first-core-obsidian.md))?
