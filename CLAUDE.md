# Working on the Almanac

Read `README.md` for what it is and why, and `GLOSSARY.md` for its words. If a skill looks for `CONTEXT.md`, use `GLOSSARY.md`. Decisions are in `docs/adr/`, and research is in `docs/research/`. Read `docs/design.md` before changing how anything looks.

## Rules

- **This repo is public.** Nothing personal or work-related goes in files, commits, issues or pull requests: no real names, and nothing about the owner's own vaults, accounts or machines. Use generic examples, and check every change for this before pushing.
- **Manual first, core Obsidian only** ([ADR 7](docs/adr/0007-manual-first-core-obsidian.md)). Nothing may depend on a script, a plugin or an assistant. Nothing needs a server, service or API to be deployed, and everything works on Mac, Windows and phones.
- **Don't read or write a real vault** until the rules in [#12](https://github.com/pablotoledo81/almanac/issues/12) are settled. Test in a sandbox vault with made-up notes. Confirm its full path before writing, because sandboxes often sit next to real vaults.
- **Open work lives in GitHub issues**, and things we don't know yet live in `docs/open-questions.md`. Use a branch and a pull request. The owner merges, and makes the version tags.
- **Scripts come in two versions**, `.sh` for Mac and `.ps1` for Windows PowerShell 5.1, with the same behaviour.

## How we work

- **Zoom out first.** Before any detail, ask what the deliverable is, who will run it and where, whether it's a one-off, and how much time and risk it deserves. Ask again every so often.
- **Match the process to the job.** If it's small and clear, just do it. Plan only what's foggy.
- **Default to throwaway.** Build for reuse only when reuse is a stated goal.
- **Try it on the real machine early**, before writing much down.
- **Bring decisions to the owner.** Don't settle them as defaults buried in a document.
- **Docs explain why, briefly.** The vault itself shows how. Record a decision as a short ADR: the problem behind it, what was decided, and what was rejected.


## Agent skills

### Issue tracker

Issues and specs live in this repo's GitHub issues. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default triage labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.
