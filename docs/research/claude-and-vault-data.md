# Where vault data goes when Claude works with it

Findings behind the rules for skills that read a vault ([#12](https://github.com/pablotoledo81/almanac/issues/12)).

**Read from Anthropic's, Apple's and Obsidian's own pages between 24 November and 10 December 2026, plus one check on 19 December.** Policies change, so check the source before relying on any of this. "Consumer" means a personal plan with model training turned off.

## What matters most

1. **Never send feedback on a chat that has read a vault.** A thumbs up or down stores the whole conversation for up to 5 years, and it may be used for training even with training off.
2. **Keep personal and work vaults in separate accounts.** A work organisation's owner can export its conversations.
3. **Check memory separately.** Deleting a chat doesn't delete what memory took from it.
4. **Delete, don't archive.** Deleted chats leave Anthropic's systems within 30 days, apart from content flagged for safety, which can be kept for 2 years. No limit is documented for chats you keep.
5. **Connect as little as possible.** Use one subfolder, not the whole vault.

Sources: [storage](https://privacy.claude.com/en/articles/10023548-how-long-do-you-store-my-data), [training](https://privacy.claude.com/en/articles/10023580-is-my-data-used-for-model-training), [memory](https://support.claude.com/en/articles/11817273), [organisation exports](https://support.claude.com/en/articles/13346720).

## Claude Code on your computer, or the app in the cloud

- **Claude Code on your computer** reads files locally. Only what the model sees is sent.
- **A cloud session in the app** copies each file it reads to Anthropic's servers, and keeps it until you delete the session ([source](https://support.claude.com/en/articles/15520349-use-claude-cowork-on-web-desktop-and-mobile)).

Content the model reads goes to Anthropic either way.

## Claude Code settings

From the [data usage](https://code.claude.com/docs/en/data-usage) page and the rest of the Claude Code docs:

- **Transcripts** are plain text under `~/.claude/projects/`, kept for 30 days. `cleanupPeriodDays` shortens that; the minimum is 1. It doesn't clear `history.jsonl` (the prompts you typed) or auto memory. `claude purge <path>` does.
- **Auto memory** is on by default and stored locally. Turn it off with `"autoMemoryEnabled": false`.
- **Feedback:** `/feedback`, `/bug` and `/share` upload the conversation, kept for 5 years. Saying yes to the transcript survey uploads it for up to 6 months. `DISABLE_FEEDBACK_COMMAND=1` and `CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY=1` turn these off.
- **Read-only:** deny rules win over everything, so denying `Edit`, `Write` and `Bash` blocks writing. Plan mode isn't a safe block. The shell sandbox isn't available on native Windows.
- **VS Code** starts in auto mode by default. `claudeCode.initialPermissionMode` changes it.
- **Two accounts on one computer:** `CLAUDE_CONFIG_DIR` gives each its own login, settings and history.

Not documented, as far as we could find: whether Claude Code uses the app's memory, whether the VS Code extension honours `CLAUDE_CONFIG_DIR`, and any way to delete a local session from Anthropic's side before the 30 days are up.

## Where the vault itself is stored

- **Obsidian doesn't encrypt notes on the device.** Use the computer's own disk encryption.
- **Obsidian Sync** is end-to-end encrypted by default ([source](https://obsidian.md/help/sync/security)).
- **iCloud Drive** is encrypted, but Apple holds the keys unless Advanced Data Protection is on ([source](https://support.apple.com/en-us/102651)). New users in the UK can't turn that on ([source](https://support.apple.com/122234)).
- Don't use two sync services on one vault.

## Reaching a vault from the phone

For [#7](https://github.com/pablotoledo81/almanac/issues/7), checked 19 December 2026:

- **A cloud session can't sync a vault by itself.** [Obsidian Headless](https://obsidian.md/help/sync/headless) (open beta) runs Sync without the desktop app, but it connects over WebSockets, which the cloud session's proxy didn't support. Obsidian's server was also blocked by default.
- **An always-on computer could.** It would run Headless and Claude Code, driven from the phone through [Remote Control](https://code.claude.com/docs/en/remote-control). Not tested. It would keep a readable copy of the vault on that computer.
