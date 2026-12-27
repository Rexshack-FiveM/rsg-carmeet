-- Cars on show and the car of the night.
local M, core = Meet, Meet.core
local fail, on = M.fail, M.on
local shown = {}      -- [place] = { net, ent, cid, license, name, label, model, since, votes = { [license] = true }, hood = time it closes }
local endsAt = os.time() + Config.Round.minutes * 60
local last            -- { name, label }: the last winner
local away = {}       -- [entity] = time since when its owner is not on the server

-- Every game that is at the meet reads this.
local function publish()
    local list = {}
    for i, c in pairs(shown) do list[#list + 1] = { place = i, net = c.net, name = c.name, label = c.label, votes = c.count, hood = c.hood ~= nil } end
    table.sort(list, function(a, b) return a.place < b.place end)
    GlobalState.rsg_carmeet = { cars = list, last = last }
end
local function alive(c) return DoesEntityExist(c.ent) and NetworkGetNetworkIdFromEntity(c.ent) == c.net end
local function placeOf(test) for i, c in pairs(shown) do if test(c) then return i, c end end end
function M.onShow(veh) return veh and placeOf(function(c) return c.ent == veh end) ~= nil end

local function lock(ent, yes)
    SetVehicleDoorsLocked(ent, yes and 2 or 1)
    Entity(ent).state:set('rsg_locked', yes, true)
end
local function release(i)
    local c = shown[i]
    shown[i] = nil
    if c and alive(c) then
        lock(c.ent, false)
        Entity(c.ent).state:set('rsg_carmeet', nil, true)
    end
end

function M.showView(src)
    local cid, license, list, voted = core:GetCitizenId(src), M.license(src), {}, nil
    for i, c in pairs(shown) do
        list[#list + 1] = { place = i, name = c.name, label = c.label, model = c.model, votes = c.count, mine = c.cid == cid, own = c.license == license }
        if c.votes[license] then voted = i end
    end
    table.sort(list, function(a, b) if a.votes ~= b.votes then return a.votes > b.votes end return a.place < b.place end)
    return { cars = list, voted = voted, left = math.max(0, endsAt - os.time()), last = last }
end

on('show', function(src, place)
    place = M.int(place, 1, #Slots)
    local slot = place and Slots[place]
    if not slot or slot.visitor then return fail('err_generic') end
    local bad = M.unfit(src)
    if bad then return fail(bad) end
    if M.zone(src) ~= 'hall' then return fail('err_not_inside') end
    if not M.member(src) then return fail('err_members') end
    local veh = M.driven(src)
    if not veh or not M.isCar(veh) then return fail('err_driver') end
    if not M.started('rsg-dealership') then return fail('err_own_car') end
    local cid, net = core:GetCitizenId(src), NetworkGetNetworkIdFromEntity(veh)
    local car = exports['rsg-dealership']:GetSpawnedCar(net)
    if not car or car.owner ~= cid then return fail('err_own_car') end
    -- The database was asked, so look again at everything that may have changed.
    if core:GetCitizenId(src) ~= cid or M.driven(src) ~= veh then return fail('err_generic') end
    if placeOf(function(c) return c.cid == cid end) then return fail('err_one_car') end
    if shown[place] or M.freePlace({ slot.pos }, veh) == nil then return fail('err_taken') end
    if M.flat(GetEntityCoords(veh), slot.pos) > 9.0 then return fail('err_far') end
    M.quit(src, 'out_left')
    shown[place] = { net = net, ent = veh, cid = cid, license = M.license(src), name = M.nameOf(src), label = car.label, model = car.model, since = os.time(), votes = {}, count = 0 }
    lock(veh, true)
    Entity(veh).state:set('rsg_carmeet', place, true) -- so the car is let go when this resource restarts
    publish()
    return { ok = true, pos = slot.pos }
end)

on('unshow', function(src)
    local i, c = placeOf(function(x) return x.cid == core:GetCitizenId(src) end)
    if not i then return fail('err_generic') end
    if M.zone(src) ~= 'hall' or core:IsDead(src) ~= false then return fail('err_not_inside') end
    release(i)
    publish()
    return { ok = true, net = c.net }
end)

on('vote', function(src, place)
    local c = shown[M.int(place, 1, #Slots) or 0]
    if not c then return fail('err_gone') end
    if M.zone(src) ~= 'hall' or core:IsDead(src) ~= false then return fail('err_not_inside') end
    if not M.member(src) then return fail('err_members') end
    local license = M.license(src)
    if c.license == license then return fail('err_own_vote') end
    if not shown[place] or shown[place] ~= c then return fail('err_gone') end
    if c.votes[license] then return fail('err_voted') end
    for _, x in pairs(shown) do
        if x.votes[license] then x.votes[license], x.count = nil, x.count - 1 end
    end
    c.votes[license], c.count = true, c.count + 1
    publish()
    return { ok = true }
end)

-- Somebody looks at the engine: the bonnet opens for a while.
on('engine', function(src, place)
    local c = shown[M.int(place, 1, #Slots) or 0]
    local pos = M.posOf(src)
    if not c or not alive(c) or not pos or core:IsDead(src) ~= false or #(pos - GetEntityCoords(c.ent)) > 8.0 then return fail('err_far') end
    local open = c.hood ~= nil
    c.hood = os.time() + Config.EngineSeconds
    if not open then publish() end
    return { ok = true }
end)

---------------------------------------------------------------- the end of a round
local function onlineAs(cid)
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if core:GetCitizenId(id) == cid then return id end
    end
end

local function endRound()
    endsAt = os.time() + Config.Round.minutes * 60
    local best, cars, voted = nil, 0, {}
    for _, c in pairs(shown) do
        cars = cars + 1
        if c.count > 0 then voted[#voted + 1] = c end
        if c.count > 0 and (not best or c.count > best.count or c.count == best.count and c.since < best.since) then best = c end
    end
    local win = best and cars >= Config.Round.minCars and best.count >= Config.Round.minVotes
    local votes = best and best.count or 0
    for _, c in pairs(shown) do c.votes, c.count = {}, 0 end -- the next round begins here, before the database is asked
    if win then last = { name = best.name, label = best.label } end
    publish()
    for _, c in ipairs(voted) do
        local id = onlineAs(c.cid)
        if id then M.points(id, Config.Points.show + (win and c == best and Config.Points.best or 0)) end
    end
    if not win then
        if cars > 0 then M.tellAll('hall', 'round_none', 'info') end
        return
    end
    M.tellAll(nil, 'round_won', 'success', best.name, best.label, votes)
    local recent = MySQL.scalar.await('SELECT COUNT(*) FROM rsg_carmeet_winners WHERE citizenid = ? AND prize > 0 AND created > ?', { best.cid, os.time() - Config.Round.prizeHours * 3600 }) or 0
    local prize = recent == 0 and math.floor((tonumber(Economy.Price('fare', Config.Round.prize)) or 0) + 0.5) or 0
    MySQL.insert.await('INSERT INTO rsg_carmeet_winners (citizenid, name, vehicle, votes, prize, created) VALUES (?, ?, ?, ?, ?, ?)', { best.cid, best.name, best.label:sub(1, 60), votes, prize, os.time() })
    if prize > 0 then core:PayCharacter(best.cid, 'bank', prize, 'prize:carmeet') end
    local id = onlineAs(best.cid)
    if id then
        M.count(id, 'wins')
        M.notify(id, prize > 0 and 'you_won' or 'you_won_again', 'success', prize)
    else
        MySQL.update('UPDATE rsg_carmeet_members SET wins = wins + 1 WHERE citizenid = ?', { best.cid })
        M.forgetBoards()
    end
    M.forgetWinners()
    M.log(Config.LogWinners, 'winner', id, 'Car of the night', 'success', { { name = 'Owner', value = best.name }, { name = 'Car', value = best.label }, { name = 'Votes', value = tostring(votes) }, { name = 'Prize', value = '$' .. prize } })
end

local ending = false -- one at a time, so nobody gets the prize twice
function M.endRound()
    if ending then return end
    ending = true
    M.guard(endRound)
    ending = false
end

---------------------------------------------------------------- once a second
-- Cars in the hall whose owner has left the server would take up the places for ever. They go back to the dealership, free of charge.
local function clearAway(now)
    if not M.started('rsg-dealership') then return end
    local here = {}
    for _, id in ipairs(GetPlayers()) do
        local cid = core:GetCitizenId(tonumber(id))
        if cid then here[cid] = true end
    end
    local seen, late = {}, {}
    for _, v in ipairs(GetAllVehicles()) do
        local pos = GetEntityCoords(v)
        local owner = ZoneAt(pos) and Entity(v).state.rsg_owner
        if owner and not here[owner] then
            seen[v] = away[v] or now
            if now - seen[v] >= Config.OfflineMinutes * 60 then late[#late + 1] = { v, NetworkGetNetworkIdFromEntity(v) } end
        end
    end
    away = seen
    for _, x in ipairs(late) do
        away[x[1]] = nil
        pcall(function() exports['rsg-dealership']:SendHome(x[2]) end)
    end
end

local step = 0
function M.showTick()
    local now, changed = os.time(), false
    for i, c in pairs(shown) do
        if not alive(c) or not InBox(GetEntityCoords(c.ent), Places.hall) then
            release(i) -- a car that is somewhere else is not left locked
            changed = true
        elseif c.hood and now >= c.hood then c.hood, changed = nil, true end
    end
    if changed then publish() end
    if now >= endsAt then
        endsAt = now + Config.Round.minutes * 60
        CreateThread(M.endRound)
    end
    step = step + 1
    if step % 30 == 0 then CreateThread(function() M.guard(clearAway, now) end) end
end

function M.stopShow()
    for i in pairs(shown) do release(i) end
    GlobalState.rsg_carmeet = nil
end
publish()
