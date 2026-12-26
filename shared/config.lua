Config = {}
Config.AutoDatabase = true   -- false: import sql/rsg-carmeet.sql yourself
Config.UseTarget = true      -- rsg-target on foot; in a vehicle, or without it, a prompt and the E key are used
Config.Blip = { sprite = 777, colour = 0, scale = 0.9 } -- the entrance on the map, false for none

-- Membership: paid once. Without it people can look around, but not show a car, vote or use the test track.
Config.Membership = 2500     -- dollars before rsg-economy (service price, with sales tax)
Config.PayFrom = { 'cash', 'bank' }

-- Car meet reputation. at: points needed. discount: percent off upgrades and paint in the workshop at the meet (rsg-customs).
-- cars: how many of Config.TestCars may be driven.
Config.Levels = {
    { at = 0,    discount = 0,  cars = 1 },
    { at = 100,  discount = 5,  cars = 2 },
    { at = 300,  discount = 5,  cars = 3 },
    { at = 700,  discount = 10, cars = 4 },
    { at = 1500, discount = 15, cars = 5 },
}
Config.Points = {
    show = 10,               -- at the end of a round, for a car on show that got a vote
    best = 25,               -- the car of the night, on top of that
    lap = 1,                 -- a finished lap of the time trial
    record = 5,              -- a new personal best lap
    win = 15, race = 5,      -- a one-on-one race or a checkpoint dash: the winner, the others
}
Config.DailyPoints = 150     -- most a character can earn in a day

-- The car of the night: every round the car with the most votes wins.
Config.Round = {
    minutes = 60,
    minCars = 2,             -- cars on show at the end, and
    minVotes = 2,            -- votes for the winner; otherwise nobody wins
    prize = 1500,            -- dollars, before rsg-economy
    prizeHours = 20,         -- a character gets the money once in this time; further wins only give points
}
Config.OfflineMinutes = 15   -- a car whose owner left the server goes back to the dealership after this long

-- Vehicles that fit through the door, in metres.
Config.MaxSize = { width = 2.9, length = 7.0, height = 3.0 }
Config.HallSpeed = 9.0       -- metres per second between the parked cars (32 km/h)
Config.EngineSeconds = 20    -- the bonnet closes again after this long

-- Lent for free on the test track. The first ones are for everybody, see `cars` in Config.Levels.
Config.TestCars = { 'futo2', 'remus', 'calico', 'jester4', 'comet6' }
Config.TestPlate = 'MEET'

Config.Track = {
    radius = 12.0,           -- metres around a checkpoint that count
    slack = 25.0,            -- metres the server allows for lag
    top = 95.0,              -- metres per second no honest driver beats on average
    lapMinutes = 5,          -- a lap that takes longer ends the time trial
    raceMinutes = 6,         -- the same for a race
    countdown = 5,           -- seconds on the grid
    lobbySeconds = 90,       -- a race that waits for others starts by itself after this long, when there are enough
    fullSeconds = 10,        -- and this long after the last place was taken
    legs = { 3, 5, 7 },      -- one-on-one: how many times across the hall
    maxStake = 2500,         -- one-on-one: dollars from each racer; the winner takes both. 0 turns it off
    payWith = 'cash',
    targets = 12,            -- checkpoint dash: how many checkpoints there are to catch
    dashRoom = 4,            -- players in a dash (at most 4)
}

-- People and cars of the meet. Every player's own game makes them, so they cost the server nothing.
Config.Visitors = { cars = 16, people = 20, music = true }
Config.VisitorPeds = { 'a_m_y_carclub_01', 'a_f_y_carclub_01' }
Config.VisitorCars = { 'sultan2', 'sultanrs', 'elegy', 'elegy2', 'jester3', 'penumbra2', 'komoda', 'sugoi', 'kanjo', 'asbo', 'sentinel3', 'comet5', 'dominator3', 'gauntlet5',
    'yosemite3', 'slamvan3', 'buccaneer2', 'moonbeam2', 'faction3', 'sabregt2', 'coquette4', 'schlagen', 'italigto', 'banshee2', 'cheburek', 'retinue2', 'issi7', 'infernus2', 'cheetah2', 'turismo2', 'nightshade', 'savestra' }

Config.BoardSize = 10        -- names on a leaderboard
Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left' or 'top-left'
Config.Commands = { page = 'carmeet', leave = 'meetleave' } -- false for none
Config.Ace = 'rsg.admin'
Config.AdminCommand = 'carmeetadmin' -- /carmeetadmin round | race | dash | stop | join | points <n> | clear (false for none)

-- Discord log (rsg-core webhook channel "carmeet").
Config.LogMembers = true
Config.LogWinners = true
Config.LogStakes = true
Config.LogRecords = true
Config.LogAdmin = true
