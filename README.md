# rsg-chopshop

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

An illegal chop shop in the garage from the story, in south Los Santos (near 481, -1318). The building is part of the game, so no map has to be added.

1. **Take a car off the street**, parked or in traffic, (with rsg-hotwire it is locked: use a lockpick on a parked one and connect the wires) and drive it into the garage (marked on the map). Press `E` in the marker.
2. **Take it apart.** Walk up to a door, the hood, the trunk lid, a wheel or the engine, aim at it with rsg-target (Left Alt) and choose "Take off". Press `E` while the marker is in the light part of the bar. A miss lowers what the part is worth and makes noise. `G` stops. The hood has to be off before the engine.
3. **Carry the part to the buyer** and sell it, or take it as scrap metal for the workbench (lockpicks). `G` throws it away.
4. **Get paid** by the buyer when you are done. Whoever brought the car gets $50 extra when nothing is left on it.

| Part | Sold for | As scrap |
|---|---|---|
| Door | $22 | 3 |
| Hood, trunk lid | $25 | 3 |
| Wheel | $15 | 2 |
| Engine | $90 | 6 |

A car with four doors brings up to $338. A damaged car pays less, down to half.

**Cars that belong to players are refused.** Only cars that the game itself put on the street are taken, so nobody can lose a car they bought. Cars made by other scripts (jobs, orders from rsg-cartheft) are refused too.

Friends can help: everybody is paid for the parts they carry to the buyer. There is room for one car at a time, and each character can bring one every 15 minutes.

## Install
1. Requires rsg-core 2.18.6 or newer (Discord channel) and rsg-inventory (the item `scrap`, which it already has). rsg-target, rsg-economy, rsg-fuel, rsg-dealership and rsg-reputation (1.2.21 adds the text) are used when they run.
2. Add `ensure rsg-chopshop` to server.cfg after rsg-core and rsg-inventory.
3. No tables and no new items.

Settings: `shared/config.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it: `/chopshop` (permission `rsg.admin`) puts a car for the garage in the yard, or `/chopshop <model>` another one. Test cars have no waiting time. `/chopshop stop` clears the garage.

See DOCS.md for details.

## Police and reputation
- Every part that comes off can be heard (4%, the engine 15%, and 8% more for every miss). Then everybody working as police gets a message and sees the garage on their map for 2 minutes. Once for each car.
- Whoever is working as police or medic cannot do business there.
- **Reputation:** a car taken apart completely gives 3 Street points and takes 3 Citizen points from whoever brought it, when rsg-reputation is running (`Config.Reputation`, or `false`).

## Discord log
Uses the shared webhook system of rsg-core, channel `chopshop`. Set `set rsg_webhook_chopshop "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: cars taken apart (`Config.LogDone`), payments (`Config.LogPaid`), the staff command (`Config.LogAdmin`) and, off by default, cars handed over (`Config.LogCar`).

## 1.0.1: parts stuck in the hands
- Fixed: a door or a wheel could stay in the hands after it was sold or thrown away. Two of the same object were made and only one was taken away.
- The object is now also removed when another player's game controls it, and when its owner leaves.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
