# How the Almanac looks, and why

The look is called **Ledger**: notes and pages read like a well-kept account book. It should feel calm. If a page starts to feel like a productivity dashboard, something has gone wrong.

That came from use. An early version put everything on one Tending page with tables, filters and toolbars. It was crowded, worse on the phone, and felt like chaos.

![A Tree in light and dark, a Shoot and a Leaf](design/ledger-notes.png)

## The rules

1. **Colour only ever means state.** It goes on the icon and the state word, never on a card, a fill or a background. A Thirsty Tree stands out because nothing else is competing.
2. **Each kind has one icon, everywhere.** A tree, a sprout and a leaf. You know what a row is before you read it. A Leaf is outlined while it's open and solid once it's finished.
3. **Flags are a clock and a bold word, in the text colour.** A state is your judgement and a flag is a fact ([ADR 5](adr/0005-states-are-judgements.md)), so they look different. A flag with its own colour would break rule 1.
4. **Lists are rows on thin lines.** No cards. Rows line up, so you can run your eye down the names or the states, and a long list stays quiet.
5. **Every note reads in the same order:** kind, title, state and flags, dates, your writing, what grows here, Related. Your writing comes before anything the Almanac adds.
6. **Nothing looks editable.** Properties and toolbars are hidden. Embedded tables felt fragile, and were easy to drag or change by accident.
7. **Phone first.** Desktop is the same layout in a readable column, not a different design. Rows and links are big enough to tap.
8. **It belongs in Obsidian.** One typeface, taken from your theme, along with its text and line colours. Light and dark are equals.

The exact colours and sizes live in `vault/.obsidian/snippets/almanac-ledger.css`. They aren't repeated here, so there's only one place to change them.

## The pages

![Home and the views pages](design/ledger-pages.png)

There are several small pages, each answering one question, with Home as the way in. Every other page ends with the same row of links.

![A Tree on desktop](design/ledger-desktop.png)

## The icons

![The four icon sets](design/ledger-icons.png)

Plants is the default, because every kind is then a plant. The other sets ship too, and you can switch by turning one snippet off and another on. Monograms spell the kind out, so they don't rely on shape alone.

## What was tried and set aside

- **Four tables on a Tree.** Too cluttered, above all on the phone.
- **Field cards:** cards with coloured pills, and a coloured bar on each Shoot. Clear, but busy. Every note became a box with a badge.

  ![Field cards](design/explored-field-cards.png)

- **Washes:** the state fills the whole card. Bold, but colour took over the page, and a list of Trees turned into a patchwork.

  ![Washes](design/explored-washes.png)

- **Louder flags:** a highlighter, or a marked row. The first adds a colour that isn't a state. The second shouts about the whole note. Option 1 won.

  ![Flag options](design/explored-flags.png)

- **Group names that looked like section headings.** On the Leaves page you couldn't tell the two levels apart, so group names became small, quiet labels.

## Adding something new

Ask these first:

- Does it use colour for anything except state?
- Can it be a row, like everything else?
- Does it have an icon in all four sets?
- Does it keep the reading order, with your writing before what the Almanac adds?
- Is it calm on the phone, in light and dark?
- Can core Obsidian do it ([ADR 7](adr/0007-manual-first-core-obsidian.md))?

## About the pictures

These are mockups from December 2026 with made-up notes, not screenshots. Some details changed before 2.2 shipped:

- The **Waiting** state was added, and **Uneven** was dropped.
- "Due a look" became "Visit due" everywhere.
- The Tending, Standup and Pruned pages went. Home, Leaves and Shed do their jobs.
- The counts beside headings, and the "Also on…" sections, weren't built.
