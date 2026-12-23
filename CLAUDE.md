# Notes for Claude sessions

**The rules shared by every addon repository are kept once, in `CLAUDE.md` of `usshadowop/wow_addon_notes`, section
"Rules for every addon repository" (S27):** latest code first, start at `ADDON-MAP.md` and read by need (S26), Forever
is not Classic, never the whisper sound, the Pause switch, ask before altering a feature (S22), commit locally and
push rarely with a Drive copy after each addon commit (S24), versions and changelog, tests. They apply here in full.
If that file is not in the chat, read that section first. This file holds only what is particular to Cheap Crates.

Names for those rules: `<Addon>` is `CheapCrates` (`CheapCrates/CheapCrates.toc`), `<repo>` is `cheap_crates`, the slash command is
`/crates`, the Drive folder is `G:\My Drive\Wow Add Ons\CheapCrates`.

**Notes read up to: S30 (2026-12-23).** S29 (Close all) and S30 (a second click closes) are built (0.9.0). S25 (the log window) is not built; ask the owner before adding it. S23 (red X on the minimap button while paused) was
listed but not adopted yet; ask the owner before adding it.

## Particular to this repository

- **Every purchase is one press.** The addon never buys on its own: a BUY click, key or wheel tick per item, at the
  estimated price; anything dearer asks first in a pop-up. A wheel tick never approves a higher price.
- **Share the auction house gate.** Every request goes through `ns.ThrottleReady()`; never add a second path that
  sends without it.
- **Interface standards this addon has and must keep** (`STANDARDS.md` in `wow_addon_notes` has each in a line and
  names the file to read):
  - S5: options in two places, the cog (the yellow gear, `media\Gear.tga`) next to the X and a matching page under
    Options > AddOns, same options, order and sections, a "?" help icon with a hover tooltip on every option.
  - S7: the version in the settings window only, at its top, from the `.toc` with `C_AddOns.GetAddOnMetadata`.
  - S9: a minimap button with a "Show minimap button" checkbox (on by default) in both options places.
  - S11: every window can always be dragged by its title bar and minimized to it; place and state saved.
  - S16: a Minimize all button on the main window; also `/crates windows minimize | expand`.
  - S14: Save layout and a Default layout per place (the auction house) when there is more than one window.
  - S20: asleep with every window closed (collapsed counts as open; the settings window does not): nothing goes to
    the auction house, no key or wheel acts, nothing is printed on its own.
  - S21: Escape closes every window (`UISpecialFrames`; a stand-in frame for a window holding a secure button).
- **Keep release zips out of the Drive folder.** Cloud chats cannot delete files there, so release and CurseForge
  zips live in the project's files (`/mnt/project-files/`). If old zips are in the Drive folder after a deploy, ask
  the owner to delete them by hand.
- `docs/CODE-OVERVIEW.md` maps the code; `docs/HANDOFF.md` is where the last chat left off.
