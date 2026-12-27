-- The car meet. The server owns all of it: members, points, cars on show, votes, races and money.
-- This file: helpers, membership, doors, the page, leaderboards and staff. server/show.lua: cars on show and the vote. server/track.lua: the test track.
Meet = {
    core = exports['rsg-core'],
    ready = false,
    members = {}, -- [citizenid] = row of rsg_carmeet_members, false when no member; only of characters who play
}
local M, core = Meet, Meet.core
local busy, playing, boards, winners = {}, {}, nil, nil -- playing: the character whose row is kept for a player

function M.fail(err, arg) return { ok = false, err = err, arg = arg } end
local fail = M.fail
function M.notify(src, key, kind, ...) core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'car' }) end
function M.log(on, event, src, title, level, fields) if on then core:Log('carmeet', event, { src = src, title = title, level = level or 'info', fields = fields }) end end
function M.started(name) return GetResourceState(name) == 'started' end
function M.flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
function M.int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
function M.guard(fn, ...)
    local ok, res = pcall(fn, ...)
    if not ok then print(('^1[rsg-carmeet] %s^0'):format(tostring(res))) end
    return ok, res
end
function M.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
-- 'hall', 'track' or nil.
function M.zone(src)
    local pos = M.posOf(src)
    return pos and GetPlayerRoutingBucket(src) == 0 and ZoneAt(pos) or nil
end
function M.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    return (('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end
-- One vote and one opponent per person, not per character.
function M.license(src) return GetPlayerIdentifierByType(tostring(src), 'license') or 'src:' .. src end
function M.grace(src, seconds) if M.started('rsg-anticheat') then exports['rsg-anticheat']:Grace(src, seconds or 10) end end
-- The vehicle this player drives; nil on foot, false as a passenger.
function M.driven(src)
    local _, ped = M.posOf(src)
    local veh = ped and GetVehiclePedIsIn(ped, false) or 0
    if veh == 0 then return nil end
    return GetPedInVehicleSeat(veh, -1) == ped and veh or false
end
function M.isCar(veh)
    local kind = GetVehicleType(veh)
    return kind == 'automobile' or kind == 'bike'
end
-- Whether this player can do anything at all. Returns what is wrong, or nil.
function M.unfit(src)
    if not core:GetCitizenId(src) or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 then return 'err_now' end
    if M.started('rsg-police') then
        local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
        if ok and yes == true then return 'err_now' end
    end
end
-- Everybody in the hall or on the track (or only in one of them).
function M.people(zone)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        local z = M.zone(id)
        if z and (not zone or z == zone) then list[#list + 1] = id end
    end
    return list
end
function M.tellAll(zone, key, kind, ...) for _, id in ipairs(M.people(zone)) do M.notify(id, key, kind, ...) end end

-- One request at a time for each player.
function M.on(name, fn)
    Callback.register(name, function(src, ...)
        if not M.ready or busy[src] then return fail('err_wait') end
        busy[src] = true
        local ok, res = M.guard(fn, src, ...)
        busy[src] = nil
        return ok and res or fail('err_generic')
    end)
end
local on = M.on

---------------------------------------------------------------- members and points
-- The row of a member, or nil. Asks the database the first time.
function M.member(src)
    local cid = core:GetCitizenId(src)
    if not cid then return nil end
    playing[src] = cid
    if M.members[cid] == nil then
        local row = MySQL.single.await('SELECT * FROM rsg_carmeet_members WHERE citizenid = ?', { cid })
        if core:GetCitizenId(src) ~= cid then return nil end
        if M.members[cid] == nil then M.members[cid] = row or false end
    end
    return M.members[cid] or nil
end
function M.forgetBoards() boards = nil end

local function today() return os.time() // 86400 end
-- Points for a member who plays. Returns how many they really got.
function M.points(src, n)
    local m = M.member(src)
    if not m then return 0 end
    if m.day ~= today() then m.day, m.day_points = today(), 0 end
    n = math.min(n, Config.DailyPoints - m.day_points)
    if n <= 0 then return 0 end
    local before = LevelOf(m.points)
    m.points, m.day_points = m.points + n, m.day_points + n
    MySQL.update('UPDATE rsg_carmeet_members SET points = points + ?, day = ?, day_points = ? WHERE citizenid = ?', { n, m.day, m.day_points, m.citizenid })
    boards = nil
    local level = LevelOf(m.points)
    if level > before then M.notify(src, 'level_up', 'success', level) end
    return n
end
-- One more in a column of the leaderboards: wins, h2h or dash.
function M.count(src, column)
    local m = M.member(src)
    if not m then return end
    m[column] = m[column] + 1
    MySQL.update(('UPDATE rsg_carmeet_members SET %s = %s + 1 WHERE citizenid = ?'):format(column, column), { m.citizenid })
    boards = nil
end

local function price() return math.floor((tonumber(Economy.Price('service', Config.Membership)) or Config.Membership) + 0.5) end

on('join', function(src, expected)
    if M.unfit(src) or not M.zone(src) then return fail('err_now') end
    if M.member(src) then return fail('err_member') end
    local cid, cost, name = core:GetCitizenId(src), price(), M.nameOf(src)
    if cost > (math.tointeger(expected) or -1) then return fail('err_price') end
    local from
    if cost > 0 then
        for _, acc in ipairs(Config.PayFrom) do
            if (core:GetMoney(src, acc) or 0) >= cost and core:RemoveMoney(src, acc, cost, 'service:carmeet') then from = acc break end
        end
        if not from then return fail('err_money') end
    end
    local ok, rows = pcall(MySQL.update.await, 'INSERT INTO rsg_carmeet_members (citizenid, name, joined) VALUES (?, ?, ?)', { cid, name, os.time() })
    if not ok or rows ~= 1 then
        if from then core:PayCharacter(cid, from, cost, 'refund:carmeet') end
        return fail('err_generic')
    end
    if cost > 0 then Economy.Collect(cost, 'sales tax: car meet') end
    if core:GetCitizenId(src) ~= cid then return fail('err_generic') end
    M.members[cid] = nil
    M.member(src)
    M.log(Config.LogMembers, 'member', src, 'New member of the car meet', 'success', { { name = 'Paid', value = '$' .. cost } })
    return { ok = true }
end)

---------------------------------------------------------------- doors
-- zone: where the player has to be (nil: outside). at: the door. to: where they come out.
local DOORS = {
    enter = { at = Places.outside.door, foot = { Places.inside.foot }, cars = Places.inside.cars },
    exit = { zone = 'hall', at = Places.inside.door, foot = { Places.outside.foot }, cars = Places.outside.cars },
    track = { zone = 'hall', at = Places.toTrack.door, foot = Grid, cars = Grid },
    hall = { zone = 'track', at = Places.toHall.door, foot = { Places.toHall.foot }, cars = Places.toHall.cars },
}
-- The first place without a vehicle on it.
function M.freePlace(list, own)
    local cars = GetAllVehicles()
    for _, p in ipairs(list) do
        local free = true
        for _, v in ipairs(cars) do
            if v ~= own and #(GetEntityCoords(v) - vector3(p.x, p.y, p.z)) < 3.5 then free = false break end
        end
        if free then return p end
    end
end
-- Everybody in this car is about to be somewhere else; the passengers' screens have to follow.
function M.moveCar(src, veh, pos)
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if GetVehiclePedIsIn(GetPlayerPed(id), false) == veh then
            M.grace(id)
            if id ~= src then TriggerClientEvent('rsg-carmeet:client:passenger', id, pos) end
        end
    end
end

on('door', function(src, name)
    local door, pos = type(name) == 'string' and DOORS[name], M.posOf(src)
    if not door or not pos or GetPlayerRoutingBucket(src) ~= 0 then return fail('err_generic') end
    -- Out is always possible, so nobody stays behind in here.
    local bad = M.unfit(src)
    if bad and name == 'enter' or core:IsDead(src) ~= false then return fail('err_now') end
    if ZoneAt(pos) ~= door.zone then return fail('err_far') end
    local veh = M.driven(src)
    if veh == false then return fail('err_driver') end
    if M.flat(pos, door.at) > (veh and 14.0 or 6.0) or math.abs(pos.z - door.at.z) > 8.0 then return fail('err_far') end
    if M.isTestCar(veh) then return fail('err_test_car') end
    if veh and not M.isCar(veh) then return fail('err_size') end
    if veh and M.onShow(veh) then return fail('err_on_show') end
    M.quit(src, 'out_left')
    if not veh then
        M.grace(src)
        return { ok = true, pos = door.foot[1] }
    end
    local to = M.freePlace(door.cars, veh)
    if not to then return fail('err_full') end
    M.moveCar(src, veh, to)
    return { ok = true, pos = to }
end)

-- /meetleave: on foot, from anywhere inside.
on('leave', function(src)
    if not M.zone(src) or core:IsDead(src) ~= false then return fail('err_not_inside') end
    if M.unfit(src) then return fail('err_now') end -- it would take a cuffed player away from the police
    if M.driven(src) ~= nil then return fail('err_on_foot') end
    M.quit(src, 'out_left')
    M.grace(src)
    return { ok = true, pos = Places.outside.foot }
end)

---------------------------------------------------------------- the page
local function board(list, value)
    local out = {}
    for i, r in ipairs(list or {}) do out[i] = { cid = r.citizenid, name = r.name, value = r[value], vehicle = r.best_vehicle } end
    return out
end
local function loadBoards()
    if boards then return boards end
    local n, out = Config.BoardSize, {}
    out.lap = board(MySQL.query.await('SELECT citizenid, name, best, best_vehicle FROM rsg_carmeet_members WHERE best > 0 ORDER BY best LIMIT ?', { n }), 'best')
    for _, c in ipairs({ 'h2h', 'dash', 'wins', 'points' }) do
        out[c] = board(MySQL.query.await(('SELECT citizenid, name, %s FROM rsg_carmeet_members WHERE %s > 0 ORDER BY %s DESC, joined LIMIT ?'):format(c, c, c), { n }), c)
    end
    boards = out
    return out
end
function M.forgetWinners() winners = nil end

on('page', function(src)
    local zone = M.zone(src)
    if not zone then return fail('err_not_inside') end
    local m = M.member(src)
    return { ok = true, zone = zone, price = not m and price() or nil, money = core:GetMoney(src, Config.Track.payWith) or 0, today = m and (m.day == today() and m.day_points or 0) or nil,
        me = m and { points = m.points, level = LevelOf(m.points), wins = m.wins, h2h = m.h2h, dash = m.dash, best = m.best, vehicle = m.best_vehicle } or nil,
        show = M.showView(src), track = M.trackView(src) }
end)

on('boards', function(src)
    if not M.zone(src) then return fail('err_not_inside') end
    local cid, out = core:GetCitizenId(src), {}
    for name, list in pairs(loadBoards()) do
        out[name] = {}
        for i, r in ipairs(list) do out[name][i] = { name = r.name, value = r.value, vehicle = name == 'lap' and r.vehicle or nil, me = r.cid == cid } end
    end
    winners = winners or MySQL.query.await('SELECT name, vehicle, votes, created FROM rsg_carmeet_winners ORDER BY id DESC LIMIT ?', { Config.BoardSize }) or {}
    return { ok = true, boards = out, winners = winners }
end)

---------------------------------------------------------------- once a second
CreateThread(function()
    if Config.AutoDatabase then
        MySQL.query.await([[CREATE TABLE IF NOT EXISTS rsg_carmeet_members (citizenid VARCHAR(20) NOT NULL PRIMARY KEY, name VARCHAR(60) NOT NULL, joined INT UNSIGNED NOT NULL, points INT UNSIGNED NOT NULL DEFAULT 0, day INT UNSIGNED NOT NULL DEFAULT 0, day_points INT UNSIGNED NOT NULL DEFAULT 0, wins INT UNSIGNED NOT NULL DEFAULT 0, h2h INT UNSIGNED NOT NULL DEFAULT 0, dash INT UNSIGNED NOT NULL DEFAULT 0, best INT UNSIGNED NOT NULL DEFAULT 0, best_vehicle INT UNSIGNED NOT NULL DEFAULT 0, KEY best (best), KEY points (points))]])
        MySQL.query.await([[CREATE TABLE IF NOT EXISTS rsg_carmeet_winners (id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY, citizenid VARCHAR(20) NOT NULL, name VARCHAR(60) NOT NULL, vehicle VARCHAR(60) NOT NULL, votes INT UNSIGNED NOT NULL, prize INT UNSIGNED NOT NULL DEFAULT 0, created INT UNSIGNED NOT NULL, KEY citizenid (citizenid, prize, created))]])
    end
    M.ready = true
    while true do
        Wait(1000)
        M.guard(M.showTick)
        M.guard(M.trackTick)
    end
end)

-- For rsg-customs: percent off in the workshop at the meet.
exports('Discount', function(src)
    local m = M.ready and M.member(tonumber(src))
    return m and Config.Levels[LevelOf(m.points)].discount or 0
end)
exports('IsMember', function(src) return M.ready and M.member(tonumber(src)) ~= nil end)
exports('IsInside', function(src) return M.zone(tonumber(src)) ~= nil end)

---------------------------------------------------------------- staff
if Config.AdminCommand then
    RegisterCommand(Config.AdminCommand, function(src, args)
        if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return M.notify(src, 'err_access', 'error') end
        local function say(key, kind, ...) if src == 0 then print(L(key, ...)) else M.notify(src, key, kind or 'info', ...) end end
        local what = args[1]
        if not M.ready then return say('err_wait', 'error') end
        if what == 'round' then M.endRound() say('admin_done')
        elseif what == 'stop' then M.stopAll() say('admin_done')
        elseif what == 'clear' then
            MySQL.update.await('UPDATE rsg_carmeet_members SET best = 0, best_vehicle = 0')
            for _, m in pairs(M.members) do if m then m.best, m.best_vehicle = 0, 0 end end
            boards = nil
            say('admin_done')
        elseif src ~= 0 and (what == 'race' or what == 'dash') then
            local bad = M.test(src, what)
            if bad then return say(bad, 'error') end
        elseif src ~= 0 and what == 'join' then
            if M.member(src) then return say('err_member', 'error') end
            local cid = core:GetCitizenId(src)
            if not cid then return end
            MySQL.update.await('INSERT IGNORE INTO rsg_carmeet_members (citizenid, name, joined) VALUES (?, ?, ?)', { cid, M.nameOf(src), os.time() })
            M.members[cid] = nil
            say('admin_done')
        elseif src ~= 0 and what == 'points' and M.int(tonumber(args[2]), 0, 1000000) then
            local m, n = M.member(src), math.tointeger(tonumber(args[2]))
            if not m then return say('err_members', 'error') end
            m.points = n
            MySQL.update('UPDATE rsg_carmeet_members SET points = ? WHERE citizenid = ?', { n, m.citizenid })
            boards = nil
            say('admin_done')
        else return say('usage', 'info', Config.AdminCommand) end
        M.log(Config.LogAdmin, 'admin', src ~= 0 and src or nil, 'Car meet command: ' .. what, 'admin')
    end, false)
end

---------------------------------------------------------------- coming and going
local function forget(src)
    if playing[src] then M.members[playing[src]] = nil end
    playing[src] = nil
end
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    M.gone(src)
    forget(src)
end)
AddEventHandler('playerDropped', function()
    local src = source
    M.gone(src)
    forget(src)
    busy[src] = nil
end)
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if not cid then return end
    M.members[cid], boards, winners = nil, nil, nil
    MySQL.update('DELETE FROM rsg_carmeet_members WHERE citizenid = ?', { cid })
    MySQL.update('DELETE FROM rsg_carmeet_winners WHERE citizenid = ?', { cid })
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    M.stopAll()
    M.stopShow()
end)
