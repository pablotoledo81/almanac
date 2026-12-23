# Creating a note with its kind and template already in place

What core Obsidian can do, with no community plugins. Checked on 23 December 2026 against Obsidian's help (the 22 December copy of its [source](https://github.com/obsidianmd/obsidian-help)), its changelog and its plugin API. The newest public version is 1.16.2, from 22 December. Nothing here has been tried on a device yet.

Each point is marked where it isn't a plain documented fact: **inferred** means it follows from what the docs say, and **unknown** means the docs are silent.

## Answer

**Yes, in one step, since late 2026. But nothing gives you a choice of kinds in one step on every device.**

- **On the phone, Quick capture does it.** You set up a "location" for each kind, with its own folder and template, and put them in a widget. Obsidian 1.14 and iOS 26, or Obsidian 1.16 and Android 8.
- **On every device, one template can be the default for new notes.** This is new in 1.16. There's only one, so it suits one kind.
- **A Base's New button fills in properties from the view's filters.** No source shows it adding a body, or letting you pick a template.
- **On the desktop, the command line can create a note from any template.** It needs a terminal, so it's no help on the phone.
- **An `obsidian://new` link can carry a whole note's text.** It has no template option, so the text would be a second copy of the template.

Inserting a template by hand has also improved: from 1.16, with the cursor at the very start of the note, it goes in below the properties and above the text.

## Compared

"Any kind" means it can be set up for Leaf, Shoot and Tree side by side.

| Way | Properties | Body | Any kind | Desktop | Phone | Needs |
|---|---|---|---|---|---|---|
| Quick capture location | Yes, from its template (inferred) | Yes | Yes | No | Yes | 1.14 and iOS 26; 1.16 and Android 8 |
| Share Sheet location | Yes, from its template (inferred) | Yes | Yes | No | iOS only | 1.13 and iOS 18 |
| Default template for new notes | Yes | Yes | No, one per vault | Yes | Yes | 1.16 |
| Unique note creator | Yes | Yes | No, one template | Yes | Yes | 0.8.3; link from 1.12 |
| Daily notes | Yes | Yes | No, one note a day | Yes | Yes | 0.6; link from 1.7 |
| New button in a Base | From the filters | None documented | Yes, by view | Yes | Yes | 1.9.10; better from 1.10 |
| `obsidian://new` link | Yes, written in the link | Yes, written in the link | Yes | Yes | Yes (inferred) | 0.11 |
| Command line, `create template=` | Yes (inferred) | Yes | Yes | Yes | No | 1.12, with its installer |
| Insert template, by hand | Merged in | At the cursor | Yes | Yes | Yes | 1.4 to merge; 1.16 for placing |
| Web Clipper | Yes | Yes | Yes | Yes | Yes | Only from a web page |
| Bookmark | – | – | – | – | – | Opens things; makes nothing |

Versions are the first public release where the notes make that clear. The early ones (0.x) predate properties, so treat 1.4 as the floor for those.

## Details

### Default template for new notes

- Set in Settings → Files and links. It covers New note, the file explorer, Canvas, and links to notes that don't exist yet. Daily and unique notes keep their own templates ([1.16 desktop](https://obsidian.md/changelog/2026-12-22-desktop-v1.16.2/)).
- The phone has it too: mobile 1.16.0 [includes the desktop changes](https://obsidian.md/changelog/2026-12-02-mobile-v1.16.0/), and [mobile 1.16.1](https://obsidian.md/changelog/2026-12-09-mobile-v1.16.1/) mentions its picker on iPhone.
- **Unknown:** whether it applies to notes made from a Base, the quick switcher, an `obsidian://new` link or the command line. The release notes list none of these.
- **For the Almanac:** a new note with no `type` is a Seed. Making Leaf the default would turn every new thought, and every note made by following a link, into a Leaf.

### Quick capture (phone)

- A location can create a note in a chosen folder, with an optional template and an automatic or fixed title. It can also open the note afterwards ([Quick capture](https://obsidian.md/help/quick-capture)).
- A Home Screen widget can show several locations, so one tap could choose Leaf, Shoot or Tree. On iOS there's a Shortcut for it as well ([iOS](https://obsidian.md/help/ios)). Android has up to four Quick Settings tiles.
- `{{content}}` in the template marks where the captured text goes. `{{date}}` works. `{{title}}` isn't in its list.
- An automatic title uses the [first 80 characters](https://obsidian.md/changelog/2026-11-02-mobile-v1.15.0/) of the text. On iOS, Apple Intelligence can write one instead.
- **For the Almanac:** the current templates have no `{{content}}`, and the docs don't say where the text goes without it. Adding it would leave the literal word in notes made with Insert template (inferred), so this may need separate capture templates.
- **Unknown:** whether locations sync between devices or are set up on each one, and whether an empty capture can be saved.

### New button in a Base

- It came with Bases, to create a file that [matches the current view's filters](https://github.com/obsidianmd/obsidian-help/blob/master/Release%20notes/v1.9.3.md). [1.10](https://github.com/obsidianmd/obsidian-help/blob/master/Release%20notes/v1.10.md) got better at working out values, and [1.10.6](https://github.com/obsidianmd/obsidian-help/blob/master/Release%20notes/v1.10.6.md) adds properties from "has property" filters.
- So a view filtered on `type == "leaf"` and `state == "Active"` should give a note both. A filter that is a formula, such as the Almanac's `formula.namesThis`, probably can't be worked backwards (both inferred). `related` wouldn't be filled in on a Tree or Shoot.
- Users asking for templates here say it sets [only properties and the folder](https://forum.obsidian.md/t/bases-new-with-template-for-new-button/102639?page=2). That request had no staff reply in the pages read, which were saved in October, before 1.16. The [roadmap](https://obsidian.md/roadmap/) doesn't list it.
- **Phone:** the help describes the toolbar on phones and moves only Results, Sort, Group and Properties [into a menu](https://obsidian.md/help/bases/views), so New stays on the toolbar (inferred).
- **Hidden toolbar:** New is part of the toolbar, and the Almanac hides the toolbar with CSS, so it goes too. The help gives no command or link for it. The CSS could show New alone, though that means relying on another of Bases' internal class names (inferred).
- [Kanban views](https://obsidian.md/help/bases/views/kanban) (1.14) have their own New button in each column, which also sets that column's value. It isn't on the toolbar, so it should survive hiding it (inferred).

### Insert template into a note that already has something in it

- **Body:** goes in at the cursor, or at the last cursor position if the cursor isn't in the body ([Templates](https://obsidian.md/help/plugins/templates)). There's no setting for the position: you choose it by placing the cursor.
- **At the start of a note with properties:** goes in below the properties, since [1.16](https://obsidian.md/changelog/2026-12-22-desktop-v1.16.2/).
- **Properties:** all the template's are added, and [merged with the note's](https://obsidian.md/help/properties), since [1.4](https://github.com/obsidianmd/obsidian-help/blob/master/Release%20notes/v1.4.md). If the note's properties can't be read, 1.16 no longer replaces them.
- **Unknown:** which value wins when both have the same property, whether an empty value in the template clears a filled one, and whether lists are joined. The Almanac's state templates, such as `Done.md`, rely on the template's value winning, but the docs don't promise it. The empty `related:` in `Leaf.md` is the case to test.
- **Reading view:** the command palette [no longer offers it](https://obsidian.md/changelog/2026-12-22-desktop-v1.16.2/) there, because the inserted text was lost. The Almanac opens notes in Reading view, so you have to switch to editing first.
- **Phone:** 1.16 adds it to the [editing toolbar](https://obsidian.md/changelog/2026-12-09-mobile-v1.16.1/) for the title and properties, if Native interface is on and a template folder is set.

### `obsidian://` links

- `new` takes `content`, `append`, `prepend`, `overwrite`, `heading` and others. **There's no template option** ([Obsidian URI](https://obsidian.md/help/uri)).
- `content` can hold a whole note, properties included. Nothing says `{{date}}` is filled in, so `created` would be left as that text (inferred).
- `append` and `prepend` merge properties, since [1.7](https://github.com/obsidianmd/obsidian-help/blob/master/Release%20notes/v1.7.md), but you have to name the note.
- `unique` (1.12) and `daily` (1.7) open those features. The help says nothing about how their templates combine with `content`.
- `obsidian://capture` appears in the [mobile 1.16.2 notes](https://obsidian.md/changelog/2026-12-22-mobile-v1.16.2/), with a `type`. It isn't in the help. If it can name a location, a link on Home could start a Leaf on the phone. **Unknown.**

### Command line

- `obsidian create name="…" template=Leaf` creates a note from a template. `base:create` creates one in a Base's view, with a name and content but no template ([Obsidian CLI](https://obsidian.md/help/cli)).
- Desktop only, and Obsidian has to be running. It's off until you turn it on. It arrived in 1.12, and the help now asks for the 1.12.7 installer or later.
- It could only be an extra: under [ADR 7](../adr/0007-manual-first-core-obsidian.md), nothing may depend on a script.

### Daily notes and Unique note creator

- Each has one template ([Daily notes](https://obsidian.md/help/plugins/daily-notes), [Unique note creator](https://obsidian.md/help/plugins/unique-note)).
- Unique notes are named by the time, so you'd rename each one. Pointed at `Leaf.md`, "Create new unique note" would be a one-step new Leaf on any device, while New note stays a Seed (inferred). It uses the feature for something it isn't meant for.

### Widgets, Shortcuts, Share Sheet, Web Clipper, bookmarks

- **New note widget:** its [settings](https://obsidian.md/help/widgets) show a vault, but no template. On Android it can make a unique note instead (1.15.1). Whether it uses the default template isn't stated outright, though a 1.16.1 fix mentions templates in this widget.
- **iOS Shortcuts:** Open New Note has no template option. It was [asked for](https://forum.obsidian.md/t/mobile-add-the-ability-to-select-a-template-when-using-the-open-new-note-shortcut-command/110549) in January 2026. Use the Quick Capture Shortcut.
- **iOS Share Sheet:** each location can have a [template](https://obsidian.md/help/share-sheet), but you start from another app.
- **Web Clipper:** has its own [templates](https://obsidian.md/help/web-clipper/templates), kept in the browser. It could suit Reference notes made from web pages. It works in Safari on iOS and Firefox on Android.
- **Bookmarks:** can hold [files, folders, searches, graphs, headings, blocks and links](https://obsidian.md/help/plugins/bookmarks). The only links documented are pages open in the web viewer, so an `obsidian://` bookmark is **unknown**.
- **Note composer:** also has one template, used when you extract text into a new note.

## What this changes in `obsidian.md`

- "No creating a note from a template in one step" is out of date, for the reasons above.
- "No opening a page at startup" is also out of date: 1.11 added [Default file to open](https://github.com/obsidianmd/obsidian-help/blob/master/Release%20notes/v1.11.md), which can be a specific note.
- The Almanac's minimum is 1.10.3. The default template and the better Insert template need 1.16.

## To try on a device

In a sandbox vault, on 1.16.2, on the desktop and the phone:

1. Insert `Leaf.md` into a note that has text and a filled-in `related`, with the cursor at the very start. Does the body land above the text? Is `related` kept?
2. Do the same with the cursor in the middle, and with properties hidden.
3. Set a default template. Make a note from New note, a link, the quick switcher, a Base's New button, the New note widget and an `obsidian://new` link. Which ones use it?
4. Press New in a Leaves view. Which properties are set, and which folder does it land in? Try it in an embedded view with the toolbar showing, on the phone too.
5. Set up a Quick capture location for a Leaf, with the template as it is now. Where does the text go? Is `created` filled in? What does the title look like?
6. Put an `obsidian://new` link in a note and tap it on the phone. Does it work without naming the vault, and does `{{date}}` get filled in?
