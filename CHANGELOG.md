# Cheap Crates changelog

Newest first. Each version has a `Build:` link to the zip of that exact commit, so you can go back to any of them.
Install: copy the unzipped `CheapCrates` folder into `G:\My Drive\Wow Add Ons` (replace the old one), then /reload.

## 0.5.0 — the shared add-on standards

Build: newest on main, https://github.com/usshadowop/cheap_crates/archive/refs/heads/main.zip

New:
- **Settings in two places that match:** a yellow cog next to the X opens a settings window, and the same settings are
  under Game Menu > Options > AddOns > Cheap Crates. Every option has a `?` to hover for help. The settings window
  shows the version at its top. `/crates settings` opens it too.
- **Pause Cheap Crates**, the first setting (also `/crates pause`): the whole addon off until you untick it, without
  a /reload. While paused the minimap button and `/crates` open the settings. It stays paused over a /reload and says
  so at login.
- **Minimize:** a `-` button by the cog folds the window to its title bar, and a gold one beside it folds (or expands)
  every open Cheap Crates window at once. Also `/crates windows minimize | expand`. The settings window can be
  dragged and minimized too. Folded or not is remembered.
- The windows are now fully opaque (no rows showing through) and come to the front when clicked.
- `/crates version`.

Changed (you approved these on 18 Dec):
- **With the window closed the addon is asleep:** it sends nothing to the auction house and prints nothing in chat on
  its own. The chat line "Your shopping list has N items left" when you open the auction house is gone (the minimap
  button's tooltip still shows the list). Closing the window (X or Escape) stops a scan, with one line saying so. The
  BUY key does nothing while the window is closed; open the window to buy.

Saved settings: three new ones (`paused`, `collapsed`, `settingsPos`); older settings carry over unchanged.

Not tested in game yet: the cog's gear art and its spacing beside the X, the Options > AddOns page, the scrolling
settings list, minimize and the gold Minimize all button. Only the test suite has run them.

## 0.4.1 and earlier

Before this changelog started. See the commit list:
- 0.4.1, "Use bags + bank" wording everywhere: https://github.com/usshadowop/cheap_crates/archive/a487693.zip
