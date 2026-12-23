# Cheap Crates (World of Warcraft: Forever)

Finds the cheapest way to earn **Merchant's Favor** from Waylaid Crates, and buys it for you.

- Knows every Waylaid Crate in the game (30 of them) and every bundle that fills each one
  (96 bundles in all).
- **Scan** prices every crate and every fill material on the auction house. It takes about 35
  seconds: it samples every item's lowest price 8 times, leaves out outlier samples and averages
  the rest, so one odd moment on the auction house does not set a price.
- Lists every crate + bundle combination with its total cost and **cost per Merchant's
  Favor**, since crates pay different amounts of Favor (5 to 40).
- **Use bags + bank** tick box: crates and materials you already own, in your bags or your
  bank, are used first and cost nothing. A stack of Silverleaf in your bank takes the
  Silverleaf off the bill, and the shopping list tells you to take it out.
- **Actual** and **Act/Favor** columns: what each crate + bundle really costs, in total and per
  Favor, when what you own is priced at its lowest auction house price instead of free. A stack
  of Silverleaf in your bank makes a row super cheap per Favor, but if it would sell for 5 gold,
  using it costs you 5 gold. These show that lost revenue, so you can tell when to sell instead
  of use.
- **Crafting**: if you have Tailoring or Mining, a bundle of bolts or bars is also priced as
  crafted from base materials (Bolt of Linen Cloth from Linen Cloth, Bronze Bar from Copper and
  Tin Ore, ...), whenever that is cheaper than buying it finished, and counting the materials
  you own. Such a bundle is marked **(craft)** in orange in the Fill column. Buy then puts the
  materials on the shopping list and tells you what to craft.
- Every crate name on the Crates tab shows how many of it your materials in bags + bank can
  fill, e.g. **Expert Textiles (3)**.
- **Bags & bank** tab: how many crates you can fill with what you own, how many right now from
  your bags, and a Buy button for whatever is missing to pair them up.
- **Buy** on any row puts that crate and its bundle on a shopping list.
- **Favor needed**: type how much Favor you need, press **Plan**, and it works out the
  cheapest mix of crates and bundles that adds up to at least that much. The total cost is
  shown and every item goes on the shopping list.
- Buy the list one item per **BUY** press. That can be the button, a key binding, or a
  **scroll wheel tick**, so scrolling buys everything at the planned price. If a price is
  above the estimate, a pop-up asks you to approve it first.

Targets the live Forever client (interface `16001`, patch 1.60.1) and its modern auction house,
where materials sell as commodities. The auction house calls follow the Item Sniper addon,
which was checked against Blizzard's UI source for this build.

## Install

1. Copy the `CheapCrates` folder into
   `World of Warcraft\_forever_\Interface\AddOns\CheapCrates`.
   The folder must be named `CheapCrates`, the same as the `.toc` file.
2. Restart the game or `/reload`.
3. Optional: bind a BUY key under Options > Keybindings > AddOns > "Cheap Crates: BUY next
   item", or type `/crates key F10`.

## Use

Click the crate button on the minimap (the same icon as in the addon list) or type `/crates`.
The window opens next to the auction house when that is open. It does not open by itself
(`/crates autoshow on` if you want it to). Right-click the minimap button to jump straight to
the Bags & bank tab. Drag the button to move it around the minimap. Its tooltip shows your
Merchant's Favor, how many crates your bags and bank can fill, and any shopping list in progress.

1. Press **Scan**. It prices 126 items: the 30 crates plus every fill material. That takes about
   35 seconds (details under "How the scan prices" below); prices appear after the first
   sample and keep settling. Prices marked `~` are estimates: a bundle is priced as its size
   times the average lowest price, but the real price walks up the listings, so it can be
   higher. Shift-click **Scan** (or `/crates scan full`) for a full scan that reads every
   listing of every item (exact prices), about a minute. Scan is grey when the auction house
   is not open or while a shopping list is active; hover it to see which.
2. The **Crates** tab lists every crate + bundle, cheapest per Favor first. The cheapest
   overall is green. Columns: crate price, fill price (for the whole bundle, walking up the
   listings: if the cheapest 15 Silverleaf are 20c and the rest 30c, 20 Silverleaf costs
   15×20c + 5×30c), total, Favor, cost per Favor, Actual and Act/Favor. Click a header to sort. Hover a
   row to see every bundle for that crate, how many are listed, and how many you have in your
   bags and in your bank.
   - **Actual** is Total with what you own priced at the lowest auction house price instead of
     free, since using it means not selling it. If you own 20 Silverleaf and the cheapest
     Silverleaf is 20c, they count as 400c, not 0. What you still have to buy is priced as in
     Total (walking up the listings). It is orange when using your own items gives up sales;
     with nothing of yours involved it matches Total. Hover the row to see what your crate and
     materials would each sell for, the actual cost and the actual cost per Favor. If that gold
     is worth more to you than the Favor, sell instead of using them.
   - **Act/Favor** is Actual divided by the Favor the crate pays: Per Favor with what you own
     priced at its lowest listing instead of free. Sort by it to rank crates by what they really
     cost per Favor.
   - Actual uses the lowest listed price, before the auction house cut. An owned item nobody
     lists counts as 0 (there is no price to give up), and `?` means you own an item that has
     not been scanned yet. Plan, the shopping list and `/crates top` still count what you own
     as free, as does the Total column. Actual follows the **Use bags + bank** tick box and
     `/crates bank`: with nothing counted as owned it equals Total.
   - The number after a crate's name, like **Expert Textiles (3)**, is how many of that crate
     the fill materials in your bags and bank can fill, counting all of its bundles. Your
     crates are not part of that number, so it shows even when you still need to buy the crates.
   - `bags` / `bank` in a price column means you already own it, so it costs nothing (with
     **Use bags + bank** ticked). `/crates bank off` counts your bags only; the tick box then
     reads **Use bag items**.
   - `none` means nothing is listed. `?` means the item has not been scanned yet.
   - Grey crate names are above your level and are left out of plans.
   - Tick **Best fill only** to show one row per crate, with its cheapest bundle.
   - **(craft)** in orange after `bags`, `bank` or a price in the Fill column means you have to
     craft part of that bundle with your profession: `bags (craft)` is crafted from materials
     you already carry, `bank (craft)` needs a trip to the bank first, and `28s (craft)` is
     crafted from materials you would buy. Hover the row to see the crafts, the materials, what
     crafting costs and what buying it finished would cost. The **Include crafting** tick box
     turns it all off. Units of the item you already own are used first, so 15 bolts and
     Linen make a 20-bolt bundle from 10 Linen.
   - Every bundle is used at the quantity the crate asks for, however many stacks that takes
     (40 Linen Cloth is two stacks of 20). There is no stack-size check.
3. To buy one crate and its bundle, press **Buy** on its row.
   To reach a Favor total, type it into **Favor needed** and press **Plan** (or `/crates goal 200`).
4. The **Shopping list** tab shows the crates to fill and the items to buy: crates first,
   then materials, each with its planned price. Press **BUY** once per item, using the button,
   your key, or the **scroll wheel**.
   If the list counts on items in your bank, it shows a **Take from your bank** section (and
   says so in chat), since filling a crate needs the items in your bags.
5. The **Bags & bank** tab shows what you can fill with everything you own. The tab reads
   "Bags & bank (3)" when you own 3 crates that each have a full bundle. Per crate it lists
   empty crates, complete bundles (and partial ones like `12/20 Silverleaf`), how many you can
   fill, the Favor that is worth, and what is missing ("+2 crates" or "+1 bundle"). Counts
   marked with a blue `*` include items in your bank. The summary line also says how many you
   can fill right now from your bags alone. **Buy** on a row gets just what is missing: crates
   for spare bundles, or the cheapest bundle for each spare crate. A crate above your level
   does not count.

6. The **My crates** tab lists the crates you already own and says **Fill** or **Sell** for each: filling costs the cheapest
   bundle plus the sale you give up; selling means getting the same Favor from the cheapest other crate. Hover a row for
   the sum. **Fill all my crates** makes one shopping list for all of them (shift-click: only the ones marked Fill). Tick some crates first and
   the button fills just those. **Sell** ticks put a crate on Item Sniper's sell list.
7. The **Crafting** tab lists what to craft after a shopping list that buys base materials. **Craft** opens the
   profession, and a second press makes as many as your bags allow.

The line at the bottom of the window says what the colours on the open tab mean.

### How the scan prices

The auction house takes up to 100 items per request (`SearchForItemKeys`), so all 126 items
cost two requests, about a second. That answer gives each item's lowest price and how many are
listed. The scan repeats it every 5 seconds for 35 seconds: 8 samples, 16 requests, well
inside the server's limit of about 100 requests a minute.

An item's price is the average of its samples, with outliers left out. A sample counts as an
outlier when it is further from the middle (the median) than 3 robust standard deviations
(and at least 5% of the price). So a stray 1c listing that is there for one sample, or a price
that spikes for one sample, is ignored, but a price that really moves and stays moved is
averaged in. A listing that sits there for the whole 35 seconds is a real price and counts.
Prices fill in after each sample, so Stop keeps what the samples so far learned.

The lowest price is for one unit. "Silverleaf: 2c, 500 listed" could be 1 unit at 2c and 499
at 50c, which is a very different price for a bundle of 20, so a bundle is shown with `~`. A
full scan reads every listing instead (one request per item, about a minute). **Buy** and
**Plan** read the exact listings of anything they are about to buy more than one of before
building the list, and each item's price is checked again right before its purchase.

### Crafting

A bundle of a crafted item (a bolt, a bar) can be made from base materials instead of bought,
when you have the profession. The recipes the addon knows are the ones whose materials it
already prices:

| Profession | Crafts |
|---|---|
| Tailoring | Bolt of Linen Cloth (2 Linen Cloth), Woolen (3 Wool), Silk (4 Silk), Mageweave (4), Runecloth (4) |
| Mining (smelting) | Copper, Tin, Silver, Iron, Gold, Mithril, Truesilver and Thorium Bar (1 ore each); Bronze Bar (1 Copper Ore + 1 Tin Ore make 2) |

Not included: cured hides (they need hides and salt), Steel (needs Coal), Dark Iron (needs the
Black Forge) and engineering parts, because their materials are not on the scan list.

How it prices: for each bundle it compares buying it finished (what you own first, then the
auction house) with crafting it (the finished units you own first, then whole crafts from the
base materials, what you own first, then the auction house), and uses the cheaper one. Plan and
Goal do the same for every crate, and count a material shared by two crates (Linen for
Textiles and for bolts) once. The pages the recipes came from do not state how many items a
craft makes, so one is assumed (Bronze Bar: two). If a craft leaves spare items they are not
counted. Smelting needs a forge nearby.

### Buying, and what protects your gold

- **One press = one purchase.** The game only allows auction house purchases from a key press
  or mouse click, so the addon cannot buy on its own. It checks each item's current price
  automatically, then your press buys it. For materials it confirms the server's price quote
  itself, so one press is the whole purchase.
- **At the estimate.** Each item has a budget from the plan. If the price at purchase is even a
  copper above it, nothing is bought and a pop-up shows the new price against the estimate
  (and how much more it is). **Accept** pays the new price; **Cancel** leaves the item waiting,
  and BUY (button reads **Review &lt;new price&gt;**) asks again, or press **Skip**. A lower price
  buys without asking. A scroll wheel tick never approves a higher price, so scrolling cannot
  overpay.
- **Crates first.** If a crate sells out before you buy it, the materials meant for it come off
  the list, so you never pay for materials with no crate to put them in.
- **Sold out.** If someone buys the auction you were about to buy, the addon checks the next
  one, and asks first if it costs more than the estimate. If fewer units are listed than you
  need, it asks first too.
- **Scroll = BUY** (on by default) works only while a shopping list is active at the auction
  house and the Cheap Crates window is open. Closing the window gives the wheel straight back.
  If you open the auction house with a list still waiting, nothing happens until you open the
  window (the minimap button's tooltip shows the list in progress). Wheel ticks over the game world or this window buy the
  next item. Scrolling lists and chat still scroll. The wheel goes back to normal when the list
  is done, the window closes, or the auction house closes.

When the list is done, fill each crate: use the crate with the bundle in your bags. Hand the
sealed crates in for Merchant's Favor. Alliance: Marcy Baker, Azeroth Commerce Authority, Three
Corners (Redridge Mountains). Horde: Dokimi, Durotar Supply and Logistics, west of the
Crossroads (the Barrens). If an item you bought is not in your bags, collect it from the mailbox.

## Settings, Pause and the window

- **Settings** are in two places that match: the yellow cog next to the X on the window (or
  `/crates settings`), and Game Menu > Options > AddOns > Cheap Crates. Every option has a `?`
  you can hover for help. The settings window shows the version you are running at its top.
- **Pause Cheap Crates** is the first setting (also `/crates pause`). It turns the whole addon
  off until you untick it: no scanning, no buying, the BUY key and the scroll wheel do nothing
  and the window does not open. No /reload needed. While paused, the minimap button and
  `/crates` open the settings.
- **Asleep with the window closed.** While the Cheap Crates window is closed, the addon sends
  nothing to the auction house and prints nothing in chat on its own. Closing the window
  (the X or Escape) stops a scan. A minimized window still counts as open.
- **Minimize**: the `-` button by the cog folds a window to its title bar; the gold one beside
  it folds every open Cheap Crates window at once (and expands them all again). Also
  `/crates windows minimize | expand`.
- **Close all**: the gold X left of it closes every Cheap Crates window, as Escape does. Also
  `/crates windows close`.

## How the Favor goal planner works

For each crate it builds a cost curve: the cost of 1, 2, 3... of that crate, each filled with
the cheapest remaining bundle across all of its options. It reads further down the auction
listings as it goes, so the 10th Apprentice Herbs crate costs more than the 1st. A knapsack
over those curves then finds how many of each crate reach the goal for the least gold.

- Favor past the goal is worth nothing. For a 7-Favor goal, one 10-Favor crate beats two
  5-Favor crates when it is cheaper, even though it "wastes" 3 Favor.
- Large goals spread across crate types on their own, as the cheapest listings run out.
- With **Use bags + bank**, what you own counts at its lowest auction house price, as in
  **Act/Favor**: your own materials are used where that is still the cheapest way, and are
  then not bought. The line by Plan shows the gold to spend and the worth of your own items.
- If the goal cannot be reached from what is listed, the plan buys the most Favor available
  and says so.

## Commands

| Command | What it does |
|---|---|
| `/crates` | open or close the window |
| `/crates settings` | open or close the settings window (also the cog) |
| `/crates pause [on\|off]` | pause the whole addon, or resume it |
| `/crates windows minimize\|expand\|close` | fold every open window to its title bar, expand them, or close them |
| `/crates version` | the version you are running |
| `/crates scan` | average the lowest prices of all 126 items over 35 seconds, ignoring outliers |
| `/crates scan full` | read every listing of every item (about a minute; also shift-click Scan) |
| `/crates goal <favor>` | cheapest way to that much Favor, as a shopping list |
| `/crates top [n]` | the n cheapest crates per Favor, in chat |
| `/crates buy` / `skip` / `cancel` | BUY press / skip the current item / drop the list |
| `/crates bags on\|off` | count crates and materials you already own (also a tick box) |
| `/crates bank on\|off` | include your bank in what you own (default on) |
| `/crates wheel on\|off` | scroll wheel presses BUY (also a tick box) |
| `/crates favor <tier> <raw\|crafted> <n>` | set the Favor a crate pays (`/crates favor reset` restores the defaults) |
| `/crates levels on\|off` | leave out crates above your level (default on) |
| `/crates craft` | show which professions crafting uses (also: `on`/`off`, or `<tailoring\|mining> on\|off\|auto` to override what the client reports) |
| `/crates key <KEY>` | bind the BUY key |
| `/crates minimap on\|off` | show or hide the minimap button (`/crates minimap` toggles) |
| `/crates autoshow on\|off` | open the window when the auction house opens (default off) |
| `/crates reset` | put the window back next to the auction house |

## Crate data

All from WoW Forever sources: Method's Forever crate guide (item IDs and bundles), checked by
name on Wowhead's Forever database, plus outof.games, wowforever.gg, ForeverChanges and The
Forever Guides. The data is in `CheapCrates/Data.lua`.

| Tier | Level | Raw goods (Herbs, Ore, Textiles, Curiosities) | Crafted goods (Fabrics, Ingots, Parts) |
|---|---|---|---|
| Apprentice | 10 | 5 Favor | 10 Favor |
| Journeyman | 10 | 10 Favor | 20 Favor |
| Expert | 20 | 15 Favor | 30 Favor |
| Artisan | 35 | 20 Favor (estimated) | 40 Favor (estimated) |

Not confirmed by players yet, so check them in game:

- **Artisan Favor.** No source had reported it yet. The window marks it with `*`. If a sealed
  Artisan crate pays something else, set it with `/crates favor artisan crafted 45` (for
  example), and every price per Favor and every plan uses the new value.
- **Journeyman Textiles.** Listed as 20 Medium Leather. One guide saw the crate take 40.
- **Journeyman Parts.** Every source lists "45 Gold Power Core". That looks odd, but no source
  says otherwise. Override it by hand if your crate asks for a different number.
- **Crates on the auction house.** If crates turn out to stack (sold as commodities), the
  addon handles that too. It reads how the auction house lists each item.

## Development

`tests/` holds a headless harness (adapted from Item Sniper's). It fakes the game client and a
throttled auction house, including commodity quotes and the rule that purchases need a key
press. The tests drive the addon through: scan, prices per Favor, bag counts, buying a single
crate, price rises at the check and at the quote, a sold-out auction, the Favor planner
(including the "one 10-Favor crate beats two 5-Favor crates" case), a crate selling out
mid-list, the scroll wheel, the request gate, the 35-second average and outliers, full scans,
the approval pop-up, bags + bank counts,
the Actual and Act/Favor columns, the minimap button, Pause (including a check that every
handler is guarded), sleeping with the window closed, the settings in both places, minimize,
Escape, no whisper sound, and slash
commands. Run them with Lua 5.1, the
game's Lua version:

```bash
python3 tests/run.py
```

It needs `lua5.1` on PATH or `pip install lupa`.

## Things to verify in game

- **Crafting.** The addon finds your professions with the game's `GetProfessions` and
  `GetProfessionInfo` (and the older skill-line calls), by their English names. That has not
  been tried in the real client. `/crates craft` shows what it found, and
  `/crates craft tailoring on` forces a profession if it is not found. The recipe amounts
  come from the wiki's Classic pages and seemeta's Forever pages; if a craft in game takes
  different amounts, tell me which.

- The pop-up's **Accept** is a mouse click, which is what the game requires to place a
  purchase (the BUY button works the same way), but it has not been tried in the real client.
  If the game refuses a purchase placed from the pop-up, that needs fixing.

- Bank counts come from the game's own item count (bags + bank). If they read 0 for your bank
  on a fresh login, open the bank once.

- Item names come from the client's item cache. The addon asks for all 126 items at login.
- If Item Sniper's scroll = BUY is also on, the two addons share the wheel. Turn one off while
  using the other.
