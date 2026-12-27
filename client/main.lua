-- The doors, the page, the panel on the screen and the rules inside. client/meet.lua: the hall. client/track.lua: the test track.
-- The server decides everything that matters.
Meet = { zone = nil, moving = false, run = nil } -- zone: 'hall', 'track' or nil. run: the race this player is in, see track.lua
local M = Meet
local page, opening = false, false
local blip, zones = nil, {}
local loggedIn = exports['rsg-core']:GetPlayerData() ~= nil
local GENERIC = { ok = false, err = 'err_generic' }

function M.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'car' }) end
function M.hud(data)
    data.action = 'hud'
    data.position = Config.PanelPosition
    SendNUIMessage(data)
end
function M.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end
function M.prompt(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
-- Asks the server; when it says no, the player hears why.
function M.ask(name, ...)
    local res = Callback.await(name, ...) or GENERIC
    if not res.ok then M.notify(res.err or 'err_generic', 'error', res.arg) end
    return res.ok and res or nil
end
function M.name(model)
    local text = GetLabelText(GetDisplayNameFromVehicleModel(model))
    return text ~= 'NULL' and text ~= '' and text or GetDisplayNameFromVehicleModel(model)
end
-- The vehicle this player drives, or nil.
function M.driven()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    return veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped and veh or nil
end
function M.free() return loggedIn and not page and not M.moving and not M.run and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(PlayerPedId()) end

---------------------------------------------------------------- going somewhere else
local function fade(out)
    if out then DoScreenFadeOut(400) else DoScreenFadeIn(600) end
    local limit = GetGameTimer() + 1500
    while GetGameTimer() < limit and (out and not IsScreenFadedOut() or not out and not IsScreenFadedIn()) do Wait(0) end
end
local function waitFor(ent, pos)
    local limit = GetGameTimer() + 8000
    while not HasCollisionLoadedAroundEntity(ent) and GetGameTimer() < limit do
        RequestCollisionAtCoord(pos.x, pos.y, pos.z)
        Wait(50)
    end
    local id = GetInteriorAtCoords(pos.x, pos.y, pos.z)
    while id ~= 0 and not IsInteriorReady(id) and GetGameTimer() < limit do Wait(50) end
end
-- Puts this player, with the vehicle they drive, at pos.
function M.move(pos)
    local ped = PlayerPedId()
    local veh = M.driven()
    local ent = veh or ped
    RequestCollisionAtCoord(pos.x, pos.y, pos.z)
    FreezeEntityPosition(ent, true)
    if veh then SetPedCoordsKeepVehicle(ped, pos.x, pos.y, pos.z + 0.5) else SetEntityCoords(ped, pos.x, pos.y, pos.z, false, false, false, false) end
    SetEntityHeading(ent, pos.w)
    waitFor(ent, pos)
    if not DoesEntityExist(ent) then return end
    if veh then
        SetEntityVelocity(veh, 0.0, 0.0, 0.0)
        SetVehicleOnGroundProperly(veh)
    end
    FreezeEntityPosition(ent, false)
    SetGameplayCamRelativeHeading(0.0)
end
-- fn runs behind a black screen; the screen always comes back.
function M.behind(fn)
    if M.moving then return end
    M.moving = true
    fade(true)
    local ok, err = pcall(fn)
    if not ok then print(('^1[rsg-carmeet] %s^0'):format(tostring(err))) end
    fade(false)
    M.moving = false
end
local function through(name)
    local veh = M.driven()
    if veh then
        local low, high = GetModelDimensions(GetEntityModel(veh))
        local max = Config.MaxSize
        if high.x - low.x > max.width or high.y - low.y > max.length or high.z - low.z > max.height then return M.notify('err_size', 'error') end
    end
    M.behind(function()
        local res = M.ask(name == 'leave' and 'leave' or 'door', name)
        if res then M.move(res.pos) end
    end)
end
-- In somebody else's car: the driver's game moves it, this one only has to load the place.
RegisterNetEvent('rsg-carmeet:client:passenger', function(pos)
    M.behind(function()
        Wait(700)
        waitFor(PlayerPedId(), pos)
    end)
end)

---------------------------------------------------------------- the page
local function closePage()
    if not page then return end
    page = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end
M.closePage = closePage

local cars -- the names of the cars that are lent; they do not change
local function open(tab)
    if opening or not M.free() then return end
    if not M.zone then -- outside it shows the way
        SetNewWaypoint(Places.outside.door.x, Places.outside.door.y)
        return M.notify('way_set', 'info')
    end
    opening = true
    local res = M.ask('page')
    opening = false
    if not res or not M.free() then return end
    if not cars then
        cars = {}
        for i, model in ipairs(Config.TestCars) do cars[i] = M.name(joaat(model)) end
    end
    local levels = {}
    for i, l in ipairs(Config.Levels) do levels[i] = { at = l.at, discount = l.discount, cars = l.cars } end
    page = true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = res, tab = tab or M.zone == 'track' and 'track' or 'meet',
        config = { cars = cars, levels = levels, points = Config.Points, daily = Config.DailyPoints, legs = Config.Track.legs, maxStake = Config.Track.maxStake, targets = Config.Track.targets,
            minCars = Config.Round.minCars, minVotes = Config.Round.minVotes } })
    CreateThread(function()
        while page do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if IsEntityDead(PlayerPedId()) or M.run or M.moving or not M.zone then closePage() end
            Wait(0)
        end
    end)
end
M.open = open

RegisterNUICallback('close', function(_, cb) cb({}) closePage() end)
RegisterNUICallback('page', function(_, cb) cb(page and Callback.await('page') or GENERIC) end)
RegisterNUICallback('boards', function(_, cb)
    local res = page and Callback.await('boards') or GENERIC
    for _, r in ipairs(res.boards and res.boards.lap or {}) do r.vehicle = r.vehicle and r.vehicle ~= 0 and M.name(r.vehicle) or nil end
    cb(res)
end)
RegisterNUICallback('testcar', function(d, cb)
    local res = page and type(d) == 'table' and Callback.await('testcar', d.car) or GENERIC
    cb({ ok = res.ok, err = res.err })
    if res.ok then
        closePage()
        M.sitIn(res.net)
    end
end)
local ASKS = { join = { 'price' }, vote = { 'place' }, unshow = {}, host = { 'kind', 'stake', 'legs' }, enter = { 'id' }, quit = {}, begin = {} }
for name, f in pairs(ASKS) do
    RegisterNUICallback(name, function(d, cb)
        if not page or type(d) ~= 'table' then return cb(GENERIC) end
        cb(Callback.await(name, d[f[1] or ''], d[f[2] or ''], d[f[3] or '']) or GENERIC)
    end)
end

---------------------------------------------------------------- the doors
local DOORS = {
    { name = 'enter', at = Places.outside.door, label = 'door_enter' },
    { name = 'exit', at = Places.inside.door, zone = 'hall', label = 'door_exit' },
    { name = 'track', at = Places.toTrack.door, zone = 'hall', label = 'door_track' },
    { name = 'hall', at = Places.toHall.door, zone = 'track', label = 'door_hall' },
}
local function makeZones()
    if next(zones) or not M.useTarget() then return end
    for i, d in ipairs(DOORS) do
        zones[i] = exports['rsg-target']:addSphereZone({ coords = vector3(d.at.x, d.at.y, d.at.z + 1.0), radius = 1.3, name = 'rsg-carmeet:' .. d.name, options = { {
            name = 'carmeet_' .. d.name, label = L(d.label), icon = 'fa-solid fa-warehouse', distance = 3.0,
            canInteract = function() return not M.moving and M.run == nil end, onSelect = function() CreateThread(function() through(d.name) end) end } } })
    end
end
local function forgetZones()
    if GetResourceState('rsg-target') == 'started' then for _, z in pairs(zones) do exports['rsg-target']:removeZone(z) end end
    zones = {}
end
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then zones = {} end end)

CreateThread(function()
    Wait(0) -- the other files of this resource come first
    if Config.Blip then
        local at = Places.outside.door
        blip = AddBlipForCoord(at.x, at.y, at.z)
        SetBlipSprite(blip, Config.Blip.sprite)
        SetBlipColour(blip, Config.Blip.colour)
        SetBlipScale(blip, Config.Blip.scale)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(L('title'))
        EndTextCommandSetBlipName(blip)
    end
    local door, lookAt = nil, 0
    while true do
        local wait, now, ped = 500, GetGameTimer(), PlayerPedId()
        if now >= lookAt then
            lookAt = now + 500
            makeZones()
            local pos = GetEntityCoords(ped)
            local zone = loggedIn and ZoneAt(pos) or nil
            if zone ~= M.zone then
                M.zone = zone
                M.hall(zone == 'hall')
                M.track(zone == 'track')
            end
            door = nil
            for _, d in ipairs(DOORS) do if d.zone == zone and #(pos - d.at) < 30.0 then door = d end end
        end
        if door and M.free() then
            wait = 0
            local at, veh = door.at, GetVehiclePedIsIn(ped, false)
            DrawMarker(1, at.x, at.y, at.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 3.0, 3.0, 1.6, 124, 196, 245, 90, false, false, 2, false, nil, nil, false)
            if #(GetEntityCoords(ped) - at) < (veh ~= 0 and 6.0 or 2.5) and (veh ~= 0 and M.driven() or veh == 0 and not M.useTarget()) then
                M.prompt('prompt_door', L(door.label))
                if IsControlJustPressed(0, 38) then
                    local name = door.name
                    CreateThread(function() through(name) end)
                    Wait(500)
                end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the rules in the hall: slowly, and no weapons
CreateThread(function()
    local slow -- the vehicle that is held back
    while true do
        Wait(300)
        local veh = M.zone == 'hall' and M.driven() or nil
        if veh ~= slow then
            if slow and DoesEntityExist(slow) then SetVehicleMaxSpeed(slow, 0.0) end -- 0 is what the car can do by itself
            if veh then SetVehicleMaxSpeed(veh, Config.HallSpeed) end
            slow = veh
        end
    end
end)
local FIGHT = { 24, 25, 69, 70, 92, 114, 140, 141, 142, 257, 263, 264 } -- shooting and hitting
CreateThread(function()
    while true do
        if M.zone == 'hall' then
            for _, c in ipairs(FIGHT) do DisableControlAction(0, c, true) end
            DisablePlayerFiring(PlayerId(), true)
            Wait(0)
        else Wait(500) end
    end
end)

---------------------------------------------------------------- commands
if Config.Commands.page then RegisterCommand(Config.Commands.page, function() open() end, false) end
if Config.Commands.leave then
    RegisterCommand(Config.Commands.leave, function()
        if M.run then return M.quit() end
        if not M.zone then return M.notify('err_not_inside', 'error') end
        if M.free() then through('leave') end
    end, false)
end

---------------------------------------------------------------- coming and going
local function clean()
    closePage()
    M.zone = nil
    M.hall(false)
    M.track(false)
    M.hud({})
end
AddEventHandler('rsg-core:client:dataChanged', function(data)
    local was = loggedIn
    loggedIn = data ~= nil and data ~= false
    if was and not loggedIn then clean() end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local veh = M.zone == 'hall' and M.driven()
    if veh then SetVehicleMaxSpeed(veh, 0.0) end
    clean()
    forgetZones()
    if blip then RemoveBlip(blip) end
    if M.moving then DoScreenFadeIn(0) end
end)
