# rsg-business documentation

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

## Overview
Player owned bars. The server owns every number (stock, safe, prices, popularity); the client only names the business and the action. Bars, signs, supply pickups and attackers follow the game scripts.

## Requirements
rsg-core and oxmysql. Discord channel `business` is in rsg-core 2.11.6. Optional: rsg-target (without it a marker and the E key are used), rsg-economy, rsg-reputation, rsg-fuel, rsg-anticheat.

## The bartender
The bartender stands inside Tequi-la-la, behind the bar. Target them within `Config.Distance` (3 m) to open the panel, for everybody: buyers, owners and staff. Without rsg-target a marker and the E key work at the same spot. The NPC is made by each player's own game within `Config.Npc.Range`, cannot be hurt and is not networked. `Config.Npc = false` leaves only an invisible target spot. The server checks the distance to `npc`, so moving the NPC moves the panel.

## Buying and selling
- Price: `price` in `shared/locations.lua` through rsg-economy's `shop` category (multiplier and sales tax), from the bank.
- One character owns at most `Config.MaxPerPlayer` (1) businesses, and a business has one owner.
- Selling gives back `Config.SellBack` (50%) of the price paid plus the money in the safe. Stock, upgrades, staff and history are gone. Upgrades are not refunded.
- A business taken out of `shared/locations.lua` is refunded to its owner at the next login: the price paid plus the safe, into the bank (`Config.RefundRemoved`). Upgrades are not refunded.
- Deleting a character puts its business up for sale without paying anything.

## Trading
| Rule | Default |
|---|---|
| One unit is sold every | `Trade.Minutes` = 10 |
| Income of a unit | `unit` × 0.6 to 1.2 by popularity, + 15% per equipment level, × rsg-economy's `fare` multiplier |
| Stock when bought / room | 12 / 60, + 30 per storage level |
| Safe | 150 times `unit` |
| Popularity | starts at 50, loses 0.25 per sale (twice that without stock), 30% less per bar staff level |

Trading goes on while the owner is offline, but not while the server is off. Without stock, or with a full safe, nothing is sold.

## Supplies
**Supply run** (free, everybody of the team): a van waits at one of the pickups. A full load is 24 units. Up to 100 body damage (of 1000) nothing is lost; from there it falls to a quarter of the load at 700. One run at a time per business and player, 10 minutes between runs, 45 minutes for a run. It ends when the driver is knocked out, leaves the server, or loses the van. Staff get the pay set by the owner (at most $250) from the safe, if the safe has it. A run raises popularity by 5, or 8 when careful.

**Order** (owner and managers): up to 24 units for 45% of what they sell for, paid from the safe, delivered after 20 minutes.

## Live band
`Config.Band` (set it to `false` for none), for businesses with a `stage` in `shared/locations.lua`.
- Booked by the owner or a manager, paid from the safe: `Price` ($150). It starts at once and plays for `Minutes` (60); the next booking is possible `Cooldown` (60) minutes after it ends. Not during a robbery or attack.
- Every sale while it plays raises the popularity by `Popularity` (3) instead of lowering it. Without stock, or with a full safe, nothing is sold and nothing is gained.
- The band is still on after a restart when its time is not up.
- Every player within `Range` metres sees the band; it is made by their own game, is not networked and cannot be hurt. The microphone stands and guitar of the club are hidden meanwhile.
- `DrumKit`: set it to `false` when two drum kits stand in each other.
- `Radio`: the station that comes from the stage. The band does not follow the song.
- `stage.band`: `act` (`sing`, `guitar`, `drums`), `ped`, `at` and, for a guitar, `prop`. `stage.kit` is the drum kit; the drummer is lined up with it.

## Upgrades
Each has two levels, paid from the bank as a part of the price paid for the bar (rsg-economy `service` category).
| Upgrade | Level 1 / 2 | Effect per level |
|---|---|---|
| Storage | 10% / 20% | 30 more units |
| Equipment | 15% / 30% | 15% more income |
| Bar staff | 8% / 16% | popularity drops 30% slower |
| Security | 8% / 16% | 40% longer between robberies and attacks |

## Roles
| | Owner | Manager | Worker |
|---|---|---|---|
| Supply runs, stock, popularity, history | yes | yes | yes |
| See the safe, order supplies, book the band | yes | yes | no |
| Take money out, upgrades, staff, pay, sell | yes | no | no |

Hiring needs both people at the bar. These roles are not an rsg-core job, so a worker keeps their own job.

## Robberies and attacks
- Every 90 to 210 minutes in which somebody of the team is online (longer with security).
- The team has 10 minutes to get there and 8 minutes to finish it.
- **Robbery** (from $200 in the safe): a thief drives off. Stop them and press E beside them. Lost when the thief gets 450 m away: 25% of the safe.
- **Attack** (from 5 units of stock): five attackers. Lost when the team leaves or time runs out: 30% of the stock.
- Won: popularity + 5. Lost: popularity - 8.
- The safe cannot be emptied and the bar cannot be sold meanwhile.
- The first of the team to arrive has the people made by their game. When that player leaves or is knocked out, it starts again for the next one. If nobody's game can make them, it ends without a loss.
- `Config.Trouble.Enabled = false` turns it all off.

## Money
Ledger reasons: `shop:business` (bought), `service:business_upgrade`, `business:bar` (money from the safe), `job:bar` (pay for a run), `refund:business` (sold back, or a purchase that failed).

## Reputation
Needs rsg-reputation (optional). Track `business`, reason `job_bar`: 3 per supply run, 1 extra when careful, 2 for stopping a robbery or attack. Set `Config.Reputation` to `false` for none.

## Adding a business
Add an entry to `Config.Businesses` in `shared/locations.lua` with `label`, `price`, `unit`, `npc`, `ped`, `sign`, `drop`, `pickups` (numbers from `Config.Pickups`), `gang` and at least five `attack` spots, and `stage` for a live band. Do not rename the key of a business that has an owner. The texts speak of a bar.

## Commands
| Command | Who | What |
|---|---|---|
| `/barcancel` | player | Drops the current supply run (`Config.CancelCommand`) |
| `/businessrelease <business>` | `rsg.admin` or console | For sale again, without paying the owner. Without a name it lists the owned ones |
| `/businesstrouble <business> <robbery\|attack>` | `rsg.admin` or console | Starts trouble for a test |

Business name: `tequilala`.

## Exports
Server: `GetOwner(business)` returns the citizen id or nil. `GetRole(src, business)` returns `owner`, `manager`, `worker` or nil.

## Database
`rsg_business` (one row per owned business), `rsg_business_staff`, `rsg_business_log` (history, kept `Config.LogKeepDays` days). Created on start; `sql/rsg-business.sql` is the manual import.

## Security
Every action checks the role, the distance to the bar, that the player is alive, and a cooldown. Prices and amounts are worked out on the server. The van is made by the server, which checks its driver, place, damage and travel time; a delivery that is too fast is refused and reported to rsg-anticheat. Robberies and attacks can only cost something, never pay out, so a changed client gains nothing from them.

## Notes
- Check in game: that the front door of Tequi-la-la is open (nothing in this resource locks or unlocks it), where the bartender stands, the band (places, drum kit, guitars, music), the sign, the five van pickups, the unloading spots, how the thief drives and where the attackers appear.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `business`. Set `set rsg_webhook_business "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `bought`, `sold`, `released` (`Config.LogOwner`), `withdraw` (`LogMoney`, `LogAlert`), `order`, `band`, `upgrade`, `hire`, `fire` (`LogManage`), `run` (`LogRuns`), `trouble` (`LogTrouble`). Use `/webhooktest business` to check it.

## 1.3.1: fixes

- Unused code removed.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
