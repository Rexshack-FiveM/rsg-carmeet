-- The hall: the organiser, the people and cars of the meet, the music, and the players' cars on show.
local M = Meet
local ents, people, visitors, linked = {}, {}, {}, {} -- people: { ped, dict, prefix }. visitors: [vehicle] = true
local inside = 0            -- counts up at every visit, so a thread of an older one stops
local shown, byNet = {}, {} -- the cars on show, as the server tells it
local frozen = {}           -- [net] = true: held in place by this game
local hoods = {}            -- [vehicle] = game time at which this game closes the bonnet again
local EMITTER = 'SE_tr_tuner_car_meet_Meet_rm_Music_0'
local ANIM = 'anim@amb@carmeet@'

---------------------------------------------------------------- loading
local function load(request, has, name)
    local limit = GetGameTimer() + 5000
    request(name)
    while not has(name) and GetGameTimer() < limit do Wait(0) end
    return has(name)
end
local function model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash) and hash or nil
end
local function keep(ent) ents[#ents + 1] = ent return ent end

-- The same numbers in every game on the same day, so all players see the same meet.
local function dice()
    local n = GetCloudTimeAsInt() // 86400
    return function(max)
        n = (n * 1103515245 + 12345) & 0x7FFFFFFF
        return (n >> 8) % max + 1
    end
end

-- Where somebody stands who looks at the car in this place: on the side of the aisle, facing the car.
local function standAt(p, aside)
    local upper = p.z > -24.3
    local aisle = upper and (p.x < -2202.0 and -2213.0 or -2193.0) or (p.x < -2162.0 and -2172.0 or -2152.0)
    local side = aisle > p.x and 1.0 or -1.0
    return vector4(p.x + side * 3.3, p.y + aside, upper and -24.26 or -25.37, side > 0 and 90.0 or 270.0)
end

---------------------------------------------------------------- building the meet
local function person(name, pos, act, letter)
    local hash = model(name)
    if not hash then return end
    local ped = keep(CreatePed(4, hash, pos.x, pos.y, pos.z, pos.w, false, false))
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    if act then
        SetPedRandomComponentVariation(ped, 0)
        local dict, prefix = ANIM .. act .. '@', (IsPedMale(ped) and 'male_' or 'female_') .. letter
        if load(RequestAnimDict, HasAnimDictLoaded, dict) then TaskPlayAnim(ped, dict, prefix .. '_base', 8.0, -8.0, -1, 1, 0.0, false, false, false) end
        people[#people + 1] = { ped = ped, dict = dict, prefix = prefix, photo = act == 'take_photos' }
        if act == 'take_photos' then
            local phone = model('prop_npc_phone')
            if phone then
                local obj = keep(CreateObject(phone, pos.x, pos.y, pos.z, false, false, false))
                AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, false, 2, true)
                SetModelAsNoLongerNeeded(phone)
            end
        end
    end
    return ped
end

local function visitorCar(name, p, roll)
    local hash = model(name)
    if not hash then return end
    local veh = keep(CreateVehicle(hash, p.x, p.y, p.z, p.w, false, false))
    SetModelAsNoLongerNeeded(hash)
    SetVehicleOnGroundProperly(veh)
    SetVehicleModKit(veh, 0)
    for _, kind in ipairs({ 0, 1, 2, 3, 4, 7, 23 }) do
        local n = GetNumVehicleMods(veh, kind)
        local pick = roll(math.max(1, n)) - 1 -- asked for every kind, so the numbers stay the same in every game
        if n > 0 then SetVehicleMod(veh, kind, pick, false) end
    end
    local one, two = roll(158) - 1, roll(158) - 1
    SetVehicleColours(veh, one, two)
    SetVehicleDirtLevel(veh, 0.0)
    SetEntityInvincible(veh, true)
    SetVehicleDoorsLocked(veh, 2)
    FreezeEntityPosition(veh, true)
    SetVehicleNumberPlateText(veh, 'CAR MEET')
    if roll(3) == 1 then SetVehicleDoorOpen(veh, 4, false, true) end
    visitors[veh] = true
    return veh
end

local function music(on)
    for i = 1, 5 do SetStaticEmitterEnabled(EMITTER .. i, on) end
    if not on then return end
    local hash = model('prop_amb_phone')
    for slot, i in pairs(Music) do
        SetEmitterRadioStation(EMITTER .. i, 'RADIO_36_AUDIOPLAYER', 0)
        if hash and not linked[i] then
            local p = Slots[slot].pos
            local obj = keep(CreateObject(hash, p.x, p.y, p.z, false, false, false))
            SetEntityCollision(obj, false, false)
            SetEntityVisible(obj, false, false)
            FreezeEntityPosition(obj, true)
            LinkStaticEmitterToEntity(EMITTER .. i, obj)
            linked[i] = obj
        end
    end
    if hash then SetModelAsNoLongerNeeded(hash) end
end

local function build(visit)
    local function here() return inside == visit end
    local mid = GetInteriorAtCoords(Places.interior.x, Places.interior.y, Places.interior.z)
    local limit = GetGameTimer() + 10000
    while here() and M.moving and GetGameTimer() < limit do Wait(100) end
    while here() and mid ~= 0 and not IsInteriorReady(mid) and GetGameTimer() < limit do Wait(100) end
    if not here() then return end
    local o = Places.organiser
    local mimi = person('ig_mimi', o) or person(Config.VisitorPeds[1], o)
    if mimi then
        TaskStartScenarioInPlace(mimi, 'WORLD_HUMAN_CLIPBOARD', 0, true)
        M.organiser(mimi)
    end
    if Config.Visitors.music then music(true) end
    local roll, spots, cars = dice(), {}, 0
    for _, s in ipairs(Slots) do
        if s.visitor and cars < Config.Visitors.cars then
            cars = cars + 1
            local name = Config.VisitorCars[roll(#Config.VisitorCars)]
            if not here() then return end
            visitorCar(name, s.pos, roll)
            spots[#spots + 1] = s.pos
            Wait(50)
        end
    end
    local acts, letters = { 'checkout_car', 'take_photos', 'checkout_car', 'listen_music' }, { 'a', 'b', 'c', 'd' }
    for i = 1, #spots > 0 and Config.Visitors.people or 0 do
        local p = spots[(i - 1) % #spots + 1]
        local round = (i - 1) // #spots
        local who, act, letter = Config.VisitorPeds[roll(#Config.VisitorPeds)], acts[roll(#acts)], letters[roll(#letters)]
        if not here() then return end
        person(who, standAt(p, (round % 2 == 0 and -0.6 or 0.9) * (1 + round // 2)), act, letter)
        Wait(50)
    end
    if not load(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, 'scr_tn_meet') then return end
    -- Now and then somebody does something else, or takes a photo.
    while here() do
        Wait(1500)
        if not here() then break end
        local x = people[math.random(math.max(1, #people))]
        if x and DoesEntityExist(x.ped) and #(GetEntityCoords(x.ped) - GetEntityCoords(PlayerPedId())) < 40.0 then
            local clip = ({ '_base', '_idle_a', '_idle_b', '_idle_c' })[math.random(4)]
            TaskPlayAnim(x.ped, x.dict, x.prefix .. clip, 4.0, -4.0, -1, 1, 0.0, false, false, false)
            if x.photo then
                Wait(600)
                if not here() then break end
                UseParticleFxAsset('scr_tn_meet')
                StartParticleFxNonLoopedOnPedBone('scr_tn_meet_phone_camera_flash', x.ped, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 28422, 1.0, false, false, false)
                PlaySoundFromEntity(-1, 'Ped_Take_Picture', x.ped, 'DLC_Tuner_Car_Meet_Scripted_Sounds', false, 0)
            end
        end
    end
    RemoveNamedPtfxAsset('scr_tn_meet')
end

---------------------------------------------------------------- looking at a car
local function modRow(veh, kind)
    local n = GetNumVehicleMods(veh, kind)
    if n <= 0 then return '-' end
    local at = GetVehicleMod(veh, kind) + 1
    return at == 0 and L('standard') or L('level_of', at, n)
end
local looking = 0
function M.look(veh)
    local c = byNet[NetworkGetEntityIsNetworked(veh) and NetworkGetNetworkIdFromEntity(veh) or 0]
    looking = looking + 1
    local n = looking
    SetVehicleModKit(veh, 0)
    M.hud({ title = c and c.label or M.name(GetEntityModel(veh)), status = c and L('car_of', c.name) or L('car_visitor'), rows = {
        { L('stat_speed'), ('%d km/h'):format(math.floor(GetVehicleEstimatedMaxSpeed(veh) * 3.6 + 0.5)) },
        { L('stat_engine'), modRow(veh, 11) }, { L('stat_brakes'), modRow(veh, 12) }, { L('stat_gearbox'), modRow(veh, 13) }, { L('stat_suspension'), modRow(veh, 15) },
        { L('stat_turbo'), L(IsToggleModOn(veh, 18) and 'yes' or 'no') }, c and { L('votes'), tostring(c.votes) } or nil } })
    SetTimeout(12000, function() if looking == n and not M.run then M.hud({}) end end)
end

local function hood(veh, open)
    if open then SetVehicleDoorOpen(veh, 4, false, false) else SetVehicleDoorShut(veh, 4, false) end
end
function M.engine(veh)
    local c = byNet[NetworkGetEntityIsNetworked(veh) and NetworkGetNetworkIdFromEntity(veh) or 0]
    if c then
        if not M.ask('engine', c.place) then return end
    elseif visitors[veh] then
        if GetVehicleDoorAngleRatio(veh, 4) < 0.1 then
            hood(veh, true)
            hoods[veh] = GetGameTimer() + Config.EngineSeconds * 1000
        end
    else return end
    M.look(veh)
    local ped, dict = PlayerPedId(), ANIM .. 'checkout_engine@'
    TaskTurnPedToFaceEntity(ped, veh, 800)
    Wait(800)
    if not load(RequestAnimDict, HasAnimDictLoaded, dict) or IsPedInAnyVehicle(ped, false) then return end
    TaskPlayAnim(ped, dict, (IsPedMale(ped) and 'male_a' or 'female_a') .. '_idle_a', 4.0, -4.0, 6000, 0, 0.0, false, false, false)
    RemoveAnimDict(dict)
end
function M.vote(place) if M.ask('vote', place) then M.notify('did_vote', 'success') end end
function M.unshow() if M.ask('unshow') then M.notify('did_unshow', 'success') end end

-- The car on show that belongs to this entity.
local function carOf(ent) return byNet[NetworkGetEntityIsNetworked(ent) and NetworkGetNetworkIdFromEntity(ent) or 0] end
local function mine(ent)
    local d = exports['rsg-core']:GetPlayerData()
    return d ~= nil and Entity(ent).state.rsg_owner == d.citizenid
end
local OPTIONS = {
    { name = 'carmeet_look', label = 'target_look', icon = 'fa-solid fa-eye', can = function(e) return carOf(e) ~= nil or visitors[e] == true end, act = function(e) M.look(e) end },
    { name = 'carmeet_engine', label = 'target_engine', icon = 'fa-solid fa-gears', can = function(e) return carOf(e) ~= nil or visitors[e] == true end, act = function(e) M.engine(e) end },
    { name = 'carmeet_vote', label = 'target_vote', icon = 'fa-solid fa-star', can = function(e) return carOf(e) ~= nil and not mine(e) end, act = function(e) local c = carOf(e) if c then M.vote(c.place) end end },
    { name = 'carmeet_unshow', label = 'target_unshow', icon = 'fa-solid fa-car-side', can = function(e) return carOf(e) ~= nil and mine(e) end, act = function() M.unshow() end },
}
local function entityOf(data) return type(data) == 'table' and data.entity or data end
local targets = false
local function setTargets(on)
    if on == targets then return end
    if on and not M.useTarget() then return end
    if on then
        local list = {}
        for i, o in ipairs(OPTIONS) do
            list[i] = { name = o.name, label = L(o.label), icon = o.icon, distance = 3.0, canInteract = function(ent) return M.zone == 'hall' and o.can(entityOf(ent)) end,
                onSelect = function(data) local ent = entityOf(data) CreateThread(function() o.act(ent) end) end }
        end
        exports['rsg-target']:addGlobalVehicle(list)
    elseif GetResourceState('rsg-target') == 'started' then
        local names = {}
        for i, o in ipairs(OPTIONS) do names[i] = o.name end
        exports['rsg-target']:removeGlobalVehicle(names)
    end
    targets = on
end
local organiser
function M.organiser(ped)
    organiser = ped
    if not M.useTarget() then return end
    exports['rsg-target']:addLocalEntity(ped, { { name = 'carmeet_page', label = L('target_page'), icon = 'fa-solid fa-clipboard-list', distance = 3.0,
        onSelect = function() CreateThread(function() M.open('meet') end) end } })
end
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then targets = false end end)

---------------------------------------------------------------- cars on show
local function read(value)
    shown, byNet = type(value) == 'table' and value.cars or {}, {}
    for _, c in ipairs(shown) do byNet[c.net] = c end
end
AddStateBagChangeHandler('rsg_carmeet', 'global', function(_, _, value) read(value) end)
read(GlobalState.rsg_carmeet)

-- Whose game looks after a car changes; whoever has it holds it still and moves the bonnet.
local function look()
    for _, c in ipairs(shown) do
        local veh = NetworkDoesNetworkIdExist(c.net) and NetworkGetEntityFromNetworkId(c.net) or 0
        if veh ~= 0 and DoesEntityExist(veh) and NetworkHasControlOfEntity(veh) and not M.moving then
            if not frozen[c.net] and GetEntitySpeed(veh) < 1.0 then
                FreezeEntityPosition(veh, true)
                frozen[c.net] = true
            end
            local open = GetVehicleDoorAngleRatio(veh, 4) > 0.1
            if c.hood ~= open then hood(veh, c.hood) end
        end
    end
    for net in pairs(frozen) do
        if not byNet[net] then
            frozen[net] = nil
            local veh = NetworkDoesNetworkIdExist(net) and NetworkGetEntityFromNetworkId(net) or 0
            if veh ~= 0 and DoesEntityExist(veh) then FreezeEntityPosition(veh, false) end
        end
    end
    -- A car that another game had frozen before it was taken off show.
    local veh = M.driven()
    if veh and not M.moving and not carOf(veh) and IsEntityPositionFrozen(veh) and not IsNuiFocused() then FreezeEntityPosition(veh, false) end
    for v, till in pairs(hoods) do
        if GetGameTimer() > till then
            hoods[v] = nil
            if DoesEntityExist(v) then hood(v, false) end
        end
    end
end

local function show(place)
    local res = M.ask('show', place)
    local veh = res and M.driven()
    if not veh then return end
    M.behind(function()
        local p = res.pos
        SetEntityCoords(veh, p.x, p.y, p.z, false, false, false, false)
        SetEntityHeading(veh, p.w)
        SetVehicleOnGroundProperly(veh)
        SetEntityVelocity(veh, 0.0, 0.0, 0.0)
        Wait(300)
        FreezeEntityPosition(veh, true)
        SetVehicleEngineOn(veh, false, false, true)
        TaskLeaveVehicle(PlayerPedId(), veh, 0)
    end)
    M.notify('did_show', 'success')
end

-- The free place this car stands on or next to.
local function freeSlot(pos)
    local used = {}
    for _, c in ipairs(shown) do used[c.place] = true end
    local best, dist = nil, 5.0
    for i, s in ipairs(Slots) do
        local d = #(vector2(pos.x, pos.y) - vector2(s.pos.x, s.pos.y))
        if d < dist and not s.visitor and not used[i] then best, dist = i, d end
    end
    return best
end

function M.hall(on)
    inside = inside + 1
    if on then
        local visit = inside
        CreateThread(function() build(visit) end)
        CreateThread(function()
            local near, lookAt = nil, 0
            while inside == visit do
                local now, ped = GetGameTimer(), PlayerPedId()
                if now >= lookAt then
                    lookAt = now + 400
                    look()
                    setTargets(true)
                    local veh = M.driven()
                    near = veh and freeSlot(GetEntityCoords(veh)) or nil
                end
                local wait, veh = 200, M.driven()
                if M.free() and veh then
                    if carOf(veh) then
                        wait = 0
                        M.prompt('prompt_unshow')
                        if IsControlJustPressed(0, 38) then CreateThread(M.unshow) Wait(500) end
                    elseif near and GetEntitySpeed(veh) < 2.0 then
                        wait = 0
                        M.prompt('prompt_show')
                        if IsControlJustPressed(0, 38) then
                            local n = near
                            CreateThread(function() show(n) end)
                            Wait(500)
                        end
                    end
                elseif M.free() and not M.useTarget() and not IsPedInAnyVehicle(ped, false) then
                    local pos = GetEntityCoords(ped)
                    if #(pos - vector3(Places.organiser.x, Places.organiser.y, Places.organiser.z)) < 2.5 then
                        wait = 0
                        M.prompt('prompt_page')
                        if IsControlJustPressed(0, 38) then CreateThread(function() M.open('meet') end) Wait(500) end
                    else
                        local best, dist
                        for _, v in ipairs(GetGamePool('CVehicle')) do
                            local d = #(GetEntityCoords(v) - pos)
                            if d < (dist or 3.5) and (carOf(v) or visitors[v]) then best, dist = v, d end
                        end
                        if best then
                            wait = 0
                            M.prompt('prompt_engine')
                            if IsControlJustPressed(0, 38) then CreateThread(function() M.engine(best) end) Wait(500) end
                        end
                    end
                end
                Wait(wait)
            end
        end)
        return
    end
    setTargets(false)
    if Config.Visitors.music then music(false) end
    if organiser and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(organiser) end
    organiser = nil
    for _, e in ipairs(ents) do if DoesEntityExist(e) then DeleteEntity(e) end end
    ents, people, visitors, linked, hoods, frozen = {}, {}, {}, {}, {}, {}
    if not M.run then M.hud({}) end
end
