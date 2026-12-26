-- The test track: the start of the time trial, races, checkpoints and the lent car. The server checks every checkpoint reported here.
local M = Meet
local T = Config.Track
local lobby                         -- the race this player waits for, with till = game time of the start
local mark, blipNow, blipNext       -- the checkpoint and its icons
local visit = 0
local KINDS = { trial = 'kind_trial', h2h = 'kind_h2h', dash = 'kind_dash' }

local function count(text, last) SendNUIMessage({ action = 'count', text = text, last = last }) end
local function sound(name) PlaySoundFrontend(-1, name, 'HUD_MINI_GAME_SOUNDSET', true) end
local function beep(name) PlaySoundFrontend(-1, name, 'DLC_Tuner_Car_Meet_Test_Area_Events_Sounds', false) end
local function clock(ms)
    local s = math.max(0, ms // 1000)
    return ('%d:%02d'):format(s // 60, s % 60)
end
local function blip(p, scale)
    local b = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(b, 1)
    SetBlipColour(b, 5)
    SetBlipScale(b, scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L('checkpoint'))
    EndTextCommandSetBlipName(b)
    return b
end

---------------------------------------------------------------- checkpoints
local function unmark()
    if mark then DeleteCheckpoint(mark) end
    if blipNow then RemoveBlip(blipNow) end
    if blipNext then RemoveBlip(blipNext) end
    mark, blipNow, blipNext = nil, nil, nil
end
-- One, two or three arrows, by how sharp the turn is.
local function arrows(a, b, c)
    local x, y = vector2(b.x - a.x, b.y - a.y), vector2(c.x - b.x, c.y - b.y)
    if #x < 1.0 or #y < 1.0 then return 6 end
    local turn = math.deg(math.acos(math.max(-1.0, math.min(1.0, (x.x * y.x + x.y * y.y) / (#x * #y)))))
    return turn > 80 and 8 or turn > 40 and 7 or 6
end
local function mustShow(run)
    unmark()
    local list, n = run.points, run.next
    local p = list[n]
    if not p then return end
    local after = list[n + 1] or run.kind == 'trial' and list[1] or nil
    local from, to = list[n - 1] or run.start, after or p
    local kind = after and (run.kind == 'dash' and 47 or arrows(from, p, to)) or 10
    mark = CreateCheckpoint(kind, p.x, p.y, p.z + (run.kind == 'dash' and 0.0 or 4.0), to.x, to.y, to.z, 9.0, 254, 207, 12, 170, 0)
    SetCheckpointCylinderHeight(mark, 6.0, 6.0, 9.0)
    SetCheckpointRgba2(mark, 124, 196, 245, 170)
    blipNow = blip(p, 1.1)
    if after then blipNext = blip(after, 0.6) end
end

---------------------------------------------------------------- panel
local function panel(run)
    local rows, total = {}, #run.points
    if run.kind == 'trial' then
        rows[1] = { L('checkpoint'), ('%d / %d'):format(math.min(run.next, total), total) }
        if run.laps > 0 then rows[#rows + 1] = { L('laps_done'), tostring(run.laps) } end
        if run.best > 0 then rows[#rows + 1] = { L('your_best'), run.best, 'time' } end
        if run.lastLap then rows[#rows + 1] = { L('last_lap'), run.lastLap, 'time' } end
    else
        if run.kind == 'dash' then rows[1] = { L('targets_left'), tostring(math.max(0, total - run.next + 1)) } end
        for i, x in ipairs(run.list or {}) do rows[#rows + 1] = { ('%d. %s'):format(i, x.name), run.kind == 'dash' and tostring(x.score) or ('%d / %d'):format(x.score, total), false, x.me == true } end
        if run.stake > 0 then rows[#rows + 1] = { L('pot'), '$' .. run.stake } end
    end
    M.hud({ title = L(KINDS[run.kind]), status = run.going and L('leave_hint', Config.Commands.leave or '-') or L('get_ready'), since = run.going and GetGameTimer() - run.at or nil, rows = rows, hidden = IsPauseMenuActive() })
end

---------------------------------------------------------------- the end
local function stop()
    local run = M.run
    M.run = nil
    unmark()
    if not run then return end
    count()
    if not run.going and run.veh and DoesEntityExist(run.veh) then FreezeEntityPosition(run.veh, false) end
end
function M.quit() if M.ask('quit') then stop() M.hud({}) end end

---------------------------------------------------------------- the grid
RegisterNetEvent('rsg-carmeet:client:grid', function(d)
    stop()
    M.closePage()
    local points = d.points or d.targets
    if d.kind == 'trial' then
        points = {}
        for i = 2, #Trial do points[#points + 1] = Trial[i] end
        points[#points + 1] = Trial[1]
    end
    local run = { id = d.id, kind = d.kind, points = points, start = d.pos or Trial[1], next = 1, laps = 0, best = d.best or 0, stake = d.stake or 0, veh = M.driven(), till = GetGameTimer() + d.count * 1000 }
    M.run = run
    mustShow(run)
    CreateThread(function()
        local veh = run.veh
        if not veh then return end
        if d.pos then
            SetEntityCoords(veh, d.pos.x, d.pos.y, d.pos.z, false, false, false, false)
            SetEntityHeading(veh, d.pos.w)
            SetEntityVelocity(veh, 0.0, 0.0, 0.0)
            SetVehicleOnGroundProperly(veh)
            SetGameplayCamRelativeHeading(0.0)
            Wait(200)
        end
        if M.run == run and not run.going then FreezeEntityPosition(veh, true) end
        SetVehicleEngineOn(veh, true, true, false)
    end)
    CreateThread(function()
        local shown
        while M.run == run and not run.going do
            local left = math.max(1, math.ceil((run.till - GetGameTimer()) / 1000))
            if left ~= shown then
                shown = left
                if left <= 3 then
                    beep('321')
                    count(tostring(left))
                end
                panel(run)
            end
            Wait(50)
        end
    end)
end)

---------------------------------------------------------------- under way
local function step(run)
    local p, now = run.points[run.next], GetGameTimer()
    if not p or run.wait and now < run.wait then return end
    run.wait = nil
    local veh = M.driven()
    if not veh or #(vector2(GetEntityCoords(veh)) - vector2(p.x, p.y)) >= T.radius then return end
    TriggerServerEvent('rsg-carmeet:server:pass', run.id, run.next)
    -- In a dash the server says who was first, and at the finish what the time was.
    if run.kind == 'dash' or run.next == #run.points then run.wait = now + 1000 return end
    sound('CHECKPOINT_NORMAL')
    run.next = run.next + 1
    mustShow(run)
    panel(run)
end

local function on(name, fn)
    RegisterNetEvent('rsg-carmeet:client:' .. name, function(id, ...)
        local run = M.run
        if run and run.id == id then fn(run, ...) end
    end)
end
on('go', function(run)
    run.going, run.at = true, GetGameTimer()
    if run.veh and DoesEntityExist(run.veh) then FreezeEntityPosition(run.veh, false) end
    beep('Go')
    count(L('go'), true)
    panel(run)
    CreateThread(function()
        while M.run == run do
            step(run)
            Wait(0)
        end
    end)
end)
on('back', function(run, n)
    run.wait = GetGameTimer() + 300
    if run.next == n then return end
    run.next = n
    mustShow(run)
    panel(run)
end)
on('state', function(run, d)
    run.list = d.list
    if d.current and d.current ~= run.next then
        run.next, run.wait = d.current, nil
        sound('CHECKPOINT_NORMAL')
        mustShow(run)
    end
    panel(run)
end)
on('lap', function(run, ms, best)
    run.next, run.wait, run.laps, run.lastLap, run.at = 1, nil, run.laps + 1, ms, GetGameTimer()
    if best then run.best = ms end
    sound('CHECKPOINT_PERFECT')
    if best then M.notify('lap_best', 'success') end
    mustShow(run)
    panel(run)
end)
on('over', function()
    stop()
    M.hud({})
end)
on('results', function(run, list, won)
    stop()
    sound(won and 'CHECKPOINT_PERFECT' or 'CHECKPOINT_NORMAL')
    local rows = {}
    for i, x in ipairs(list) do rows[i] = { ('%d. %s'):format(i, x.name), x.time or x.score or '', x.time ~= nil and 'time', x.me == true } end
    M.hud({ title = L(KINDS[run.kind]), status = L(won and 'you_win' or 'results'), rows = rows })
    SetTimeout(12000, function() if not M.run and not lobby then M.hud({}) end end)
end)

---------------------------------------------------------------- waiting for others
RegisterNetEvent('rsg-carmeet:client:lobby', function(o)
    lobby = o
    if o then o.till = GetGameTimer() + o.left * 1000 elseif not M.run then M.hud({}) end
end)
CreateThread(function()
    while true do
        Wait(500)
        if lobby and not M.run and M.zone then
            local ready = M.zone == 'track' and M.driven() ~= nil
            local rows = { { L('starts_in'), clock(lobby.till - GetGameTimer()) }, { L('racers'), ('%d / %d'):format(lobby.count, lobby.max) } }
            if lobby.stake > 0 then rows[3] = { L('pot'), '$' .. lobby.stake * lobby.max } end
            M.hud({ title = L(KINDS[lobby.kind]), status = L(ready and 'wait_ready' or 'wait_go'), rows = rows, hidden = IsPauseMenuActive() })
        end
    end
end)

---------------------------------------------------------------- the lent car
function M.sitIn(net)
    M.behind(function()
        local limit = GetGameTimer() + 6000
        while not NetworkDoesNetworkIdExist(net) and GetGameTimer() < limit do Wait(50) end
        local veh = NetworkDoesNetworkIdExist(net) and NetworkGetEntityFromNetworkId(net) or 0
        while veh ~= 0 and M.driven() ~= veh and GetGameTimer() < limit do
            TaskWarpPedIntoVehicle(PlayerPedId(), veh, -1)
            Wait(200)
        end
        if M.driven() ~= veh or veh == 0 then return M.notify('err_generic', 'error') end
        SetVehicleOnGroundProperly(veh)
        SetVehicleEngineOn(veh, true, true, false)
    end)
end

---------------------------------------------------------------- the start of the time trial
function M.track(on)
    visit = visit + 1
    if not on then
        lobby = nil
        if M.run then stop() M.hud({}) end
        return
    end
    local n, at = visit, Trial[1]
    CreateThread(function()
        if Config.Commands.page then M.notify('track_hint', 'info', Config.Commands.page) end
        while visit == n do
            local wait = 500
            if M.free() and not lobby then
                local pos = GetEntityCoords(PlayerPedId())
                local d = #(pos - at)
                if d < 60.0 then
                    wait = 0
                    DrawMarker(4, at.x, at.y, at.z + 1.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.0, 2.0, 2.0, 124, 196, 245, 170, true, true, 2, false, nil, nil, false)
                    if d < 8.0 and M.driven() then
                        M.prompt('prompt_trial')
                        if IsControlJustPressed(0, 38) then CreateThread(function() M.ask('trial') end) Wait(500) end
                    end
                end
            end
            Wait(wait)
        end
    end)
end
