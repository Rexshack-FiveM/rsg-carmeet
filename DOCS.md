# rsg-carmeet: documentation

## Files
| File | What it does |
|---|---|
| `server/main.lua` | Members, points, doors, page, leaderboards, staff command |
| `server/show.lua` | Cars on show, votes, rounds, prize, cars left behind |
| `server/track.lua` | Time trials, races, checkpoints, test cars |
| `client/main.lua` | Doors, page, panel, rules in the hall |
| `client/meet.lua` | Mimi, visitors, music, photos, cars on show |
| `client/track.lua` | Checkpoints, countdown, panel during a race |
| `shared/places.lua` | Every place, from the game's own scripts (`am_mp_car_meet_property.c`, `am_mp_car_meet_sandbox.c`, `tuner_sandbox_activity.c`) |

## Configuration (`shared/config.lua`)
| Setting | What it does |
|---|---|
| `Membership`, `PayFrom` | One payment, before rsg-economy (service price with sales tax) |
| `Levels`, `Points`, `DailyPoints` | Car meet reputation and what it unlocks |
| `Round` | Length, cars and votes needed, prize, and how often a character can get the money (once in 20 hours) |
| `OfflineMinutes` | A car whose owner left the server goes back to the dealership after 15 minutes, free of charge |
| `MaxSize`, `HallSpeed`, `EngineSeconds` | Vehicles that fit through the door, speed in the hall, how long a bonnet stays open |
| `TestCars`, `TestPlate` | Cars lent on the track, in order of level |
| `Track` | Checkpoint size, limits against cheating, times, races and stakes. `maxStake = 0` turns stakes off |
| `Visitors`, `VisitorPeds`, `VisitorCars` | People and cars of the meet. Every player's own game makes them, so they cost the server nothing |
| `BoardSize`, `PanelPosition`, `Commands`, `Ace`, `AdminCommand`, `Log...` | Display, commands and log |

## Security
- A player's game only says "I am at checkpoint 5". The server checks the order, the position, the vehicle and whether that is possible in the time. Too fast means out of the race and `race_speed` points in rsg-anticheat. The server measures the times.
- Prices, stakes, prizes, votes and points are never sent by a player. The page sends the price it showed, and the server refuses when it is higher now.
- One vote for each person (licence), not for each character. A win against your own second character does not count, and neither do staff tests.
- Only the owner's own car from rsg-dealership can be on show. It is locked by the server and does not go through a door.
- A test car is taken back when it leaves the track, when its driver leaves, or after a minute without a driver.
- Dead, cuffed or jailed players cannot go in or race. Going out through a door is always possible for a living player; `/meetleave` is not for cuffed or jailed players.

## Money
| Reason | What |
|---|---|
| `service:carmeet` | Membership (sales tax goes to the treasury), given back as `refund:carmeet` if it could not be saved |
| `prize:carmeet` | Car of the night, paid into the bank |
| `transfer:carmeet`, `transfer:carmeet_back` | Stakes; no money is made or lost |

If nobody finishes in time, or a racer is missing at the start, everybody gets the stake back.

## Tables
`rsg_carmeet_members` (points, wins, best lap of each member) and `rsg_carmeet_winners` (cars of the night). Rows go when a character is deleted.

## Exports (server)
- `Discount(src)`: percent off for this member, 0 for others. Used by rsg-customs. May wait for the database.
- `IsMember(src)`, `IsInside(src)`.

`GlobalState.rsg_carmeet` holds the cars on show and the last winner.

## To check in game
Nothing has been tested in game. These places are **estimates**; the rest comes from the game's scripts:
1. The second car place outside, the second one inside the entrance, and the second one when you come from the track.
2. The workshop: how the car stands in the bay and where it comes out (`rsg-customs/shared/locations.lua`, `carmeet`).
3. Where visitors stand (about 3.3 m from a car, on the side of the aisle). The names of some of their movements are put together from parts, so a visitor who stands stiff has one that does not exist.

Also check:
- Going in, out, to the track and back: on foot, in a car, and with a passenger.
- The music, Mimi, the phones and their flashes.
- Your own car on show: does it stand well, is it locked, does the bonnet open for other players?
- Taking it off show and driving away, also after another player stood next to it.
- The checkpoints of the time trial, both race lanes and the dash. `/carmeetadmin race` and `/carmeetadmin dash` do this alone.
- Test cars: do you sit in them right away?

## Left out
Hao's Special Works, drift races, the scramble, the street races and private takeovers of the meet, and the prize ride challenge.

## Discord log
Channel `carmeet` (`set rsg_webhook_carmeet`). Events: `member`, `winner`, `stake`, `record`, `admin`. Switches: `Config.LogMembers`, `LogWinners`, `LogStakes`, `LogRecords`, `LogAdmin`.

## 1.0.1: fixes
`/meetleave` does not work for a cuffed or jailed player, who could use it to get away from the police. A car on show that ends up outside the hall is unlocked again.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
