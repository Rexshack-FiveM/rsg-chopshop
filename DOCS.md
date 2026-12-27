# rsg-chopshop documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
Stolen street cars are taken apart in the story's chop shop. The server decides which car is taken, which parts are on it, who carries what, and what is paid. The client shows the garage, the parts, the bar and the panel.

## Requirements
rsg-core 2.18.6 or newer (Discord channel `chopshop`) and rsg-inventory (item `scrap`). Optional: rsg-target (without it prompts, `E` and `H` are used), rsg-economy, rsg-dealership, rsg-fuel, rsg-reputation.

## Where it comes from
The interior `v_chopshop`, the place of the car, the place of the buyer, the doors and the gates are from the decompiled scripts `carsteal1.c` and `building_controller.c`. Taking a car apart piece by piece is not in the game; that part is our own.

## Which cars
- Accepted: cars made by the game itself (entity population type 2 to 5, remembered from when the car appeared), and cars of the staff command.
- Refused: anything made by a script, a car with the state bag `rsg_owner`, a car rsg-dealership knows, anything that is not an `automobile`, a wreck (`MinBody`) and the classes in `BlockedClasses` (checked by the player's game).

## A car
1. The driver presses `E` within `Garage.radius` of the bay. Everybody gets out; the car is put in its place, locked and frozen.
2. The player's game says which parts the car has. The server only accepts parts from `Config.Parts`, each once.
3. A part is `on`, `busy` (one player, 60 seconds at most) or `off`. Every game removes the parts that are off from its own picture of the car, so somebody who arrives later sees the same. The engine cannot be seen leaving.
4. A part in the hands is lost when the player is knocked out, gets into a car, leaves the garage (40 m) or disconnects.
5. When nothing is left on the car or in anybody's hands, the shell is taken away after 8 seconds and the bonus is added for whoever brought it.

The car is also taken away after `CarMinutes`, or `AloneMinutes` with nobody near.

## Pay
Price of the part, times the condition the car came in with (average of body and engine; a wreck loses `DamageLoss` percent), minus `missLoss` percent for every miss. It is added up for each character until they collect it. The payment uses rsg-economy's fare multiplier. Ledger reason: `crime:chopshop`. Scrap metal is not affected by the condition.

What is owed is kept in memory: it survives leaving the game, but not a restart of the resource.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `Garage` | The bay, the buyer, their model and the blip |
| `Doors`, `Gates` | Doors that open by themselves, gates that are taken away (`Gates = false` leaves them) |
| `UseTarget`, `Distance`, `PartDistance` | Using the buyer and the parts |
| `PlayerCooldown`, `CarMinutes`, `AloneMinutes`, `MinPolice`, `BlockedJobs` | Who may bring a car, how often and how long |
| `MinBody`, `BlockedClasses` | Cars that are refused |
| `Kinds` | Price, scrap, pins, chance of an alert and the carried prop for each kind of part |
| `Bonus`, `DamageLoss`, `PayTo`, `ScrapItem` | The pay |
| `Work` | The bar and what a miss costs |
| `Police` | Job, blip and how long it stays |
| `Reputation` | Points per track, negative to take them, or `false` |
| `PanelPosition` | `right`, `left`, `top-left` or `top` |
| `Ace`, `TestCommand`, `TestSpot` | Staff command |
| `LogCar`, `LogDone`, `LogPaid`, `LogAdmin` | Discord log switches |
| `Parts` | The parts of a car |

## Commands
`/chopshop [model]` (permission `Config.Ace`): a car for the garage in the yard, `felon` without a model. `/chopshop stop`: removes the car in the garage and all test cars.

## Exports
Server: `IsCarHere(entity)` (true for the car in the bay), `GetOwed(src)` (dollars before the fare multiplier).

## Database
None. Nothing to import.

## Security
- Ownership, distance, routing bucket, job, cooldown and being alive are checked on the server.
- What is owed is set to nothing before it is paid.
- The bar runs on the client. The server checks that it did not go faster than 0.3 seconds a pin. A cheat could hide misses, which is worth a few dollars a part.
- The game marks street cars itself. A cheat that spawns a car as traffic could bring it here; the cooldown limits that to one car every 15 minutes.

## Notes
- Check in game: whether the garage door and the yard gates let a car in, where the car and the buyer stand, whether a street car is still accepted after a longer drive, how each part looks in the hands (`at` and `rot` in `Config.Kinds`), and whether the wheels disappear. If the game has no function for that, the tyre is burst instead.
- The buyer is a local character in each player's game.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `chopshop`. Set `set rsg_webhook_chopshop "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `car`, `done`, `paid`, `admin` (`Config.LogCar`, `LogDone`, `LogPaid`, `LogAdmin`). Use `/webhooktest chopshop` to check it.

## 1.0.1: parts stuck in the hands
- Fixed: a door or a wheel could stay in the hands after it was sold or thrown away. Two of the same object were made and only one was taken away.
- The object is now also removed when another player's game controls it, and when its owner leaves.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
