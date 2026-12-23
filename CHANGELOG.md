# Cheap Crates changelog

Newest first. Each version has a `Build:` link to the zip of that exact commit, so you can go back to any of them.
Install: copy the unzipped `CheapCrates` folder into `G:\My Drive\Wow Add Ons` (replace the old one), then /reload.

## 0.13.0 — Plan goes by Act/Favor

Build: newest on main, https://github.com/usshadowop/cheap_crates/archive/refs/heads/main.zip

Changed (you approved this on 23 Dec):
- **Plan** (Favor needed, `/crates goal`) counts crates and materials you own at their lowest auction house price when it
  picks crates, the same as the Act/Favor column. Before, they were free, so a plan used them up even when selling them and
  buying another crate was cheaper. They are still used where that is the cheapest way, and are still not bought twice.
- The line by Plan shows the gold to spend, then your own items in orange, and the cost per Favor with both.
- Per Favor and Total on the Crates tab, and Buy on a row, work as before.
- Not tested in game. Saved settings unchanged.

## 0.12.0 — Tick crates to sell in Item Sniper

Build: https://github.com/usshadowop/cheap_crates/archive/0ab07b05304514c67efe01a362d5d2a9119b568a.zip

- **Sell tick on My crates**, next to the Fill tick: puts that crate on Item Sniper's sell list at once (the same tick as
  in the Bags tab of its selling window); untick to take it off. Item Sniper prices and posts it by its own rules. It
  covers every crate of that kind in your bags; crates in your bank have to be taken out first.
- A crate is ticked to fill or to sell, not both. **Fill all my crates** leaves out the ones ticked to sell.
- The Sell box shows only when Item Sniper is loaded. Item Sniper itself is not changed.
- Not tested in game. Saved settings unchanged.

## 0.11.0 — Tick the crates to fill

Build: https://github.com/usshadowop/cheap_crates/archive/5d45d2797fcd3b9f9052e7849a895fba6aaf2a57.zip

- **Tick boxes on My crates:** tick the crates you want, then press **Fill ticked (n)** by the tabs: the cheapest bundles for
  all of them go on one shopping list. The line above the list shows what the ticked crates cost to fill. A tick covers
  every crate of that kind you own. With nothing ticked the button is **Fill all my crates**, as before; shift-click
  still takes the ones marked Fill. The ticks are cleared once the list is made.
- Not tested in game. Saved settings unchanged.

## 0.10.1 — My crates says when its prices are old

Build: https://github.com/usshadowop/cheap_crates/archive/2196c4c8e24186846c71a211bbe25bb40aac4d9f.zip

- **Old prices:** when the last scan is over an hour old, My crates says so in orange above the list.
- **Column help:** hover a My crates column header for what it counts. "Fill/Favor" is now **Act/Favor**, as on the Crates
  tab: it includes the sale you give up, not only the fill.
- Not tested in game. Saved settings unchanged.

## 0.10.0 — My crates: fill or sell, Fill all, a Crafting tab, a colour key

Build: https://github.com/usshadowop/cheap_crates/archive/edfda9a20e7bbb11a5a59f3860a62cb0109cb46d.zip

Everything here is new; nothing that was there works differently.

- **My crates** (new tab, also `/crates mine`): every crate in your bags and bank, with **Fill** or **Sell**. It compares
  filling the crate (its cheapest bundle, plus the sale you give up) with selling it and getting the same Favor from the
  cheapest other crate. "Better by" is the difference; hover a row for the sum and the price at which selling wins. What
  you own counts at its lowest listing less the 5% auction house cut.
- **Fill all my crates** (button on that tab, also `/crates fill`): one shopping list with the cheapest bundle for every
  crate you own, your own materials first. Shift-click (or `/crates fill worth`) takes only the crates marked Fill. The
  Fill button on a row does that crate only. Crates above your level are left out. You still open each crate yourself.
- **Crafting** (new tab): when a finished list has bundles to craft, the tab opens with what to make and how many your bags
  allow. **Craft** opens the profession; press again to make them all. The list is saved, so you can go to a forge first.
- **What the colours mean**: a key at the bottom of the window for the tab you are on (orange, white, green, blue, grey). The
  window is 34 pixels taller for it.
- Not tested in game (the fake client only). Watch: whether Craft opens the profession and starts the batch, and whether the
  colour key fits its lines. Saved settings: one new list (`craftJobs`); older builds ignore it.

## 0.9.0 — Close all windows

Build: https://github.com/usshadowop/cheap_crates/archive/e1c1f1cd9bb0e86112033785f1b9b5066939ad82.zip

- **Close all** (your ask of 2026-12-23; shared standard S29): a gold X on the window's title bar, left of the gold
  Minimize all button. One click closes every open Cheap Crates window, this one too, exactly as Escape does, so a
  running scan stops. Also `/crates windows close`.
- Buttons that open a window close it on a second click (shared standard S30): checked, the cog and the minimap button
  already did. Nothing already there was altered.
- Not tested in game (the fake client only). Saved settings unchanged.

## 0.8.0 — the shared add-on standards, on top of 0.7.1

Build: https://github.com/usshadowop/cheap_crates/archive/62428fb5e87f44b94a19b3635f85509b2c2b4a0d.zip

Everything in 0.7.1 (crafting, the Actual columns, the 35-second average scan, the approval pop-up) plus the shared
standards. (An earlier 0.5.0 with these standards was built on 0.4.1 and left out 0.5.0 to 0.7.1 below; this replaces it.)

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
- The settings: Pause; Use bags + bank, Count the bank too, Best fill only, Leave out crates above your level,
  Include crafting; Scroll = BUY; Open with the auction house, Show minimap button.

Changed (you approved these on 18 Dec):
- **With the window closed the addon is asleep:** it sends nothing to the auction house and prints nothing in chat on
  its own. The chat line "Your shopping list has N items left" when you open the auction house is gone (the minimap
  button's tooltip still shows the list). Closing the window (X or Escape) stops a scan, with one line saying so. The
  BUY key does nothing while the window is closed; open the window to buy. Closing the window also closes the price
  pop-up.
- **The version moved** from the main window's title to the top of the settings window (S7).

Saved settings: three new ones (`paused`, `collapsed`, `settingsPos`); older settings carry over unchanged.

Not tested in game yet: the cog's gear art and its spacing beside the X, the Options > AddOns page, the scrolling
settings list, minimize and the gold Minimize all button. Only the test suite has run them.

## 0.5.0 to 0.7.1 (before this changelog started)

Made on another chat's branch and run from your Drive folder; one line each, from the commit list:
- 0.7.1, a commodity is no longer called "none listed" from the empty first answer: https://github.com/usshadowop/cheap_crates/archive/aa3a17c.zip
- 0.7.0, craft bolts and bars from base materials when you have the profession: https://github.com/usshadowop/cheap_crates/archive/99a2032.zip
- 0.6.4, the crate tooltip shows the Favor between Actual cost and Actual per Favor: https://github.com/usshadowop/cheap_crates/archive/1703583.zip
- 0.6.3, the stack check is gone: bundles use the quantity the crate asks for: https://github.com/usshadowop/cheap_crates/archive/85876eb.zip
- 0.6.2, the version in the window title: https://github.com/usshadowop/cheap_crates/archive/faa593c.zip
- 0.6.1, Skip oversize bundles tick box: https://github.com/usshadowop/cheap_crates/archive/987bec7.zip
- 0.6.0, 35-second average scan; approval pop-up on any price above the estimate: https://github.com/usshadowop/cheap_crates/archive/f29d786.zip
- 0.5.2, why the Scan button is grey: https://github.com/usshadowop/cheap_crates/archive/88c9939.zip
- 0.5.1, Act/Favor column: https://github.com/usshadowop/cheap_crates/archive/00baf3e.zip
- 0.5.0, Actual cost column: https://github.com/usshadowop/cheap_crates/archive/9059c60.zip

## 0.4.1 and earlier

Before this changelog started. See the commit list:
- 0.4.1, "Use bags + bank" wording everywhere: https://github.com/usshadowop/cheap_crates/archive/a487693.zip
