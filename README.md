# rsg-carmeet
The LS Car Meet with its test track, for the RSG FiveM framework (GTA V Enhanced). The building and the track are part of the game and are loaded by rsg-ipl, so no map is needed.

## The meet
1. Drive (or walk) to the entrance in Cypress Flats, the car icon on the map. On foot use the target, in a car press `E`. Passengers come along.
2. Look at the cars and their engines. 16 cars and 20 people of the meet are always there, taking photos and listening to music. They are different every day and the same for all players.
3. **Become a member** at Mimi, the organiser, or with `/carmeet`. It costs $2,500 once.
4. **Show your car:** drive your own car (from the dealership) onto a free place and press `E`. It is locked and stays there. There are 34 places for players.
5. **Vote** for the best car, at the car or on the page. Every 60 minutes the car with the most votes is the car of the night: $1,500 for the owner and points. It needs at least 2 cars on show and 2 votes for the winner. Nobody votes for their own car, and each person has one vote.

Inside, cars drive slowly and weapons stay away.

## The test track
At the end of the lower floor. Members only. `/carmeet` opens the page there too.
- **Time trial:** drive to the start marker and press `E`. A lap has 19 checkpoints. Keep driving to beat your time.
- **One-on-one race:** two racers, 3, 5 or 7 times across the hall, with a stake of up to $2,500 each. The winner takes both. Whoever gives up or leaves the car after the start loses the stake.
- **Checkpoint dash:** two to four racers chase the same 12 checkpoints. The first one there scores.
- **Test cars:** borrow a car for free. It never leaves the track.
- Leaderboards for the fastest lap, wins, cars of the night and reputation.

`/meetleave` gives up a race, or takes you outside when you are on foot and stuck.

## Car meet reputation
| Level | Points | Test cars | Workshop at the meet |
|---|---|---|---|
| 1 | 0 | 1 | - |
| 2 | 100 | 2 | 5% off |
| 3 | 300 | 3 | 5% off |
| 4 | 700 | 4 | 10% off |
| 5 | 1,500 | 5 | 15% off |

Points: 10 for a car on show with at least one vote at the end of a round, 25 more for the winner, 1 for a lap, 5 for a personal best, 15 for winning a race and 5 for taking part. Most in a day: 150.

The workshop at the meet is a shop of rsg-customs 1.3.0, with the same parts and prices. Members get the discount of their level.

## Install
1. Put `rsg-carmeet` in `resources` and add `ensure rsg-carmeet` after `rsg-races` in server.cfg. The tables are made automatically; `sql/rsg-carmeet.sql` can be imported by hand.
2. Needs rsg-core 2.24.0, oxmysql and rsg-ipl with `los_santos_tuners = true` (the default).
3. rsg-dealership 1.14.0 is needed to show cars. Optional: rsg-customs 1.3.0 (workshop), rsg-target, rsg-police, rsg-anticheat, rsg-fuel, rsg-economy, rsg-chat 1.2.11.

All settings are in `shared/config.lua`, the places in `shared/places.lua`.

## Test
Staff (`rsg.admin`): `/carmeetadmin join` makes you a member for free, `points 700` sets your points, `race` and `dash` start a race alone on the track, `round` ends the voting round, `stop` ends all races and pays the stakes back, `clear` empties the lap times.

Nothing has been tested in game yet. See "To check in game" in DOCS.md.

## Discord log
Channel `carmeet`: `set rsg_webhook_carmeet "https://discord.com/api/webhooks/..."` in server.cfg (or the default `set rsg_webhook`). Logged: new members, cars of the night, races with a stake, track records and the staff command (`Config.LogMembers`, `LogWinners`, `LogStakes`, `LogRecords`, `LogAdmin`).

## 1.0.1: fixes
`/meetleave` does not work for a cuffed or jailed player, who could use it to get away from the police. A car on show that ends up outside the hall is unlocked again.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
