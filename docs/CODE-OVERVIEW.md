# Cheap Crates: code overview

The `.toc` loads these in order; each file gets `(addonName, ns)`.

| File | What it holds |
|---|---|
| `Data.lua` | Every Waylaid Crate (30) and its fill bundles (96), item names, Favor per tier. |
| `Core.lua` | Saved-setting defaults (`ns.DEFAULTS`), `ns.Print` / `ns.Say` / `ns.Ask` and `ns.Awake` (asleep with the window closed, S20), price ladders, combos, the Favor planner, bag and bank counts. |
| `Pause.lua` | The Pause switch: `ns.paused`, `ns.PAUSE_OK`, `ns.SetPaused`, `/crates pause`. |
| `Scan.lua` | The 35-second average scan (lowest prices, outliers dropped) and full scans; `ns.ScanPump` sends nothing while asleep. |
| `Buy.lua` | The shopping list, BUY presses (button, key, wheel, the price pop-up), price checks, commodity quotes, `ns.BuyPump`. |
| `UI.lua` | Window helpers (`ns.Solidify`, `ns.AddMinimize`, `ns.MinimizeAll`, `ns.CloseAll`) and the main window `CheapCratesFrame`: tabs, rows, Plan, BUY bar, the cog, wheel binding. |
| `Settings.lua` | One `OPTIONS` list built into both the settings window `CheapCratesSettings` and the Options > AddOns canvas page; `ns.Version()`. |
| `Minimap.lua` | The minimap button. |
| `Main.lua` | Saved variables at `ADDON_LOADED`, the event dispatcher (pause-guarded), the per-frame driver, Buy/Plan entry points, slash commands. |
| `Bindings.xml` | BUY and open/close key bindings. |

Saved variables: `CheapCratesDB` (account-wide). Tables: `book` (prices per item), `history`, `favor` overrides,
`minimap`, `collapsed` (window key -> folded). Plain values: the tick boxes (`useCrafting` and `craftProf` for crafting), `paused`, `pos`, `settingsPos`.

Main flows:
- **Scan:** Scan button -> `ns.StartScan` -> `ns.ScanPump` each frame (only while the window is open) -> results into `book`.
- **Buy / Plan:** a row's Buy or Plan -> shopping list (`S.queue`) -> `ns.BuyPump` checks each item's price -> a BUY
  press buys one item.
- **Asleep:** the window closed (X, Escape, Pause) -> pumps stop, the scan stops, the wheel is released, `ns.Print` is quiet
  unless the player asked (slash command or option).

Tests: `tests/run_tests.lua` against `tests/wow_stub.lua` (`python3 tests/run.py`).
