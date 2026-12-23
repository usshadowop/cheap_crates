# Notes for Claude sessions

## First: read the shared notes, and work on the latest code

1. **Start at `ADDON-MAP.md` in `usshadowop/wow_addon_notes`** (S26): one page on what each of the owner's addons
   does, which owns a feature, where two depend on each other, and what to read for the job. Then read
   `WOW-ADDON-QUICKSTART.md` there **by section, as the map's section 5 says**, not whole (whole only for a new
   addon), and `research/AUCTION-HOUSE-SPEED.md` before touching anything that searches or buys at the auction
   house. That repository is attached to this project; if it is not, ask the owner to add it in Project
   settings > Resources.
2. **Commit general findings back to `wow_addon_notes`** in the same chat that learned them, with a confidence tag
   ([doc] / [source] / [game] / [sim] / [unverified]) and the client build. What is true for any addon goes there;
   what is particular to CheapCrates stays here. That repository's `CLAUDE.md` says how changes land.
3. Before you read code, run tests or build the zip: `git fetch origin main`, then fast-forward or rebase onto
   `origin/main`, and check that `git log -1 --oneline` and the `## Version:` in `CheapCrates/CheapCrates.toc`
   match the newest `main`. Do it again before each of those steps: other chats move `main` while you work. When
   you tell the owner what you looked at, name the version.

4. **Check the standards list.** `STANDARDS.md` in `wow_addon_notes` numbers every rule the owner has set. This
   repository has read it up to the marker below. If the list has newer entries, tell the owner what they are in
   one line each and ask which to adopt here; change nothing for them until the owner says so. Then move the
   marker (a documentation-only commit).

   **Notes read up to: S24 (2026-12-18).** S23 (red X on the minimap button while paused) was
   listed but not adopted yet; ask the owner before adding it.

`docs/CODE-OVERVIEW.md` maps the code (files, saved data, main flows). `docs/HANDOFF.md` is where the last chat
left off. A chat that ends a stretch of work brings it up to date.

## Owner's standing rules

- **Ask before working on another addon.** Each project has one main addon. When the owner asks about a different
  addon (a screenshot or question about it, a handoff from another project), ask first whether that addon is meant
  for this project before reading its code, attaching its repository or changing anything: the message may have
  been posted in the wrong project.
- **This game is World of Warcraft: Forever, not WoW Classic.** (Interface 16001, the `_forever_` folder, the
  modern `C_AuctionHouse` API.) Its items are vanilla-era, but it is not Classic, Classic Era, Season of Discovery
  or any other Classic flavour. Do not search for, read, cite or reason from Classic documentation, Classic forum
  posts, Classic addon guides or TradeSkillMaster's Classic data, and never present them as how this game works.
  Go by `wow_addon_notes`, this repo's code and docs, the `forever` branch of `Gethe/wow-ui-source`, and what the
  owner reports from the game. When outside material is the only source, name it as general and unchecked for
  Forever.
- **Never use the whisper / "pst" sound (`SOUNDKIT.TELL_MESSAGE`) for any feature of the addon.** It makes the
  owner think a whisper came in. Use another sound (a coin, the alarm clock, the raid warning). The tests fail if
  any addon file plays it.
- **Options in two places:** a cog button (the yellow gear, `assets/Gear.tga` in `wow_addon_notes`, copied to
  `media\Gear.tga`) next to the X on the main window opens the addon's settings window, and the same settings have a
  page under Options > AddOns. The two match exactly (same options, order and sections) and every option has a "?"
  help icon with a hover tooltip. See `research/OPTIONS-MENUS.md` in `wow_addon_notes`.
- **A minimap button with an option to show or hide it:** a "Show minimap button" checkbox (on by default) in both
  options places; turning it off hides the button at once and is saved.
- **Every window can always be dragged and minimized:** drag by the title bar, a minimize button that collapses
  it to the title bar; position and minimized state saved; never optional.
- **A Minimize all button on the main window**, beside its own minimize button: every open window down to its
  title bar in one click (all stay open); + expands them all once everything open is down. Also
  `/crates windows minimize | expand`. Quick start §11, "Minimize all".
- **A Pause switch**, the first option in the settings and `/crates pause`: the whole addon off (no events, ticks,
  keys, hooks or windows) without the AddOns list and without a /reload; the settings stay within reach. See
  `research/OFF-SWITCH.md` and `templates/Pause.lua` in `wow_addon_notes`; the tests check every handler is guarded.
- **Escape closes the addon:** every window, the main one too, is in `UISpecialFrames`, so one Escape closes them all
  (and the addon sleeps, below). A window holding a secure button gets a stand-in frame there. Quick start §11, "Escape".
- **Asleep with every window closed:** with no window of the addon open (collapsed counts as open; the settings
  window does not), nothing goes to the auction house, no key or wheel of the addon's acts, and nothing is printed
  on its own (slash commands, option changes and mail taken still answer). See `research/OFF-SWITCH.md`, "Asleep".
- **Save layout and a Default layout** when the addon has more than one window: layouts by name, and a default per
  context (the auction house for an auction house addon) that opens and places the windows by itself when that
  place opens. See `research/WINDOW-LAYOUTS.md`.
- **Show the version in the settings window only**, at its top, not on the main window. Read it from the `.toc`
  with `C_AddOns.GetAddOnMetadata` so it always matches the build.
- **This GitHub repository is the source of truth.** Work here, push to `main`, then deploy (copy) `CheapCrates/`
  to `G:\My Drive\Wow Add Ons\CheapCrates` (the PC's AddOns folder points there). Never edit the live folder and
  back-port.
- **Commit locally, push rarely (S24).** Every change is committed on this chat's `claude/...` branch as it is
  made, with its version and changelog entry, and the tests run before each commit. Nothing is pushed to GitHub
  until the end of the session (the owner says the work is done, or the chat is wrapping up) or until the owner
  asks for a push (any message with "push" in it is the request). Each push on these repositories costs free GitHub
  Actions minutes, so one push per session is the aim. When you do push, push the branch, fast-forward `main`
  (below), and give the owner the link `https://github.com/usshadowop/cheap_crates/archive/refs/heads/main.zip`. Until
  then, tell the owner what is committed and waiting, and that a push is one word away. **The Drive folder does
  not wait for the push:** after every commit that changes the addon, copy `CheapCrates/` from the local checkout
  into `G:\My Drive\Wow Add Ons\CheapCrates` at once (replace the old one), so the owner can /reload and test
  it. GitHub stays the source of truth (S8); only the order changed: commit, deploy, test, push later.
- **Ask before altering a feature that already exists.** A change that only adds (a new option, window or command) needs
  no word from the owner. A change that would break or alter what the addon already does (how a feature works, how it is opened,
  what a setting means, what a key or wheel does, a default) is shown to the owner first, in a line or two per feature:
  what changes and why, and it is not pushed until he says so. The changelog entry names what was altered.
- **Keep release zips out of the Drive folder.** Cloud chats cannot delete files there, so release and CurseForge
  zips live in the Claude project's files (`/mnt/project-files/`). If old zips are in the Drive folder after a
  deploy, ask the owner to delete them by hand.
- **Save tokens: hand routine work to cheaper models.** Mechanical sub-work (bulk fetching, scraping, data
  extraction, sweeps over many files, simple edits, format conversion) goes to Haiku or Sonnet subagents with a
  clear, narrow brief; the main model keeps planning, design and hard debugging. Run a long browser lookup as one
  script inside the page and check on it rarely, not every few minutes.
- **Cheap Crates is this project's main addon.** Crafting Buddy, Item Sniper and the others have their own
  projects: ask before touching them (the rule above).
- **Every purchase is one press.** The addon never buys on its own: a BUY click, key or wheel tick per item, at the
  estimated price; anything dearer asks first in a pop-up. A wheel tick never approves a higher price.
- **Share the auction house gate.** Every request goes through `ns.ThrottleReady()`; never add a second path that
  sends without it (Item Sniper and other addons use the same gate).

## Keep `main` in sync

Several chats work on this repo at the same time, each on its own `claude/...` branch. `main` is the shared line
every chat starts from, so it must always hold every finished commit. The owner has approved fast-forwarding
`main` this way.

Before starting work: `git fetch origin main`, base your branch on `origin/main` (rebase if behind), read
`docs/CODE-OVERVIEW.md`.

While working: commit on your branch, run the tests, do not push (S24, above). A session may hold several
commits before anything leaves the machine.

When it is time to push (end of the session, or the owner asks): `git fetch origin main`; if `origin/main` moved,
`git rebase origin/main`, run the tests again; push your branch (`--force-with-lease` is fine on your own branch);
then fast-forward `main`: `git push origin HEAD:main`. Never force-push `main` and never merge over someone else's
commits. If the push to `main` is rejected, start again from the fetch. Before the session ends, make sure every
commit has reached `main`: a commit that is only in the container is lost when the container is.

## Versions and changelog

The owner rolls back by version number, so every change to the addon gets one.

A commit that changes anything under `CheapCrates/`:

1. Raises `## Version:` in `CheapCrates/CheapCrates.toc` (`MAJOR.MINOR.PATCH`): PATCH for a fix that adds
   nothing, MINOR for a new feature, option or changed behaviour, MAJOR only when saved settings stop working
   with older builds.
2. Adds an entry for that version to `CHANGELOG.md`, above the previous one, written for the owner in plain
   words: what changed, what to watch for, what was not tested in game, whether saved settings changed. Each
   entry has a `Build:` line with the zip link for its commit
   (`https://github.com/usshadowop/cheap_crates/archive/<hash>.zip`); the newest reads `Build: newest on main` with the
   `archive/refs/heads/main.zip` link, and whoever adds the next entry fixes the one below. Tags are not used:
   these sessions may not push them.
3. Starts its commit subject with the version: `v1.2.0: ...`.

If a rebase conflicts in the `.toc` or `CHANGELOG.md`, another chat took the number: keep its entry, give yours
the next one. A change that adds or removes a file or a saved table, or changes a main flow, updates
`docs/CODE-OVERVIEW.md` in the same commit. Commits that touch only tests or documentation keep the version.

The zip for the owner: `git archive --format=zip -o CheapCrates.zip HEAD CheapCrates CHANGELOG.md`.
Owner's install step: copy the unzipped `CheapCrates` folder into `G:\My Drive\Wow Add Ons` (replace the old one), then /reload.

## Tests

`python3 tests/run.py` runs the headless suite under Lua 5.1 (needs `lua5.1` on PATH or `pip install lupa`),
against the fake client copied from Item Sniper (`tests/wow_stub.lua`; quick start section 15 says how). Run it
before every push. When the game disagrees with the stub, the game wins: fix the stub, and mark facts that only the
stub has shown [sim] in `wow_addon_notes`.
