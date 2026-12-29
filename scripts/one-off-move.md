# Moving a 2.2 vault to the new layout

Follow this once for each vault, from top to bottom, on a Windows computer. You do it all on a copy first (steps 3 to 6), then again on the real vault (step 7). Finish one vault before you start the next.

There are two scripts: one moves your notes, and one updates the vault's own files. Both do a dry run unless you add `-Apply`, and both write a log to `.almanac\logs` in the vault.

Notes and files don't match until both are done, so do steps 3 to 6 in one sitting.

## 1. Get ready

1. **Update Obsidian to 1.16 or later** on every device that opens the vault. Older versions can't do the new layout's default template.
2. **Let syncing finish, then close Obsidian** on every device. Keep it closed until step 6 says to open it. If the vault is in OneDrive or another synced folder, right-click it and choose **Always keep on this device**, wait for that to finish, then pause syncing.
3. **Get the `one-off-move` branch** from GitHub. It has the scripts and the new vault files. Either check it out, or choose the branch, then **Code → Download ZIP**, and unzip it. Keep it outside your vault. Get a fresh copy even if you have one already, as an older checkout can have the wrong line endings.
4. **Open Windows PowerShell** from the Start menu. Not PowerShell 7, or the one marked ISE.
5. Put your own paths in the first two lines below, then paste it all in. Only the first one changes from vault to vault. Don't end a path with a backslash. If a path has an apostrophe in it, type the apostrophe twice.

```powershell
$real = 'C:\path\to\vault'
$almanac = 'C:\path\to\almanac-one-off-move'
$move = "$almanac\scripts\one-off-move.ps1"
$update = "$almanac\scripts\one-off-update.ps1"
$vault = 'C:\almanac-move\trial'
$backups = 'C:\almanac-move\backups'
New-Item -ItemType Directory -Force $backups | Out-Null
Test-Path -LiteralPath $real, $move, $update
```

It should say `True` three times. If it doesn't, check the paths and paste it again.

`$vault` is the vault that the commands below work on. For now that's the copy. **If you close the window, paste this again before carrying on.** If you were on step 7, paste that step's command again too.

## 2. Make a copy to try it on

```powershell
robocopy $real $vault /E /COPY:DAT /DCOPY:DAT /XJ /R:1 /W:1 /NFL /NDL /NP
```

The table at the end should have 0 under **FAILED**. Copying this way keeps each file's dates, which File Explorer doesn't. Leave the copy where it is, outside any synced folder.

To start again with a new copy, or to do another vault, delete `C:\almanac-move\trial` first.

## 3. Do a dry run

This changes nothing. It writes a log of everything it would do.

```powershell
powershell -ExecutionPolicy Bypass -File $move -Vault $vault
```

If it says that running scripts is disabled, whoever manages the computer has blocked them. Stop there and ask them, or do the move on another computer.

**Read the last lines first.** `RESULT: READY` means it can go ahead. The path of the log is under it, and `notepad` followed by that path in quotes opens it. The log has text from your notes in it, so don't post it anywhere public.

Just above the summary is everything that needs a look:

- `SKIPPED`: the note won't move, and why. Usually its properties are broken, or have the wrong capital letters. Best fixed before you go on.
- `CHECK`: the note will move, but a value in it looks wrong, such as an unknown state. It's kept as it is, so you can fix it whenever you like.
- `LINK`: a link to somewhere else. It isn't followed, changed or backed up.

If you're on the copy, fix these in the real vault, let it sync, close Obsidian, pause syncing again and make a new copy.

**Then check the `created` dates.** A note without one gets its file's creation or modified date, whichever is earlier. Usually that's every Reference, and Seeds made without a template. This lists each date it would fill in, oldest first:

```powershell
$log = (Get-ChildItem -LiteralPath "$vault\.almanac\logs" -Filter 'one-off-move-dry-run-*.log' | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
Get-Content -LiteralPath $log -Encoding UTF8 | ForEach-Object {
  if ($_ -cmatch '^WOULD CHANGE (.*)') { $note = $Matches[1] }
  elseif ($_ -cmatch '^    \+ created: (.*)') { "$($Matches[1])  $note" }
} | Sort-Object
```

Do they look like when you made the notes? Many notes on the same day usually means that copying or syncing the vault once reset its files' dates. Then the real dates can't be worked out from the files. Either accept the ones listed, or put `created: 2025-01-31`, with the right date, in the properties of the notes you care about. Do that before the real run, or correct them after it.

Last, look through a few `WOULD CHANGE` notes that you know well. `-` is a line that goes and `+` is one that comes. Only the Almanac's own headings, lists, classes and dates should be there, never your writing.

## 4. Move the notes

```powershell
powershell -ExecutionPolicy Bypass -File $move -Vault $vault -Apply -BackupFolder $backups
```

It backs up the whole vault first, and stops if it can't. The backup is made before step 5, so it holds the old vault files as well as the old notes. **Write down the path after `Backup:`**, in case you want to go back.

- `RESULT: WORKED`: carry on. The log is like the dry run's, but says what was done.
- `RESULT: DIDN'T FULLY WORK`: look at the `FAILED` lines, sort out the cause, and run it again. It only does what's left.
- `Stopping:`: nothing was changed, and it says why. If it made a backup folder, that isn't complete, so delete it. Then sort out the cause and run it again.
- No `RESULT` and no `Stopping:`: it was interrupted. If there's no `Backup:` line either, no note had changed yet and the backup folder isn't complete, so delete it. Run it again.
- `RESULT: NOTHING CHANGED` or `NOTHING TO DO`: no note moved, **so no backup was made**. That's fine if an earlier run already moved them and you have its backup.

**Only go on to step 5 with the path of a complete backup**, from a run that had a `Backup:` line. If you ran it more than once, keep the first of those, as later ones have some notes already moved. If it still won't work, see [Going back](#going-back).

## 5. Update the vault's files

A second script does this. It copies in the new lists, pages, templates and styling, then deletes the old templates, the layouts, the Dormant page and its bookmark. Dry run first:

```powershell
powershell -ExecutionPolicy Bypass -File $update -Vault $vault
```

It lists every file it would add, replace or delete. If you've changed any of the Almanac's own files, your changes are replaced, but they're in the backup. Files of your own should never be on the list, and nor should your settings. If it says `RESULT: READY`, do it:

```powershell
powershell -ExecutionPolicy Bypass -File $update -Vault $vault -Apply
```

- `RESULT: WORKED`: carry on.
- `RESULT: DIDN'T FULLY WORK`, or no `RESULT`: sort out any `FAILED` lines, and run it again. It only does what's left.
- `CHECK`: it couldn't read the bookmarks, so remove Dormant yourself in step 6.
- `Stopping:`: nothing was changed, and it says why. It won't start if Obsidian is open, or if it can't find the backup from step 4.

## 6. Check it

**Before opening Obsidian,** do another dry run:

```powershell
powershell -ExecutionPolicy Bypass -File $move -Vault $vault
```

It should say `NOTHING TO DO`, or `NOTHING CHANGED` with the notes it skipped. Then look for anything that still uses the old lists, classes or Dormant page:

```powershell
Get-ChildItem -LiteralPath $vault -Recurse -Filter *.md | Where-Object { $_.FullName -notlike '*\.trash\*' } |
  Select-String -CaseSensitive -Pattern '\balm-(tree|shoot|leaf)\b', '\.base#(Named here|On this Shoot|On this Tree|Related Trees)\b', '\[\[(Views/)?Dormant[\]|#]' |
  ForEach-Object { "$($_.Path.Substring($vault.Length + 1))`t$($_.Line)" }
```

Nothing is best. It can still list skipped notes, old lines inside a code block, and pages of your own that used an old list or linked to the Dormant page. Those are for you to change by hand.

**Then open the vault in Obsidian.** For the copy, that's **Open folder as vault** and `C:\almanac-move\trial`. Don't turn on syncing for the copy.

1. Look at **Bookmarks**. Dormant should be gone.
2. Choose the template for new notes: **Settings → Files and links → Default template for new notes → `Templates/Almanac/Seed`**.
3. Open a Tree, a Shoot, a Leaf, a Reference and a Seed that you know. Each has a header, **Description** and one **Related** list, and your writing is all there.
4. Open `Home`, `Trees`, `Shoots`, `Leaves` and `Shed`. No page links to Dormant. On `Shed`, **Odd notes** shouldn't say "Seed template not applied" for anything but a skipped note, and the **Seeds** should have the dates you expect.
5. Press Ctrl+N. The new note should open with the header, Description and Related. Delete it.

If anything looks wrong on the copy, stop there. The real vault hasn't been touched.

## 7. Do it for real

When you're happy with the copy, let syncing finish, close Obsidian on every device, and pause syncing as in step 1. Then point the commands at the real vault:

```powershell
$vault = $real
```

**Do steps 3 to 6 again, all of them.** Check the `created` dates again too, as these are the ones you'll keep, and the real files' dates may not match the copy's.

Then, still on this computer, turn syncing back on and let it finish. Open the vault on your other devices one at a time. On each, check that the default template is set, that Dormant isn't in the bookmarks, and that the icons and styling look right. If your syncing leaves out the vault's settings, copy the new `.obsidian\snippets` files over and set the template there by hand.

Keep the backup until you've used the vault for a while. Once every vault is done, delete `C:\almanac-move`, and remove the copy from Obsidian's list of vaults. Both hold all your notes.

## Going back

This puts back every note and vault file as it was. **Anything you've written since in a note that was there before is lost,** so copy that out first. Notes made since stay, but in the new layout. A note you've renamed, moved or deleted since comes back under its old name as well, so delete the one you don't want.

Close Obsidian on every device, with syncing finished. Check that `$vault` is the vault you mean, and put the path of its backup, the one you wrote down in step 4, in the first line. If you've lost it, look in `.almanac\logs` in the vault. You want the `Backup:` line in the first log of this move that isn't a dry run. Don't pick a folder in `C:\almanac-move\backups` by its date alone, as it may not be complete.

```powershell
$backup = 'C:\path\to\backup'
robocopy $backup $vault /E /COPY:DAT /DCOPY:DAT /R:1 /W:1 /NFL /NDL /NP
```

If there's 0 under **FAILED**, delete the new templates, which the old vault didn't have:

```powershell
Remove-Item -LiteralPath "$vault\Templates\Almanac" -Recurse
```

The old bookmarks and settings come back with the backup. On other devices, clear the default template if it's still set.
