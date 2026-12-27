-- The chop shop. The server owns all of it: which car is taken, which parts are still on it, who carries what, and what is paid.
-- Only cars of the game's own traffic are taken. Everything a script made, so every car a player owns, is refused.
local core = exports['rsg-core']
local inv = exports['rsg-inventory']
local job = nil       -- the car in the bay: { id, veh, net, parts = { [id] = { state, by, at } }, left, good, cid, src, at, near }. state: 'on', 'busy', 'off'
local carry = {}      -- [src] = { job, part, worth, prop }: the part in somebody's hands. worth: 0 to 1. prop: the object they hold
local owed = {}       -- [citizenid] = dollars for parts handed in and not paid yet
local cooldown = {}   -- [citizenid] = time of the last car
local street = {}     -- [entity] = true: made by the game itself as traffic or parked car
local tests = {}      -- [entity] = true: cars of the staff command
local busy = {}       -- [src] = true while a request is worked on
local leaving = nil   -- a finished car that is about to be taken away
local nextId = 0
local BAY = vector3(Config.Garage.bay.x, Config.Garage.bay.y, Config.Garage.bay.z)
local BUYER = vector3(Config.Garage.buyer.x, Config.Garage.buyer.y, Config.Garage.buyer.z)
local PIN_MS = 300    -- nobody sets a pin faster than this
local BUSY_SECONDS = 60

local blocked = {}
for _, name in ipairs(Config.BlockedJobs) do blocked[name] = true end

local function fail(err, arg) return { ok = false, err = err, arg = arg } end
local function notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'car' }) end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end
local function log(on, event, src, title, level, fields)
    if on then core:Log('chopshop', event, { src = src, title = title, level = level, fields = fields }) end
end
local function police()
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if jobOf(id) == Config.Police.job then list[#list + 1] = id end
    end
    return list
end
local function remove(veh) if veh and DoesEntityExist(veh) then DeleteEntity(veh) end end

-- Where the player is, when they are alive, in the normal world and logged in. Otherwise nil.
local function posOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not core:GetCitizenId(src) or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 then return end
    return GetEntityCoords(ped), ped
end
-- The same, on foot and this close to a place.
local function onFoot(src, place, range)
    local pos, ped = posOf(src)
    return pos ~= nil and GetVehiclePedIsIn(ped, false) == 0 and #(pos - place) <= range
end

---------------------------------------------------------------- street cars
local function ambient(ent)
    local kind = GetEntityPopulationType(ent) -- 2 to 5: made by the game itself; scripts make 7
    return kind >= 2 and kind <= 5
end
-- Remembered from the start, in case the game or a script changes the kind once a player has driven it.
AddEventHandler('entityCreated', function(ent)
    if ent and DoesEntityExist(ent) and GetEntityType(ent) == 2 and ambient(ent) then street[ent] = true end
end)
AddEventHandler('entityRemoved', function(ent) street[ent], tests[ent] = nil, nil end)

-- True when the car belongs to a player, however it was made.
local function owned(veh)
    if Entity(veh).state.rsg_owner then return true end
    if GetResourceState('rsg-dealership') ~= 'started' then return false end
    local ok, car = pcall(function() return exports['rsg-dealership']:GetSpawnedCar(NetworkGetNetworkIdFromEntity(veh)) end)
    return not ok or car ~= nil -- when in doubt nobody loses their car
end

---------------------------------------------------------------- telling the players
local function view()
    if not job then return end
    local parts = {}
    for id, p in pairs(job.parts) do parts[id] = p.state end
    return { id = job.id, net = job.net, parts = parts, left = job.left, total = job.total }
end
local function send() TriggerClientEvent('rsg-chopshop:client:car', -1, view()) end
local function sendOwn(src)
    if not core:GetCitizenId(src) then return end
    TriggerClientEvent('rsg-chopshop:client:own', src, owed[core:GetCitizenId(src)] or 0, carry[src] and carry[src].part or nil)
end

-- One request at a time for each player, and an error never leaves the player stuck.
local function guarded(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_generic') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if not ok then print(('^1[rsg-chopshop] %s failed: %s^0'):format(name, tostring(res))) return fail('err_generic') end
        return res
    end)
end

Callback.register('state', function(src)
    local cid = core:GetCitizenId(src)
    return { car = view(), owed = cid and owed[cid] or 0, part = carry[src] and carry[src].part or nil }
end)

---------------------------------------------------------------- the car
local function endJob(seconds)
    local j = job
    if not j then return end
    job = nil
    send()
    if seconds and seconds > 0 then
        leaving = j.veh
        SetTimeout(seconds * 1000, function()
            remove(j.veh)
            leaving = nil
        end)
    else remove(j.veh) end
    return j
end

local function health(v) return math.max(0.0, math.min(1.0, (tonumber(v) or 0) / 1000)) end

-- parts: which parts this car has, as only a game can see that. Never more than the list in the config.
guarded('bring', function(src, parts)
    local pos, ped = posOf(src)
    if not pos then return fail('err_generic') end
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or not DoesEntityExist(veh) or GetPedInVehicleSeat(veh, -1) ~= ped then return fail('err_driver') end
    if #(GetEntityCoords(veh) - BAY) > Config.Garage.radius + 3.0 then return fail('err_generic') end
    if blocked[jobOf(src)] then return fail('err_job') end
    if GetVehicleType(veh) ~= 'automobile' then return fail('err_kind') end
    if owned(veh) or not (tests[veh] or street[veh] or ambient(veh)) then return fail('err_owned') end
    if job or leaving then return fail('err_occupied') end -- after the question to the dealership, which takes a moment
    if not DoesEntityExist(veh) or GetVehiclePedIsIn(ped, false) ~= veh then return fail('err_driver') end
    if GetVehicleBodyHealth(veh) < Config.MinBody then return fail('err_wreck') end
    local cid, now = core:GetCitizenId(src), os.time()
    local wait = (cooldown[cid] or 0) + Config.PlayerCooldown * 60 - now
    if wait > 0 and not tests[veh] then return fail('err_cooldown', math.ceil(wait / 60)) end
    if Config.MinPolice > 0 and #police() < Config.MinPolice then return fail('err_police') end
    if type(parts) ~= 'table' then return fail('err_generic') end
    local list, count = {}, 0
    for i = 1, #Config.Parts do
        local id = parts[i]
        if type(id) == 'string' and Config.Part[id] and not list[id] then
            list[id] = { state = 'on' }
            count = count + 1
        end
    end
    if count < 4 then return fail('err_kind') end
    if not tests[veh] then cooldown[cid] = now end
    nextId = nextId + 1
    job = { id = nextId, veh = veh, net = NetworkGetNetworkIdFromEntity(veh), parts = list, left = count, total = count, cid = cid, src = src, at = now, near = now,
        good = (health(GetVehicleBodyHealth(veh)) + health(GetVehicleEngineHealth(veh))) / 2, plate = GetVehicleNumberPlateText(veh) or '', model = GetEntityModel(veh) }
    SetVehicleDoorsLocked(veh, 2)
    for _, p in ipairs(GetPlayers()) do -- everybody gets out
        p = tonumber(p)
        local other = GetPlayerPed(p)
        if p ~= src and other and other ~= 0 and GetVehiclePedIsIn(other, false) == veh then TriggerClientEvent('rsg-chopshop:client:leave', p, job.net) end
    end
    send()
    log(Config.LogCar, 'car', src, 'Car brought to the chop shop', 'info', { { name = 'Plate', value = job.plate }, { name = 'Parts', value = tostring(count) } })
    return { ok = true, net = job.net }
end)

---------------------------------------------------------------- the parts
local function report(j)
    if j.reported then return end
    j.reported = true
    for _, id in ipairs(police()) do TriggerClientEvent('rsg-chopshop:client:police', id) end
    return true
end

local function atCar(src)
    if not job or not DoesEntityExist(job.veh) or blocked[jobOf(src)] then return false end
    return onFoot(src, GetEntityCoords(job.veh), 7.0)
end

-- Whoever works on a part has it to themselves until they finish, stop, or take too long.
guarded('start', function(src, id, part)
    if not atCar(src) or job.id ~= id then return fail('err_generic') end
    local def, p = type(part) == 'string' and Config.Part[part], type(part) == 'string' and job.parts[part]
    if not def or not p or p.state ~= 'on' then return fail('err_taken') end
    if carry[src] then return fail('err_carry') end
    if def.after and job.parts[def.after] and job.parts[def.after].state ~= 'off' then return fail('err_after') end
    for _, other in pairs(job.parts) do
        if other.state == 'busy' and other.by == src then return fail('err_generic') end
    end
    p.state, p.by, p.at, p.ms = 'busy', src, os.time(), GetGameTimer()
    send()
    return { ok = true }
end)

local function letGo(src) -- parts this player was working on are free again
    if not job then return end
    for _, p in pairs(job.parts) do
        if p.state == 'busy' and p.by == src then
            p.state, p.by, p.at = 'on', nil, nil
            send()
        end
    end
end

guarded('stop', function(src)
    letGo(src)
    return { ok = true }
end)

local function carried(id) for _, c in pairs(carry) do if c.job == id then return true end end end

local function reputation(src)
    if type(Config.Reputation) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(Config.Reputation) do
            local ok, err = pcall(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_chopshop')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_chopshop') end
            end)
            if not ok then print(('^1[rsg-chopshop] reputation failed: %s^0'):format(tostring(err))) end
        end
    end)
end

-- Nothing left on the car: the crew takes the shell away and whoever brought it gets the bonus.
local function complete()
    local j = endJob(8)
    owed[j.cid] = (owed[j.cid] or 0) + Config.Bonus
    if core:GetCitizenId(j.src) == j.cid then
        notify(j.src, 'car_done', 'success', 'money', Config.Bonus)
        sendOwn(j.src)
        reputation(j.src)
        log(Config.LogDone, 'done', j.src, 'Car taken apart', 'success', { { name = 'Plate', value = j.plate }, { name = 'Parts', value = tostring(j.total) } })
    end
end

-- misses: told by the player's game. Lying about it is worth at most a few dollars a part.
guarded('finish', function(src, id, part, misses)
    if not atCar(src) or job.id ~= id then return fail('err_generic') end
    local p = type(part) == 'string' and job.parts[part]
    if not p or p.state ~= 'busy' or p.by ~= src then return fail('err_taken') end
    local kind = Config.Kinds[Config.Part[part].kind]
    if GetGameTimer() - p.ms < kind.pins * PIN_MS then return fail('err_generic') end
    misses = math.max(0, math.min(10, math.tointeger(misses) or 0))
    local worth = (1 - Config.DamageLoss / 100 * (1 - job.good)) * math.max(0.0, 1 - Config.Work.missLoss / 100 * misses)
    p.state, p.by = 'off', nil
    job.left = job.left - 1
    carry[src] = { job = job.id, part = part, worth = worth }
    local reported = not job.reported and math.random(100) <= kind.alert + misses * Config.Work.missAlert and report(job) or false
    send()
    sendOwn(src)
    return { ok = true, reported = reported }
end)

---------------------------------------------------------------- the object in the hands
local props = {}      -- [model] = true: what can be carried
for _, k in pairs(Config.Kinds) do props[joaat(k.prop) & 0xFFFFFFFF] = true end
local function isProp(ent) return DoesEntityExist(ent) and GetEntityType(ent) == 3 and props[GetEntityModel(ent) & 0xFFFFFFFF] == true end

-- The player's game deletes it itself; this is for when it could not, or has left.
local function clear(ent)
    if not ent then return end
    SetTimeout(1500, function() if isProp(ent) then DeleteEntity(ent) end end)
end

-- Only an object of the player's own game counts, so nobody can have other things deleted.
RegisterNetEvent('rsg-chopshop:server:prop', function(net)
    local src = source
    net = math.tointeger(net)
    if not net then return end
    local ent, tries = 0, 0
    while tries < 20 do -- the message can be faster than the object
        ent = NetworkGetEntityFromNetworkId(net)
        if ent and ent ~= 0 and DoesEntityExist(ent) then break end
        tries = tries + 1
        Wait(100)
    end
    if not ent or ent == 0 or not isProp(ent) or NetworkGetEntityOwner(ent) ~= src then return end
    local c = carry[src]
    if c and not c.prop then c.prop = ent elseif not c or c.prop ~= ent then clear(ent) end
end)

-- The part is gone from the player's hands. When it was the last one of the car, the car is finished.
local function empty(src)
    local c = carry[src]
    carry[src] = nil
    if c then clear(c.prop) end
    sendOwn(src)
    if c and job and job.id == c.job and job.left == 0 and not carried(job.id) then complete() end
    return c
end

guarded('hand', function(src, how)
    local c = carry[src]
    if not c or not onFoot(src, BUYER, Config.Distance + 2.5) then return fail('err_generic') end
    if blocked[jobOf(src)] then return fail('err_job') end
    local kind = Config.Kinds[Config.Part[c.part].kind]
    if how == 'scrap' then
        if not inv:CanCarryItem(src, Config.ScrapItem, kind.scrap) or not inv:AddItem(src, Config.ScrapItem, kind.scrap) then return fail('err_space') end
        notify(src, 'got_scrap', 'success', 'info', kind.scrap)
    elseif how == 'sell' then
        local cid, sum = core:GetCitizenId(src), math.max(1, math.floor(kind.price * c.worth + 0.5))
        owed[cid] = (owed[cid] or 0) + sum
        notify(src, 'part_sold', 'success', 'money', sum, owed[cid])
    else return fail('err_generic') end
    empty(src)
    return { ok = true }
end)

guarded('throw', function(src)
    if not carry[src] then return fail('err_generic') end
    empty(src)
    return { ok = true }
end)

guarded('pay', function(src)
    if not onFoot(src, BUYER, Config.Distance + 2.5) then return fail('err_generic') end
    if blocked[jobOf(src)] then return fail('err_job') end
    local cid = core:GetCitizenId(src)
    local base = owed[cid] or 0
    if base < 1 then return fail('err_nothing') end
    owed[cid] = nil -- before paying, so nothing is ever paid twice
    local sum = math.floor(Economy.Price('fare', base))
    if sum < 1 or not core:AddMoney(src, Config.PayTo, sum, 'crime:chopshop') then
        owed[cid] = base
        return fail('err_generic')
    end
    sendOwn(src)
    notify(src, 'paid', 'success', 'money', sum)
    log(Config.LogPaid, 'paid', src, 'Paid for stolen car parts', 'success', { { name = 'Paid', value = '$' .. sum } })
    return { ok = true }
end)

---------------------------------------------------------------- once a second
local function tick(now)
    for src in pairs(carry) do
        if not onFoot(src, BAY, 40.0) then
            if core:GetCitizenId(src) then notify(src, 'part_lost', 'warn') end
            empty(src)
        end
    end
    if not job then return end
    if not DoesEntityExist(job.veh) then return endJob() end
    local changed = false
    for _, p in pairs(job.parts) do
        if p.state == 'busy' and now - p.at > BUSY_SECONDS then
            p.state, p.by, p.at = 'on', nil, nil
            changed = true
        end
    end
    if changed then send() end
    for _, id in ipairs(GetPlayers()) do
        local pos = posOf(tonumber(id))
        if pos and #(pos - BAY) < 60.0 then job.near = now break end
    end
    if now - job.at > Config.CarMinutes * 60 or now - job.near > Config.AloneMinutes * 60 then
        local j = endJob()
        if core:GetCitizenId(j.src) == j.cid then notify(j.src, 'car_gone', 'warn') end
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local now = os.time()
        local ok, err = pcall(tick, now)
        if not ok then print(('^1[rsg-chopshop] %s^0'):format(tostring(err))) end
        if now % 600 == 0 then
            for cid, at in pairs(cooldown) do if now - at >= Config.PlayerCooldown * 60 then cooldown[cid] = nil end end
        end
    end
end)

---------------------------------------------------------------- staff: /chopshop [model], /chopshop stop
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local model = tostring(args[1] or 'felon'):lower()
        if model == 'stop' then
            endJob()
            for veh in pairs(tests) do remove(veh) tests[veh] = nil end
            log(Config.LogAdmin, 'admin', src, 'Chop shop cleared by staff', 'admin')
            return notify(src, 'staff_stop', 'success')
        end
        if not model:match('^[%w_]+$') or #model > 30 then return notify(src, 'usage', 'info', 'info', Config.TestCommand, Config.TestCommand) end
        local at = Config.TestSpot
        local veh, tries = CreateVehicleServerSetter(joaat(model), 'automobile', at.x, at.y, at.z, at.w), 0
        while (not veh or veh == 0 or not DoesEntityExist(veh)) and tries < 40 do Wait(50) tries = tries + 1 end
        if not veh or veh == 0 or not DoesEntityExist(veh) then return notify(src, 'usage', 'info', 'info', Config.TestCommand, Config.TestCommand) end
        tests[veh] = true
        if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(veh, 60) else Entity(veh).state:set('fuel', 60, true) end
        notify(src, 'staff_car', 'success', nil, model)
        log(Config.LogAdmin, 'admin', src, 'Chop shop test car', 'admin', { { name = 'Car', value = model } })
    end, false)
end

---------------------------------------------------------------- coming and going
local function gone(src)
    letGo(src)
    if carry[src] then empty(src) end
    busy[src] = nil
end
AddEventHandler('rsg-core:server:playerUnloaded', function(src) gone(tonumber(src)) end)
AddEventHandler('playerDropped', function() gone(tonumber(source)) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if job then remove(job.veh) end
    remove(leaving)
    for _, c in pairs(carry) do if c.prop and isProp(c.prop) then DeleteEntity(c.prop) end end
    for veh in pairs(tests) do remove(veh) end
end)

exports('IsCarHere', function(veh) return job ~= nil and veh ~= nil and job.veh == veh end) -- the car in the bay
exports('GetOwed', function(src) local cid = core:GetCitizenId(tonumber(src)) return cid and owed[cid] or 0 end)
