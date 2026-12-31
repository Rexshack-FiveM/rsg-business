# rsg-business

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Player owned businesses: the bar Tequi-la-la and the club Vanilla Unicorn, both with the interior of the base game. An owner keeps the place stocked, earns into a safe, hires staff, buys upgrades and protects the place.

1. Go to the bar with the **for sale** icon on the map and talk to the **bartender** behind the counter (hold Left Alt and aim, with rsg-target). The price is paid from the bank account.
2. While the bar has stock it sells one unit every 10 minutes and the money goes into the **safe**, also while the owner is offline. It stops when the stock is empty or the safe is full.
3. **Collect free supplies**: drive to the marked van and bring it back. Damage to the van costs part of the load. Or order supplies, paid from the safe.
4. **Take money out** of the safe at the bar. Only the owner can.
5. **Hire** up to 5 workers or managers, and set what they are paid for each supply run.
6. **Upgrade** storage, equipment, bar staff and security.
7. Now and then a **thief** goes after the takings or a **gang** after the stock, only while the team is online. Get there in time and nothing is lost.

| Bar | Price | One unit sells for |
|---|---|---|
| Tequi-la-la | $175,000 | $57 |
| Vanilla Unicorn | $300,000 | $95 |

A character can own one business (`Config.MaxPerPlayer`).

Prices are before the multipliers and tax of rsg-economy.

## Install
1. Requires rsg-core and oxmysql. rsg-core 2.11.6 adds the Discord channel. rsg-target, rsg-economy, rsg-reputation (1.2.1 adds the text), rsg-fuel and rsg-anticheat are used when they run. Add `ensure rsg-business` to server.cfg after them.
2. The tables are created on the first start. For a manual import use `sql/rsg-business.sql`.

Settings: `shared/config.lua` (trading, upgrades, supply runs, trouble) and `shared/locations.lua` (bars, prices, places). Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

Commands: `/barcancel` drops your supply run. Staff: `/businessrelease <business>` puts a business up for sale again, `/businesstrouble <business> <robbery|attack>` starts trouble for a test.

See DOCS.md for details.

## 1.4.0: the Vanilla Unicorn
A club with the same stock, staff, upgrades, supply runs and safe as the bar, and more:
- **Stage**: one dancer is always on stage. The owner or a manager can book a **stage show**: $250 from the safe for 60 minutes, with a dancer at all three poles and more customers. Every sale in that time raises the popularity by 3, and the customers tip another 25% into the safe. The dancers wear everyday and sports clothes.
- **Bar**: anybody can buy a drink ($15) from the barmaid and drink it with her. From the second drink on you walk unsteadily; after four she stops serving until some have worn off.
- **Tips from players**: throw $10 or $100 at the front of the stage. Drinks and tips go into the owner's safe.
- **Bouncers**: one greets you at the door, one is inside. Stay on the stage or keep a weapon out after the warning and you are put out. Owner, staff and police may.

There are no private dances. Settings: `Config.Show`, `Config.Club`, `Config.Drinks`, `Config.Tip`, and `club` in `shared/locations.lua`. No database change.

## 1.3.0: a live band
The owner or a manager can book a live band at the panel: $150 from the safe for 60 minutes. A singer, a guitarist, a bassist and a drummer play on the stage, and every sale in that time raises the popularity by 3 instead of lowering it. They play along to the radio (Channel X), as the game has no recording of a band for this club. Settings: `Config.Band`, and `stage` in `shared/locations.lua`. The column `band_until` is added to `rsg_business` on start.

## 1.2.0: Tequi-la-la only
The bartender stands inside, behind the bar. Pitchers, Hookies and The Hen House were removed because the base game has no interior for them. Anyone who owned one gets the price paid and the money in the safe back in the bank at the next login (`Config.RefundRemoved`); upgrades are not refunded.

## 1.1.0: an NPC at every bar
The panel is opened by targeting a bartender instead of the for sale sign. Place and model: `npc` and `ped` in `shared/locations.lua`; `Config.Npc` turns the NPCs off.

## Discord log
Uses the shared webhook system of rsg-core, channel `business`. Set `set rsg_webhook_business "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: bought, sold and released (`Config.LogOwner`), money taken out (`Config.LogMoney`, alert level from `Config.LogAlert`), upgrades, staff, orders, band and show bookings (`Config.LogManage`), drinks and tips of $100 or more (`Config.LogGuests`, `Config.LogGuestsMin`), supply runs (`Config.LogRuns`), robberies and attacks (`Config.LogTrouble`).

## Reputation
A supply run gives 3 points, 1 extra for a careful drive, and stopping a robbery or attack gives 2. The points go to the business track of rsg-reputation. Change it with `Config.Reputation`.

## 1.5.0: import and export company
Owners and managers can order stock from the player owned import and export company (rsg-importexport) with their phone, paid from the safe of the business. New server exports for that resource only: `SupplyInfo`, `SupplyPay`, `SupplyBack` and `SupplyArrive`. What is paid counts as `business:bar` in the ledger, like money taken out of the safe.

## 1.5.1: fixes
The money of a sale or a refund is no longer lost when the owner leaves the server at that moment. Needs rsg-core 2.24.0.

## 1.6.0: the owner on the map
The icon on the map shows who owns the business: Tequi-la-la (Mia Jones). It changes for everybody online as soon as it is bought, sold or taken back. `Config.BlipOwner` sets how it is written; `false` leaves the owner out.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
