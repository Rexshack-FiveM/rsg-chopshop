-- The car in the bay: finding its parts, taking them off and carrying them.
local W = Config.Work
local DICT, CLIP = 'mini@repair', 'fixing_a_ped'
local HOLD_DICT, HOLD_CLIP = 'anim@heists@box_carry@', 'idle'
local BW, BH, X, Y = 0.22, 0.022, 0.5, 0.82 -- the bar, as parts of the screen
local places, placesOf = {}, nil           -- [part] = where it is on the car. Kept, because a part that is off has no place any more
local target                               -- the car that rsg-target knows
local wheelsOff = {}                       -- wheels this game has taken off the car
local held                                 -- { obj, part }: what this player holds. Set before anything is loaded, so there is never a second one

---------------------------------------------------------------- where the parts are
local function bonePlace(veh, bones)
    local sum, n = vector3(0.0, 0.0, 0.0), 0
    for _, name in ipairs(bones) do
        local i = GetEntityBoneIndexByName(veh, name)
        if i ~= -1 then sum, n = sum + GetWorldPositionOfEntityBone(veh, i), n + 1 end
    end
    if n == 0 then return end
    local at = sum / n -- between the hinge and the handle for a door
    return GetOffsetFromEntityGivenWorldCoords(veh, at.x, at.y, at.z)
end

local function has(veh, def)
    if def.kind == 'engine' then return true end
    if GetEntityBoneIndexByName(veh, def.bones[1]) == -1 then return false end
    if def.door then return GetIsDoorValid(veh, def.door) and not IsVehicleDoorDamaged(veh, def.door) end
    return true
end

-- The ids of the parts this car has.
function Chop.partsOf(veh)
    local list = {}
    for _, def in ipairs(Config.Parts) do if has(veh, def) then list[#list + 1] = def.id end end
    return list
end

local function measure(veh)
    places, placesOf = {}, Chop.car.id
    local mn, mx = GetModelDimensions(GetEntityModel(veh))
    for _, def in ipairs(Config.Parts) do
        if Chop.car.parts[def.id] then
            places[def.id] = bonePlace(veh, def.bones) or vector3(0.0, mx.y * 0.7, (mn.z + mx.z) / 2)
        end
    end
end

local function theCar()
    local c = Chop.car
    if c and NetworkDoesNetworkIdExist(c.net) then
        local veh = NetworkGetEntityFromNetworkId(c.net)
        if veh ~= 0 and DoesEntityExist(veh) then return veh end
    end
end

local function free(def)
    local parts = Chop.car.parts
    return parts[def.id] == 'on' and not (def.after and parts[def.after] and parts[def.after] ~= 'off')
end

-- The free part nearest to a place, and how far it is from the player (height does not count).
local function nearest(veh, at)
    local best, gap
    for _, def in ipairs(Config.Parts) do
        local off = places[def.id]
        if off and free(def) then
            local d = #(GetOffsetFromEntityInWorldCoords(veh, off.x, off.y, off.z) - at)
            if not gap or d < gap then best, gap = def, d end
        end
    end
    if not best then return end
    local off, me = places[best.id], GetEntityCoords(PlayerPedId())
    local p = GetOffsetFromEntityInWorldCoords(veh, off.x, off.y, off.z)
    return best, #(vector2(p.x, p.y) - vector2(me.x, me.y))
end

local function canWork()
    local ped = PlayerPedId()
    return Chop.car and not Chop.part and not Chop.busy and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) or false
end

---------------------------------------------------------------- the bar: press E while the marker is in the light part
-- Where the marker is (0 to 1), ms after the start, when it needs `once` ms from one end to the other.
function Chop.marker(ms, once)
    local p = (ms / once) % 2
    return p > 1 and 2 - p or p
end

local function rect(from, to, h, r, g, b, a) DrawRect(X - BW / 2 + (from + to) / 2 * BW, Y, (to - from) * BW, h, r, g, b, a) end
local function text(x, y, s, scale)
    SetTextFont(4)
    SetTextScale(0.0, scale)
    SetTextColour(255, 255, 255, 230)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(s)
    EndTextCommandDisplayText(x, y)
end

-- One pin: true (hit), false (miss) or nil (stopped, or no longer at the car).
local function pin(n, of, veh, name)
    local ped, once = PlayerPedId(), W.seconds * 1000 * W.faster ^ (n - 1)
    local from = math.random() * (0.85 - W.zone) + 0.1
    local start, stood = GetGameTimer(), GetEntityCoords(ped)
    while true do
        Wait(0)
        for _, c in ipairs({ 24, 25, 140, 141, 142, 22, 23, 30, 31, 38, 47, 75 }) do DisableControlAction(0, c, true) end
        if not Chop.car or not DoesEntityExist(veh) or IsEntityDead(ped) or IsPedRagdoll(ped) or IsPauseMenuActive()
            or #(GetEntityCoords(ped) - stood) > 1.5 or GetGameTimer() - start > 12000 then return end
        local at = Chop.marker(GetGameTimer() - start, once)
        rect(-0.02, 1.02, BH * 1.6, 12, 16, 24, 220)
        rect(0, 1, BH, 51, 57, 69, 255)
        rect(from, from + W.zone, BH, 45, 212, 191, 255)
        rect(at - 0.006, at + 0.006, BH * 1.8, 255, 255, 255, 255)
        text(X, Y - 0.062, L('work_step', name, n, of), 0.42)
        text(X, Y + 0.022, L('work_keys'), 0.36)
        if IsDisabledControlJustPressed(0, 47) then return end
        if IsDisabledControlJustPressed(0, 38) and GetGameTimer() - start > 350 then return at >= from and at <= from + W.zone end
    end
end

local function work(veh, def)
    local id = Chop.car.id
    local res = Callback.await('start', id, def.id)
    if not res or not res.ok then return Chop.failed(res) end
    local ped, off, pins = PlayerPedId(), places[def.id], Config.Kinds[def.kind].pins
    local at = GetOffsetFromEntityInWorldCoords(veh, off.x, off.y, off.z)
    TaskTurnPedToFaceCoord(ped, at.x, at.y, at.z, 500)
    Wait(500)
    if Chop.load(RequestAnimDict, HasAnimDictLoaded, DICT, 3000) then
        TaskPlayAnim(ped, DICT, CLIP, 4.0, -4.0, -1, 1, 0.0, false, false, false)
        RemoveAnimDict(DICT)
    end
    local n, misses = 1, 0
    while n <= pins do
        local hit = pin(n, pins, veh, L('part_' .. def.id))
        if hit == nil then return Callback.await('stop') end
        if hit then
            n = n + 1
            PlaySoundFrontend(-1, 'TUMBLER_PIN_FALL', 'SAFE_CRACK_SOUNDSET', true)
        else
            misses = misses + 1
            PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
            Chop.notify('missed', 'warn')
        end
    end
    res = Callback.await('finish', id, def.id, misses)
    if not res or not res.ok then return Chop.failed(res) end
    if res.reported then Chop.notify('heard', 'warn') end
end

local function begin(veh, def)
    if not canWork() then return end
    Chop.busy = true
    local ok, err = pcall(work, veh, def)
    StopAnimTask(PlayerPedId(), DICT, CLIP, 2.0)
    Chop.busy = false
    if not ok then
        print(('^1[rsg-chopshop] %s^0'):format(tostring(err)))
        Callback.await('stop')
    end
    Chop.refresh()
end

---------------------------------------------------------------- carrying
-- Deleting only works while this game controls the object. With other players close by another game can have it, so keep asking.
-- The server deletes it too, a moment later.
local function discard(obj)
    if not obj or not DoesEntityExist(obj) then return end
    if NetworkHasControlOfEntity(obj) then
        SetEntityAsMissionEntity(obj, true, true)
        DeleteEntity(obj)
        if not DoesEntityExist(obj) then return end
    end
    CreateThread(function()
        local limit = GetGameTimer() + 10000
        while DoesEntityExist(obj) and GetGameTimer() < limit do
            if NetworkHasControlOfEntity(obj) then
                DetachEntity(obj, true, false)
                SetEntityAsMissionEntity(obj, true, true)
                DeleteEntity(obj)
            else NetworkRequestControlOfEntity(obj) end
            Wait(100)
        end
    end)
end

local function putDown()
    local h = held
    if not h then return end
    held = nil
    discard(h.obj)
    StopAnimTask(PlayerPedId(), HOLD_DICT, HOLD_CLIP, 2.0)
end

local function pickUp(h)
    if held ~= h then return end -- already gone again
    local part = h.part
    local kind, ped = Config.Kinds[Config.Part[part].kind], PlayerPedId()
    SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
    local model = joaat(kind.prop)
    if IsModelInCdimage(model) and Chop.load(RequestModel, HasModelLoaded, model) and held == h then
        local pos = GetEntityCoords(ped)
        local o = CreateObject(model, pos.x, pos.y, pos.z - 5.0, true, true, false)
        SetModelAsNoLongerNeeded(model)
        if o ~= 0 then
            h.obj = o
            SetEntityCollision(o, false, false)
            local a, r = kind.at, kind.rot
            AttachEntityToEntity(o, ped, GetPedBoneIndex(ped, 60309), a.x, a.y, a.z, r.x, r.y, r.z, true, true, false, false, 2, true)
            TriggerServerEvent('rsg-chopshop:server:prop', NetworkGetNetworkIdFromEntity(o))
        end
    end
    if held ~= h then return discard(h.obj) end
    Chop.load(RequestAnimDict, HasAnimDictLoaded, HOLD_DICT, 3000)
    while held == h do
        ped = PlayerPedId()
        if HasAnimDictLoaded(HOLD_DICT) and not IsEntityPlayingAnim(ped, HOLD_DICT, HOLD_CLIP, 3) then
            TaskPlayAnim(ped, HOLD_DICT, HOLD_CLIP, 6.0, -6.0, -1, 49, 0.0, false, false, false)
        end
        -- Hands full: no fighting, jumping, running or getting into a car.
        for _ = 1, 30 do
            if held ~= h then break end
            for _, c in ipairs({ 21, 22, 23, 24, 25, 37, 44, 140, 141, 142, 257, 263 }) do DisableControlAction(0, c, true) end
            if IsControlJustPressed(0, 47) and not Chop.busy then
                CreateThread(function()
                    Chop.busy = true
                    Callback.await('throw')
                    Chop.busy = false
                end)
            end
            Wait(0)
        end
    end
    RemoveAnimDict(HOLD_DICT)
end

---------------------------------------------------------------- keeping up with the server
local function forget()
    if target and GetResourceState('rsg-target') == 'started' and DoesEntityExist(target) then
        local names = {}
        for i, def in ipairs(Config.Parts) do names[i] = 'chopshop_' .. def.id end
        exports['rsg-target']:removeLocalEntity(target, names)
    end
    target = nil
end
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then target = nil end end)

local function addTarget(veh)
    forget()
    target = veh
    local options = {}
    for _, def in ipairs(Config.Parts) do
        if Chop.car.parts[def.id] then
            options[#options + 1] = { name = 'chopshop_' .. def.id, label = L('target_part', L('part_' .. def.id)), icon = 'fa-solid fa-wrench', distance = 4.0,
                offset = places[def.id], offsetSize = 1.5,
                canInteract = function(ent, _, coords)
                    if not canWork() or not coords then return false end
                    local near, gap = nearest(ent, coords)
                    return near == def and gap < Config.PartDistance
                end,
                onSelect = function() CreateThread(function() begin(veh, def) end) end }
        end
    end
    exports['rsg-target']:addLocalEntity(veh, options)
end

-- Every game takes the parts off its own picture of the car, so somebody who comes later sees the same.
local function strip(veh)
    for _, def in ipairs(Config.Parts) do
        if Chop.car.parts[def.id] == 'off' then
            if def.door then
                if not IsVehicleDoorDamaged(veh, def.door) then SetVehicleDoorBroken(veh, def.door, true) end
            elseif def.wheel and not wheelsOff[def.id] then
                wheelsOff[def.id] = true
                if not pcall(BreakOffVehicleWheel, veh, def.wheel, false, true, false, false) then SetVehicleTyreBurst(veh, def.tyre, true, 1000.0) end
            end
        end
    end
end

-- After every message from the server.
function Chop.refresh()
    if Chop.part and (not held or held.part ~= Chop.part) then
        putDown()
        local h = { part = Chop.part }
        held = h
        CreateThread(function() pickUp(h) end)
    elseif not Chop.part then putDown() end
    if not Chop.car then
        forget()
        places, placesOf, wheelsOff = {}, nil, {}
    end
end

CreateThread(function()
    while true do
        local wait, veh = 1000, theCar()
        if veh and Chop.near(60.0) then
            wait = 500
            if placesOf ~= Chop.car.id then
                wheelsOff = {}
                measure(veh)
            end
            strip(veh)
            if NetworkHasControlOfEntity(veh) then FreezeEntityPosition(veh, #(GetEntityCoords(veh) - vector3(Config.Garage.bay.x, Config.Garage.bay.y, Config.Garage.bay.z)) < 2.0) end
            if Chop.useTarget() then
                if target ~= veh then addTarget(veh) end
            elseif canWork() and Chop.near(8.0) then
                wait = 0
                local def, gap = nearest(veh, GetEntityCoords(PlayerPedId()))
                if def and gap < Config.PartDistance then
                    Chop.prompt('prompt_part', L('part_' .. def.id))
                    if IsControlJustPressed(0, 38) then CreateThread(function() begin(veh, def) end) Wait(200) end
                end
            end
        end
        Wait(wait)
    end
end)
