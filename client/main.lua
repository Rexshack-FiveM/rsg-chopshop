-- The garage: its doors, the buyer, handing a car over, the police call and the panel. The server decides everything that matters.
Chop = { car = nil, owed = 0, part = nil, busy = false } -- car: as the server sees it. part: what this player carries. busy: working on something
local npc, known                      -- the buyer, and true when rsg-target knows them
local garage, alert = nil, nil        -- map icons
local loggedIn = exports['rsg-core']:GetPlayerData() ~= nil
local panelOn, gatesHidden = false, false
local AT, BAY = Config.Garage.buyer, vector3(Config.Garage.bay.x, Config.Garage.bay.y, Config.Garage.bay.z)

function Chop.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'car' }) end
function Chop.failed(res) Chop.notify(res and res.err or 'err_generic', 'error', res and res.arg) end

function Chop.load(request, loaded, name, ms)
    local limit = GetGameTimer() + (ms or 5000)
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end

function Chop.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

function Chop.prompt(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

function Chop.near(range) return #(GetEntityCoords(PlayerPedId()) - BAY) < range end

local function blip(pos, cfg, key)
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
    return b
end
local function unblip(b) if b and DoesBlipExist(b) then RemoveBlip(b) end end

---------------------------------------------------------------- doors and gates
local function doors()
    for i, d in ipairs(Config.Doors) do
        local id = joaat('rsg_chopshop_door_' .. i)
        if not IsDoorRegisteredWithSystem(id) then AddDoorToSystem(id, joaat(d[1]), d[2].x, d[2].y, d[2].z, false, false, false) end
        DoorSystemSetAutomaticDistance(id, 12.0, false, false)
        DoorSystemSetDoorState(id, 0, false, true)
    end
end

local function gates(hide)
    if not Config.Gates or gatesHidden == hide then return end
    gatesHidden = hide
    for _, g in ipairs(Config.Gates) do
        local p = g[2]
        if hide then CreateModelHide(p.x, p.y, p.z, 1.0, joaat(g[1]), true) else RemoveModelHide(p.x, p.y, p.z, 1.0, joaat(g[1]), false) end
    end
end

---------------------------------------------------------------- the buyer. Every game has its own copy
local function removeNpc()
    if not npc then return end
    if known and GetResourceState('rsg-target') == 'started' then
        exports['rsg-target']:removeLocalEntity(npc, { 'chopshop_sell', 'chopshop_scrap', 'chopshop_pay', 'chopshop_ask' })
    end
    if DoesEntityExist(npc) then DeleteEntity(npc) end
    npc, known = nil, nil
end

local function makeNpc()
    local model = joaat(Config.Garage.model)
    if not IsModelInCdimage(model) or not Chop.load(RequestModel, HasModelLoaded, model) then return end
    local ok, z = GetGroundZFor_3dCoord(AT.x, AT.y, AT.z + 1.0, false)
    local ped = CreatePed(26, model, AT.x, AT.y, ok and z or AT.z, AT.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
    npc = ped
end

local function request(name, ...)
    if Chop.busy then return end
    Chop.busy = true
    local res = Callback.await(name, ...)
    Chop.busy = false
    if res and res.ok then return res end
    Chop.failed(res)
end

local function hand(how) if Chop.part then request('hand', how) end end
local function pay() if request('pay') then PlaySoundFrontend(-1, 'ROBBERY_MONEY_TOTAL', 'HUD_FRONTEND_CUSTOM_SOUNDSET', true) end end
local function threaded(fn, arg) return function() CreateThread(function() fn(arg) end) end end

local function addTarget()
    known = true
    local function option(name, label, icon, when, fn)
        return { name = name, label = L(label), icon = icon, distance = Config.Distance, canInteract = when, onSelect = fn }
    end
    exports['rsg-target']:addLocalEntity(npc, {
        option('chopshop_sell', 'target_sell', 'fa-solid fa-dollar-sign', function() return Chop.part ~= nil and not Chop.busy end, threaded(hand, 'sell')),
        option('chopshop_scrap', 'target_scrap', 'fa-solid fa-recycle', function() return Chop.part ~= nil and not Chop.busy end, threaded(hand, 'scrap')),
        option('chopshop_pay', 'target_pay', 'fa-solid fa-money-bill', function() return not Chop.part and Chop.owed > 0 and not Chop.busy end, threaded(pay)),
        option('chopshop_ask', 'target_ask', 'fa-solid fa-car', function() return not Chop.part and Chop.owed < 1 end, function() Chop.notify('how', 'info') end),
    })
end

CreateThread(function()
    doors()
    if Config.Garage.blip then
        garage = blip(BAY, Config.Garage.blip, 'blip_garage')
        SetBlipAsShortRange(garage, true)
    end
    while true do
        local wait = 1000
        gates(Chop.near(gatesHidden and 260.0 or 240.0))
        if npc and (not loggedIn or not Chop.near(80.0) or not DoesEntityExist(npc)) then removeNpc() end
        if loggedIn and not npc and Chop.near(60.0) then makeNpc() end
        if npc and Chop.useTarget() then
            if not known then addTarget() end
        elseif npc and not Chop.busy and #(GetEntityCoords(PlayerPedId()) - vector3(AT.x, AT.y, AT.z)) < Config.Distance + 0.5 and not IsPedInAnyVehicle(PlayerPedId(), false) then
            wait = 0
            if Chop.part then
                Chop.prompt('prompt_hand')
                if IsControlJustPressed(0, 38) then CreateThread(function() hand('sell') end)
                elseif IsControlJustPressed(0, 74) then CreateThread(function() hand('scrap') end) end
            elseif Chop.owed > 0 then
                Chop.prompt('prompt_pay')
                if IsControlJustPressed(0, 38) then CreateThread(pay) end
            else Chop.prompt('how') end
        end
        Wait(wait)
    end
end)
-- A restarted rsg-target has forgotten the buyer; the loop above adds them again.
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then known = nil end end)

---------------------------------------------------------------- handing the car over
local blockedClass = {}
for _, c in ipairs(Config.BlockedClasses) do blockedClass[c] = true end

-- The car goes to its place with its nose the way it came, so there is room on all sides.
local function park(veh, ped)
    local bay = Config.Garage.bay
    local turn = math.abs((GetEntityHeading(veh) - bay.w + 180.0) % 360.0 - 180.0) > 90.0
    DoScreenFadeOut(400)
    Wait(450)
    if DoesEntityExist(veh) then
        SetEntityAsMissionEntity(veh, true, true)
        SetVehicleEngineOn(veh, false, true, true)
        SetVehicleUndriveable(veh, true)
        SetEntityCoords(veh, bay.x, bay.y, bay.z + 0.3, false, false, false, false)
        SetEntityHeading(veh, turn and bay.w + 180.0 or bay.w)
        SetVehicleOnGroundProperly(veh)
        TaskLeaveVehicle(ped, veh, 16)
        Wait(300)
        FreezeEntityPosition(veh, true)
    end
    DoScreenFadeIn(400)
end

local function bring(veh)
    if Chop.busy then return end
    if blockedClass[GetVehicleClass(veh)] then return Chop.notify('err_kind', 'error') end
    Chop.busy = true
    local res = Callback.await('bring', Chop.partsOf(veh))
    if res and res.ok then
        local ok, err = pcall(park, veh, PlayerPedId())
        if not ok then
            DoScreenFadeIn(0)
            print(('^1[rsg-chopshop] %s^0'):format(tostring(err)))
        end
        Chop.notify('car_taken', 'success')
    else Chop.failed(res) end
    Chop.busy = false
end

CreateThread(function()
    while true do
        local wait, ped = 700, PlayerPedId()
        local veh = loggedIn and not Chop.car and GetVehiclePedIsIn(ped, false) or 0
        if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then
            local gap = #(GetEntityCoords(veh) - BAY)
            if gap < 40.0 then
                wait = 0
                DrawMarker(1, BAY.x, BAY.y, BAY.z - 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 4.0, 4.0, 0.5, 45, 212, 191, 110, false, false, 2, false, nil, nil, false)
                if gap < Config.Garage.radius and not Chop.busy then
                    Chop.prompt('prompt_bring')
                    if GetEntitySpeed(veh) < 2.0 and IsControlJustPressed(0, 38) then CreateThread(function() bring(veh) end) end
                end
            end
        end
        Wait(wait)
    end
end)

RegisterNetEvent('rsg-chopshop:client:leave', function(net)
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 and NetworkGetEntityIsNetworked(veh) and NetworkGetNetworkIdFromEntity(veh) == net then TaskLeaveVehicle(ped, veh, 16) end
end)

---------------------------------------------------------------- panel
CreateThread(function()
    while true do
        Wait(500)
        local c = Chop.car
        local show = loggedIn and not IsPauseMenuActive() and Chop.near(30.0) and (c or Chop.owed > 0 or Chop.part)
        if show then
            panelOn = true
            local d = { action = 'panel', position = Config.PanelPosition, title = L('panel_title'), rows = {},
                status = L(Chop.part and 'stage_carry' or c and 'stage_work' or 'stage_pay') }
            if Chop.part then d.rows[#d.rows + 1] = { L('panel_part'), L('part_' .. Chop.part) } end
            if c then d.rows[#d.rows + 1] = { L('panel_left'), ('%d / %d'):format(c.left, c.total) } end
            if Chop.owed > 0 then d.rows[#d.rows + 1] = { L('panel_owed'), '$' .. Chop.owed } end
            SendNUIMessage(d)
        elseif panelOn then
            panelOn = false
            SendNUIMessage({ action = 'hide' })
        end
    end
end)

---------------------------------------------------------------- from the server
RegisterNetEvent('rsg-chopshop:client:car', function(c)
    Chop.car = c
    Chop.refresh()
end)
RegisterNetEvent('rsg-chopshop:client:own', function(owed, part)
    Chop.owed, Chop.part = owed, part
    Chop.refresh()
end)

-- For the police: somebody heard noise from the garage.
RegisterNetEvent('rsg-chopshop:client:police', function()
    exports['rsg-core']:Notify({ description = L('police_alert', GetLabelText(GetNameOfZone(BAY.x, BAY.y, BAY.z))), type = 'warn', icon = 'shield' })
    if not Config.Police.blip then return end
    unblip(alert)
    local b = blip(BAY, Config.Police.blip, 'blip_police')
    alert = b
    SetTimeout(Config.Police.seconds * 1000, function()
        unblip(b)
        if alert == b then alert = nil end
    end)
end)

local function sync()
    local s = Callback.await('state')
    if not s then return end
    Chop.car, Chop.owed, Chop.part = s.car, s.owed, s.part
    Chop.refresh()
end
CreateThread(sync)

AddEventHandler('rsg-core:client:dataChanged', function(data)
    local now = data ~= nil and data ~= false
    if now == loggedIn then return end
    loggedIn = now
    if now then return CreateThread(sync) end
    Chop.owed, Chop.part = 0, nil
    Chop.refresh()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    removeNpc()
    gates(false)
    unblip(garage)
    unblip(alert)
    Chop.car, Chop.part = nil, nil
    Chop.refresh()
    if IsScreenFadedOut() then DoScreenFadeIn(0) end
end)
