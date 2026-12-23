# rsg-streetdealer documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
Dealers who buy drugs. The server decides who is where, what they pay and how much they still buy, and moves the goods and the money. The client shows the dealer, the map icons and the page.

## Requirements
rsg-core 2.13.2 or newer (Discord channel `streetdealer`), rsg-inventory, oxmysql. Optional: rsg-stashhouse 1.1.0 and rsg-drugs (the goods), rsg-target (without it a prompt and the E key are used), rsg-economy, rsg-reputation.

## The day
- The dealers and prices are worked out from the date, so they are the same for everybody and after a restart. With the same settings, every server has the same dealers on the same day.
- `DealersPerDay` places at least `Apart` metres from each other are used. A new day starts at `NewDayHour` (UTC).
- Each dealer pays `PremiumFactor` times the price for one kind. `premium` in `Config.Products` is how likely each kind is to be that one.

From the game: the places, models, distance between dealers, four kinds and chances for the kind that pays extra. Different: 5 dealers a day instead of 3, 1.5 times the price instead of 2, and prices and limits that suit this framework.

## The goods
| Item | Weight | Stack |
|---|---|---|
| `weed_bag` | 5 g | 50 |
| `acid_tabs` | 1 g | 50 |
| `meth_bag` | 2 g | 50 |
| `coke_bag` | 2 g | 50 |

The items are added to `rsg_items` when they do not exist yet; edit them in the rsg-admin item editor afterwards. For a picture, put `<item name>.webp` in `rsg-inventory/html/images`. The items have no use besides being sold.

rsg-stashhouse gives them (`Config.Goods` there), and rsg-drugs makes all four. Any resource can hand them out with rsg-inventory's `AddItem`.

## A deal
- Price: the price of the day times rsg-economy's fare multiplier, in whole dollars, to `Config.PayTo`. Ledger reason: `crime:streetdealer`.
- `limit` is per character, dealer, kind and day, and is kept in the database.
- When the price changed while the page was open, nothing is sold and the page shows the new price.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `DealersPerDay`, `Apart`, `NewDayHour` | How many dealers, how far apart, and when a day starts |
| `Products` | What is bought: price range, limit, chance to pay extra, and the item |
| `PremiumFactor`, `PayTo` | Extra pay, and `cash` or `bank` |
| `Police` | `chance` in percent for every deal, `quiet` seconds between two reports of the same dealer, `job`, `blip` |
| `BlockedJobs` | Jobs that cannot sell while on duty |
| `Reputation` | Points per track for the first deal with each dealer a day, or `false`. Needs rsg-reputation 1.2.8 |
| `UseTarget`, `Distance` | rsg-target or a prompt, and the distance |
| `BlipRange`, `Blip` | Map icon. `BlipRange = false`: never shown |
| `Ace`, `TestCommand` | Staff command and its permission |
| `LogSale`, `LogSaleMin`, `LogAdmin` | Discord log switches |

## Commands
`/streetdealer <1-50>` (`Config.TestCommand`, permission `Config.Ace`): puts a dealer at that place until the day ends or the resource restarts, clears what you sold there today and sets a waypoint.

## Exports
Server: `GetDealers()`: today's dealers as a list of `{ place, coords, premium }`.

## Database
`rsg_streetdealer_sales` (`day`, `citizenid`, `dealer`, `product`, `sold`). Rows of past days are deleted.

## Security
- Distance, routing bucket, vehicle, job and being alive are checked on the server for every deal, again after the database answered.
- Each player has one deal at a time. The amount is counted before the goods are taken, and undone when a step fails.
- The client only names the goods, the amount and the price it saw. The server sets the price and the limit.
- The dealers exist only in each player's own game, so rsg-anticheat's spawn limits do not apply.

## Notes
- Check in game: where the dealers stand and which way they face, their voices, and handing over the goods.
- The dealers cannot be hurt.
- Push-to-talk works while the page is open.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `streetdealer`. Set `set rsg_webhook_streetdealer "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `sale`, `admin` (`Config.LogSale`, `LogSaleMin`, `LogAdmin`). Use `/webhooktest streetdealer` to check it.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
