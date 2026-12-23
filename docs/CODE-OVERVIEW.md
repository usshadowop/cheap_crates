# Cheap Crates: code overview

The `.toc` loads these in order; each file gets `(addonName, ns)`.

| File | What it holds |
|---|---|
| `Data.lua` | Every Waylaid Crate (30) and its fill bundles (96), item names, Favor per tier. |
| `Core.lua` | Saved-setting defaults (`ns.DEFAULTS`), `ns.Print` / `ns.Say` / `ns.Ask` and `ns.Awake` (asleep with the window closed, S20), price ladders, combos, the Favor planner, bag and bank counts. |
| `Owned.lua` | My crates tab: `ns.OwnedCrates` (fill or sell each crate you own, on one shared set of ladders) and `ns.OwnedFillUnits` for Fill all. `ns.SetSell` / `ns.OnSellList`: the Sell tick, on Item Sniper's sell list. |
| `Pause.lua` | The Pause switch: `ns.paused`, `ns.PAUSE_OK`, `ns.SetPaused`, `/crates pause`. |
| `Scan.lua` | The 35-second average scan (lowest prices, outliers dropped) and full scans; `ns.ScanPump` sends nothing while asleep. |
| `Buy.lua` | The shopping list, BUY presses (button, key, wheel, the price pop-up), price checks, commodity quotes, `ns.BuyPump`. |
| `Craft.lua` | Crafting tab: the saved list of crafts (`craftJobs`), `ns.CraftPress` (opens the profession, `CraftRecipe`), counting casts. |
| `UI.lua` | Window helpers (`ns.Solidify`, `ns.AddMinimize`, `ns.MinimizeAll`, `ns.CloseAll`) and the main window `CheapCratesFrame`: tabs, rows, Plan, BUY bar, the colour key (`LEGEND`, per tab), the cog, wheel binding. |
| `Settings.lua` | One `OPTIONS` list built into both the settings window `CheapCratesSettings` and the Options > AddOns canvas page; `ns.Version()`. |
| `Minimap.lua` | The minimap button. |
| `Main.lua` | Saved variables at `ADDON_LOADED`, the event dispatcher (pause-guarded), the per-frame driver, Buy/Plan entry points, slash commands. |
| `Bindings.xml` | BUY and open/close key bindings. |

Saved variables: `CheapCratesDB` (account-wide). Tables: `book` (prices per item), `history`, `favor` overrides,
`craftJobs` (what is left to craft), `minimap`, `collapsed` (window key -> folded). Plain values: the tick boxes (`useCrafting` and `craftProf` for crafting), `paused`, `pos`, `settingsPos`.

Main flows:
- **Scan:** Scan button -> `ns.StartScan` -> `ns.ScanPump` each frame (only while the window is open) -> results into `book`.
- **Buy / Plan:** a row's Buy or Plan -> shopping list (`S.queue`) -> `ns.BuyPump` checks each item's price -> a BUY
  press buys one item.
- **Fill all my crates:** `ns.FillOwned` -> exact prices read (`ns.StartRefine`), bundles chosen again -> shopping list.
- **Crafting:** a finished list -> `ns.AddCraftJobs` -> Crafting tab -> Craft press -> `UNIT_SPELLCAST_SUCCEEDED` counts down.
- **Asleep:** the window closed (X, Escape, Pause) -> pumps stop, the scan stops, the wheel is released, `ns.Print` is quiet
  unless the player asked (slash command or option).

Tests: `tests/run_tests.lua` against `tests/wow_stub.lua` (`python3 tests/run.py`).
