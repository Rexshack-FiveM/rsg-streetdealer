# rsg-streetdealer

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Street dealers: a place to sell drugs. The 50 places, the people standing there, the kinds of goods and the way the dealers change every day are the ones GTA Online uses.

1. **Get the goods.** Every finished stash house raid (rsg-stashhouse 1.1.0) brings bags of one kind: weed, acid, meth or cocaine. All four can also be made in drug labs (rsg-drugs 1.1.0).
2. **Find a dealer.** Five of the 50 places have one each day. A dealer shows on the map when you are within 500 metres.
3. **Sell.** Every dealer buys all four kinds and pays half as much again for one of them, marked "Pays extra". A dealer only buys so many of each kind from you a day, so with a lot to sell you need more than one.

The dealers move and the prices change every day at 06:00 UTC.

| Goods | Price each | Pays extra | One dealer buys a day |
|---|---|---|---|
| Bag of weed | $13 to $18 | $20 to $27 | 20 |
| Acid tabs | $13 to $18 | $20 to $27 | 20 |
| Bag of meth | $24 to $32 | $36 to $48 | 10 |
| Bag of cocaine | $32 to $42 | $48 to $63 | 8 |

## Install
1. Requires rsg-core 2.13.2 or newer (it adds the Discord channel), rsg-inventory and oxmysql. rsg-stashhouse 1.1.0 and rsg-drugs supply the goods. rsg-target, rsg-economy and rsg-reputation (1.2.8 adds the text) are used when they run. Add `ensure rsg-streetdealer` to server.cfg after rsg-core and rsg-inventory.
2. The table `rsg_streetdealer_sales` and the four items are created on start. To import the table by hand, use `sql/rsg-streetdealer.sql`.

Settings: `shared/config.lua`. The places are in `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it: `/streetdealer 1` (1 to 50, permission `rsg.admin`) puts a dealer there until the day ends, clears what you sold there and sets a waypoint. Give yourself the items with rsg-admin.

See DOCS.md for details.

## Police and reputation
- **Police:** for every deal there is a 20% chance that somebody reports it. Everybody working as police is told the area and gets a mark on the map for 2 minutes. Selling everything at once is safer than one by one.
- Dealers do not talk to whoever is working as police or medic.
- **Reputation:** the first deal with each dealer a day gives 2 Street points and takes 2 Citizen points, when rsg-reputation is running. Change it with `Config.Reputation`, or set it to `false`.

## Discord log
Uses the shared webhook system of rsg-core, channel `streetdealer`. Set `set rsg_webhook_streetdealer "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: deals (`Config.LogSale`, from `Config.LogSaleMin` dollars) and the staff command (`Config.LogAdmin`).

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
