-- The test track: time trials, one-on-one races, checkpoint dashes and the cars that are lent there.
-- A player's game only says "I am at checkpoint 5"; everything is checked and timed here.
local M, core = Meet, Meet.core
local fail, on, T = M.fail, M.on, Config.Track
local runs, lobbies = {}, {} -- by id
local where = {}             -- [src] = the lobby or the run they are in
local lent = {}              -- [src] = { ent, net, empty = time since nobody sits in it }
local nextId = 0

local function indexOf(list, v) for i, x in ipairs(list) do if x == v then return i end end end

---------------------------------------------------------------- lent cars
function M.isTestCar(veh)
    if not veh then return false end
    for _, l in pairs(lent) do if l.ent == veh then return true end end
    return false
end
local function takeBack(src)
    local l = lent[src]
    lent[src] = nil
    if l and DoesEntityExist(l.ent) and NetworkGetNetworkIdFromEntity(l.ent) == l.net then DeleteEntity(l.ent) end
end

on('testcar', function(src, n)
    n = M.int(n, 1, #Config.TestCars)
    local m = M.member(src)
    if not n then return fail('err_generic') end
    if not m then return fail('err_members') end
    if M.unfit(src) or M.zone(src) ~= 'track' then return fail('err_on_track') end
    if n > Config.Levels[LevelOf(m.points)].cars then return fail('err_level') end
    if M.driven(src) ~= nil and not M.isTestCar(M.driven(src)) then return fail('err_on_foot') end
    if where[src] then return fail('err_busy') end
    takeBack(src)
    local at = M.freePlace(Grid)
    if not at then return fail('err_full') end
    local veh, tries = CreateVehicleServerSetter(joaat(Config.TestCars[n]), 'automobile', at.x, at.y, at.z + 0.5, at.w), 0
    while (not veh or veh == 0 or not DoesEntityExist(veh)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not veh or veh == 0 or not DoesEntityExist(veh) then return fail('err_generic') end
    if not GetPlayerName(src) or M.zone(src) ~= 'track' then DeleteEntity(veh) return fail('err_on_track') end -- left while it was made
    SetVehicleNumberPlateText(veh, ('%s%04d'):format(Config.TestPlate:sub(1, 4), math.random(0, 9999)))
    if M.started('rsg-fuel') then M.guard(function() exports['rsg-fuel']:SetFuel(veh, 100) end) else Entity(veh).state:set('fuel', 100, true) end
    lent[src] = { ent = veh, net = NetworkGetNetworkIdFromEntity(veh) }
    M.grace(src)
    return { ok = true, net = lent[src].net }
end)

---------------------------------------------------------------- races that wait for others
local ROOM = { h2h = 2, dash = math.max(2, math.min(#DashStart, T.dashRoom)) }
local function lobbyView(o, src)
    return { id = o.id, kind = o.kind, host = o.hostName, mine = o.list[1] == src, inside = indexOf(o.list, src) ~= nil, stake = o.stake, legs = o.legs, count = #o.list, max = ROOM[o.kind], left = math.max(0, o.at - os.time()) }
end
local function sendLobby(o) for _, id in ipairs(o.list) do TriggerClientEvent('rsg-carmeet:client:lobby', id, lobbyView(o, id)) end end
local function closeLobby(o, key)
    lobbies[o.id] = nil
    for _, id in ipairs(o.list) do
        if where[id] == o then where[id] = nil end
        TriggerClientEvent('rsg-carmeet:client:lobby', id, nil)
        if key then M.notify(id, key, 'warn') end
    end
end
local function quitLobby(src)
    local o = where[src]
    if not o or not o.list then return false end
    table.remove(o.list, indexOf(o.list, src))
    where[src] = nil
    TriggerClientEvent('rsg-carmeet:client:lobby', src, nil)
    if #o.list == 0 then lobbies[o.id] = nil return true end
    o.hostName = M.nameOf(o.list[1])
    sendLobby(o)
    return true
end

function M.trackView(src)
    local list = {}
    for _, o in pairs(lobbies) do list[#list + 1] = lobbyView(o, src) end
    table.sort(list, function(a, b) return a.id < b.id end)
    local o = where[src]
    return { lobbies = list, busy = o ~= nil, racing = o ~= nil and o.racers ~= nil }
end

-- What is wrong with this player as a racer, or nil.
local function notReady(src)
    local bad = M.unfit(src)
    if bad then return bad end
    if M.zone(src) ~= 'track' then return 'err_on_track' end
    local veh = M.driven(src)
    if not veh or not M.isCar(veh) then return 'err_driver' end
end

on('host', function(src, kind, stake, legs)
    if not ROOM[kind] then return fail('err_generic') end
    stake = kind == 'h2h' and M.int(stake, 0, T.maxStake) or kind == 'dash' and 0
    if not stake then return fail('err_stake', T.maxStake) end
    if kind == 'h2h' and not indexOf(T.legs, legs) then return fail('err_generic') end
    if not M.member(src) then return fail('err_members') end
    local bad = M.unfit(src)
    if bad or not M.zone(src) then return fail(bad or 'err_not_inside') end
    if where[src] then return fail('err_busy') end
    for _, o in pairs(lobbies) do if o.kind == kind then return fail('err_open') end end
    if stake > (core:GetMoney(src, T.payWith) or 0) then return fail('err_money') end
    nextId = nextId + 1
    local o = { id = nextId, kind = kind, stake = stake, legs = legs, list = { src }, hostName = M.nameOf(src), at = os.time() + T.lobbySeconds }
    lobbies[o.id], where[src] = o, o
    sendLobby(o)
    for _, id in ipairs(M.people()) do if id ~= src and not where[id] then M.notify(id, 'announce_' .. kind, 'info', o.hostName, stake) end end
    return { ok = true }
end)

on('enter', function(src, id)
    local o = lobbies[M.int(id, 1, 0x7FFFFFFF) or 0]
    if not o then return fail('err_gone') end
    if not M.member(src) then return fail('err_members') end
    if lobbies[o.id] ~= o then return fail('err_gone') end
    local bad = M.unfit(src)
    if bad or not M.zone(src) then return fail(bad or 'err_not_inside') end
    if where[src] then return fail('err_busy') end
    if #o.list >= ROOM[o.kind] then return fail('err_race_full') end
    if o.stake > (core:GetMoney(src, T.payWith) or 0) then return fail('err_money') end
    o.list[#o.list + 1] = src
    where[src] = o
    if #o.list >= ROOM[o.kind] then o.at = math.min(o.at, os.time() + T.fullSeconds) end
    sendLobby(o)
    return { ok = true }
end)

on('quit', function(src)
    if not where[src] then return fail('err_none') end
    M.quit(src, 'out_left')
    return { ok = true }
end)

on('begin', function(src)
    local o = where[src]
    if not o or not o.list or o.list[1] ~= src then return fail('err_generic') end
    if #o.list < 2 then return fail('err_alone') end
    o.at = os.time()
    return { ok = true }
end)

---------------------------------------------------------------- a run
-- run: { id, kind, racers = { [src] = racer }, order, go, till, stake, legs, lane, points, targets, current }
-- racer: { src, cid, license, name, state = 'grid', 'racing' or 'out', veh, vehicle, next, passed, at, score, points, slot }
local function racing(o)
    local list = {}
    for _, src in ipairs(o.order) do if o.racers[src].state ~= 'out' then list[#list + 1] = o.racers[src] end end
    return list
end
local function metres(points, from)
    local out, sum = {}, 0.0
    for i, p in ipairs(points) do
        sum = sum + #(vector2(p.x, p.y) - vector2(from.x, from.y))
        out[i], from = sum, p
    end
    return out
end
local function newRun(kind, list, more)
    nextId = nextId + 1
    local o = more or {}
    o.id, o.kind, o.racers, o.order = nextId, kind, {}, list
    for i, src in ipairs(list) do
        local veh = M.driven(src) or 0
        o.racers[src] = { src = src, cid = core:GetCitizenId(src), license = M.license(src), name = M.nameOf(src), state = 'grid', veh = veh, vehicle = veh ~= 0 and GetEntityModel(veh) & 0xFFFFFFFF or 0, next = 1, passed = 0, at = 0, score = 0, slot = i }
        where[src] = o
    end
    runs[o.id] = o
    return o
end

local lapPoints = {}
for i = 2, #Trial do lapPoints[#lapPoints + 1] = Trial[i] end
lapPoints[#lapPoints + 1] = Trial[1]
local lapMetres = metres(lapPoints, Trial[1])

on('trial', function(src)
    if not M.member(src) then return fail('err_members') end
    local bad = notReady(src)
    if bad then return fail(bad) end
    if where[src] then return fail('err_busy') end
    local veh = M.driven(src)
    if M.flat(GetEntityCoords(veh), Trial[1]) > T.radius + 3.0 then return fail('err_start') end
    local o = newRun('trial', { src })
    local r = o.racers[src]
    r.points, r.metres = lapPoints, lapMetres
    M.grace(src, T.countdown + 5)
    TriggerClientEvent('rsg-carmeet:client:grid', src, { id = o.id, kind = 'trial', count = T.countdown, best = M.member(src).best })
    SetTimeout(T.countdown * 1000, function() M.guard(M.go, o) end)
    return { ok = true }
end)

local function dashTargets()
    local list, cells = {}, {}
    while #list < T.targets do
        local x, y = math.random(0, Field.count - 1), math.random(0, Field.count - 1)
        local b = cells[#cells]
        if not (b and math.abs(b[1] - x) < Field.gap and math.abs(b[2] - y) < Field.gap) then
            local used = false
            for _, c in ipairs(cells) do if c[1] == x and c[2] == y then used = true break end end
            -- With very many targets the field runs out of new points; then one may be used again.
            if not used or #cells >= Field.count * 5 then
                cells[#cells + 1] = { x, y }
                list[#list + 1] = vector3(Field.origin.x + Field.x * x, Field.origin.y + Field.y * y, Field.origin.z)
            end
        end
    end
    return list
end

local function freeLane()
    for i in ipairs(Lanes) do
        local taken = false
        for _, o in pairs(runs) do if o.lane == i then taken = true end end
        if not taken then return i end
    end
end

-- Everybody goes to their place, and it starts after the countdown.
local function begin(kind, list, stake, legs, lane, test)
    local o = newRun(kind, list, { stake = stake, legs = legs, lane = lane, test = test })
    if kind == 'dash' then o.targets, o.current = dashTargets(), 1 end
    for i, src in ipairs(list) do
        local r = o.racers[src]
        r.start = kind == 'h2h' and Lanes[lane][i].start or Grid[DashStart[i]]
        if kind == 'h2h' then
            r.points = LanePoints(lane, i, legs)
            r.metres = metres(r.points, r.start)
        end
        M.moveCar(src, r.veh, r.start)
        M.grace(src, T.countdown + 10)
        TriggerClientEvent('rsg-carmeet:client:grid', src, { id = o.id, kind = kind, count = T.countdown, pos = r.start, points = r.points, targets = o.targets, racers = #list, stake = stake * #list })
    end
    SetTimeout(T.countdown * 1000, function() M.guard(M.go, o) end)
end

local function payBack(cid, src, stake)
    if stake > 0 then
        core:PayCharacter(cid, T.payWith, stake, 'transfer:carmeet_back')
        if core:GetCitizenId(src) == cid then M.notify(src, 'stake_back', 'info', stake) end
    end
end

local function fire(o)
    local ready = {}
    lobbies[o.id] = nil
    for _, src in ipairs(o.list) do
        if where[src] == o then where[src] = nil end
        TriggerClientEvent('rsg-carmeet:client:lobby', src, nil)
        local bad = notReady(src) or o.stake > (core:GetMoney(src, T.payWith) or 0) and 'err_money' or nil
        if bad then M.notify(src, 'without_you', 'error', L(bad)) else ready[#ready + 1] = src end
    end
    local lane = o.kind == 'h2h' and freeLane() or nil
    if #ready < 2 or o.kind == 'h2h' and not lane then
        for _, src in ipairs(ready) do M.notify(src, #ready < 2 and 'nobody_else' or 'lanes_taken', 'warn') end
        return
    end
    if o.stake > 0 then
        local paid = {}
        for _, src in ipairs(ready) do
            if core:RemoveMoney(src, T.payWith, o.stake, 'transfer:carmeet') then paid[#paid + 1] = src end
        end
        if #paid < #ready then
            for _, src in ipairs(paid) do payBack(core:GetCitizenId(src), src, o.stake) end
            for _, src in ipairs(ready) do M.notify(src, 'nobody_else', 'warn') end
            return
        end
    end
    begin(o.kind, ready, o.stake, o.legs, lane)
end

-- What the others see on their screen: who is in front.
local function tell(o)
    local list = {}
    for i, r in ipairs(racing(o)) do list[i] = { src = r.src, name = r.name, score = o.kind == 'dash' and r.score or r.passed, at = r.at } end
    table.sort(list, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.at < b.at end)
    for _, r in ipairs(racing(o)) do
        local mine = {}
        for i, x in ipairs(list) do mine[i] = { name = x.name, score = x.score, me = x.src == r.src } end
        TriggerClientEvent('rsg-carmeet:client:state', r.src, o.id, { list = mine, current = o.current })
    end
end

function M.go(o)
    if runs[o.id] ~= o then return end
    local now = GetGameTimer()
    for _, src in ipairs(o.order) do
        local r = o.racers[src]
        if r.state == 'grid' then
            local pos = M.posOf(src)
            local at = r.start or Trial[1]
            if notReady(src) or M.driven(src) ~= r.veh or M.flat(pos, at) > 20.0 then M.out(src, 'out_grid')
            else r.state, r.at = 'racing', now end
        end
    end
    if runs[o.id] ~= o then return end
    o.go = now
    o.till = now + (o.kind == 'trial' and T.lapMinutes or T.raceMinutes) * 60000
    for _, r in ipairs(racing(o)) do TriggerClientEvent('rsg-carmeet:client:go', r.src, o.id) end
    if o.kind ~= 'trial' then tell(o) end
end

---------------------------------------------------------------- the end of a run
local function letGo(o, r)
    if where[r.src] == o then where[r.src] = nil end
end

-- winner: a racer, or nil when nobody won (the stakes go back).
local function finish(o, winner)
    if runs[o.id] ~= o then return end
    runs[o.id] = nil
    local rows, here = {}, {}
    for _, src in ipairs(o.order) do
        local r = o.racers[src]
        if r.state ~= 'out' then here[#here + 1] = r end
        letGo(o, r)
    end
    table.sort(here, function(a, b)
        if a == winner or b == winner then return a == winner and b ~= winner end
        if a.score ~= b.score then return a.score > b.score end
        if a.passed ~= b.passed then return a.passed > b.passed end
        return a.at < b.at
    end)
    for i, r in ipairs(here) do rows[i] = { name = r.name, score = o.kind == 'dash' and r.score or nil, time = r == winner and o.go and o.kind == 'h2h' and r.at - o.go or nil } end
    for i, r in ipairs(here) do
        local mine = {}
        for n, row in ipairs(rows) do mine[n] = { name = row.name, score = row.score, time = row.time, me = n == i } end
        TriggerClientEvent('rsg-carmeet:client:results', r.src, o.id, mine, r == winner)
    end
    local pot = (o.stake or 0) * #o.order
    if pot > 0 then
        if winner then
            core:PayCharacter(winner.cid, T.payWith, pot, 'transfer:carmeet')
            M.notify(winner.src, 'stake_won', 'success', pot)
            M.log(Config.LogStakes, 'stake', winner.src, 'One-on-one race won', 'success', { { name = 'Prize', value = '$' .. pot } })
        else for _, src in ipairs(o.order) do payBack(o.racers[src].cid, src, o.stake) end end
    end
    if o.test or not winner then return end
    -- A win counts when there was somebody else to beat; two characters of the same person do not count.
    local others = false
    for _, r in pairs(o.racers) do if r.license ~= winner.license then others = true end end
    if not others then return end
    for _, r in ipairs(here) do
        if core:GetCitizenId(r.src) == r.cid then
            M.points(r.src, r == winner and Config.Points.win or Config.Points.race)
            if r == winner then M.count(r.src, o.kind) end
        end
    end
end

function M.out(src, why)
    local o = where[src]
    local r = o and o.racers and o.racers[src]
    if not r or r.state == 'out' then return end
    r.state = 'out'
    letGo(o, r)
    TriggerClientEvent('rsg-carmeet:client:over', src, o.id)
    if why then M.notify(src, why, 'warn') end
    local left = racing(o)
    if #left == 0 then
        runs[o.id] = nil
        -- Only a test, or a race nobody finished: with everybody out at once there is no winner.
        if (o.stake or 0) > 0 then for _, id in ipairs(o.order) do payBack(o.racers[id].cid, id, o.stake) end end
    elseif #left == 1 and o.kind ~= 'trial' and not o.test then
        if o.go then finish(o, left[1]) else finish(o, nil) end -- before the start nobody has lost yet
    elseif o.go and o.kind ~= 'trial' then tell(o) end
end
-- Leaves whatever they wait for or drive in.
function M.quit(src, why)
    if not quitLobby(src) then M.out(src, why) end
end

---------------------------------------------------------------- checkpoints
local function tooFast(src, o, distance, since)
    local seconds = (GetGameTimer() - since) / 1000
    if seconds >= (distance - T.radius - T.slack) / T.top then return false end
    if M.started('rsg-anticheat') then exports['rsg-anticheat']:Flag(src, 'race_speed', ('car meet %s: %dm in %.1fs'):format(o.kind, math.floor(distance), seconds), 4) end
    M.out(src, 'out_speed')
    return true
end

local function lapDone(src, o, r, now)
    local ms, m = now - r.lapAt, M.member(src)
    if where[src] ~= o or not m then return end
    local best = m.best == 0 or ms < m.best
    r.lapAt, r.next, o.till = now, 1, now + T.lapMinutes * 60000
    TriggerClientEvent('rsg-carmeet:client:lap', src, o.id, ms, best)
    M.points(src, Config.Points.lap + (best and Config.Points.record or 0))
    if not best then return end
    m.best, m.best_vehicle = ms, r.vehicle
    -- The best lap of everybody?
    local top = MySQL.scalar.await('SELECT MIN(best) FROM rsg_carmeet_members WHERE best > 0')
    MySQL.update.await('UPDATE rsg_carmeet_members SET best = ?, best_vehicle = ? WHERE citizenid = ? AND (best = 0 OR best > ?)', { ms, r.vehicle, r.cid, ms })
    M.forgetBoards()
    if not top or ms < top then
        M.tellAll(nil, 'track_record', 'success', r.name, ('%d:%06.3f'):format(ms // 60000, ms % 60000 / 1000))
        M.log(Config.LogRecords, 'record', src, 'New record on the test track', 'success', { { name = 'Time', value = ('%.3f s'):format(ms / 1000) } })
    end
end

local function pass(src, id, n)
    local o = where[src]
    local r = o and o.racers and o.id == id and o.go and o.racers[src]
    if not r or r.state ~= 'racing' or notReady(src) then return end
    if M.driven(src) ~= r.veh then return M.out(src, 'out_car') end
    local pos, now = GetEntityCoords(r.veh), GetGameTimer()
    if o.kind == 'dash' then
        local p = o.targets[n]
        if n ~= o.current or M.flat(pos, p) > T.radius + T.slack then return end
        if r.last and tooFast(src, o, M.flat(r.last, p), r.at) then return end
        r.score, r.at, r.last, o.current = r.score + 1, now, p, o.current + 1
        local list, left = racing(o), #o.targets - o.current + 1
        table.sort(list, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.at < b.at end)
        tell(o)
        if left == 0 or list[2] and list[1].score > list[2].score + left then finish(o, list[1]) end
        return
    end
    local p = r.points[n]
    if n ~= r.next or not p or M.flat(pos, p) > T.radius + T.slack then return TriggerClientEvent('rsg-carmeet:client:back', src, o.id, r.next) end
    r.lapAt = r.lapAt or o.go
    if tooFast(src, o, r.metres[n], r.lapAt) then return end
    r.passed, r.at, r.next = r.passed + 1, now, n + 1
    if o.kind == 'trial' then
        if n == #r.points then lapDone(src, o, r, now) end
    elseif n == #r.points then finish(o, r)
    else tell(o) end
end
RegisterNetEvent('rsg-carmeet:server:pass', function(id, n)
    local src = source
    if math.type(n) == 'integer' then M.guard(pass, src, id, n) end
end)

---------------------------------------------------------------- once a second
function M.trackTick()
    local now, clock, due, list = os.time(), GetGameTimer(), {}, {}
    for _, o in pairs(lobbies) do
        for _, src in ipairs({ table.unpack(o.list) }) do
            if not M.zone(src) or core:IsDead(src) ~= false then quitLobby(src) end
        end
        if lobbies[o.id] and now >= o.at then due[#due + 1] = o end
    end
    for _, o in ipairs(due) do if #o.list < 2 then closeLobby(o, 'nobody_else') else M.guard(fire, o) end end
    for _, o in pairs(runs) do list[#list + 1] = o end
    for _, o in ipairs(list) do
        if o.till and clock > o.till then
            if o.kind == 'trial' then M.out(o.order[1], 'out_late') else
                for _, r in ipairs(racing(o)) do M.notify(r.src, 'out_late', 'warn') end
                finish(o, nil)
            end
        else
            for _, src in ipairs(o.order) do
                local r = o.racers[src]
                if r.state ~= 'out' and (core:IsDead(src) ~= false or M.zone(src) ~= 'track' or o.go and M.driven(src) ~= r.veh) then M.out(src, 'out_car') end
            end
        end
    end
    for src, l in pairs(lent) do
        if not DoesEntityExist(l.ent) or NetworkGetNetworkIdFromEntity(l.ent) ~= l.net then lent[src] = nil
        elseif M.zone(src) ~= 'track' or not InBox(GetEntityCoords(l.ent), Places.track) then takeBack(src)
        elseif GetPedInVehicleSeat(l.ent, -1) == 0 then
            l.empty = l.empty or now
            if now - l.empty > 60 then takeBack(src) end
        else l.empty = nil end
    end
end

function M.stopAll()
    for _, o in pairs(lobbies) do closeLobby(o, 'stopped') end
    local list = {}
    for _, o in pairs(runs) do list[#list + 1] = o end
    for _, o in ipairs(list) do
        runs[o.id] = nil
        for _, src in ipairs(o.order) do
            local r = o.racers[src]
            if r.state ~= 'out' then TriggerClientEvent('rsg-carmeet:client:over', src, o.id) end
            letGo(o, r)
            payBack(r.cid, src, o.stake or 0)
        end
    end
    for src in pairs(lent) do takeBack(src) end
end
function M.gone(src)
    M.quit(src)
    takeBack(src)
end

-- /carmeetadmin race or dash: alone, without points.
function M.test(src, what)
    local bad = notReady(src) or where[src] and 'err_busy'
    if bad then return bad end
    local lane = freeLane()
    if what == 'race' and not lane then return 'lanes_taken' end
    begin(what == 'race' and 'h2h' or 'dash', { src }, 0, what == 'race' and T.legs[1] or nil, what == 'race' and lane or nil, true)
end
