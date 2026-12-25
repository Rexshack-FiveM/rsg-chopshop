Config = {}

-- The chop shop of the story, in south Los Santos (interior v_chopshop). It is part of the game, so no map has to be added.
Config.Garage = {
    bay = vector4(481.3185, -1317.7887, 28.2023, 296.6),   -- where the car stands while it is taken apart
    radius = 6.0,                                          -- the car can be handed over this close to the bay
    buyer = vector4(479.905, -1314.8568, 28.2028, 170.8),  -- who buys the parts; put on the ground by itself
    model = 's_m_y_dwservice_02',
    blip = { sprite = 357, colour = 47, scale = 0.8 },     -- false for none
}
-- The doors of the garage: they are unlocked and open by themselves. { model, place }
Config.Doors = {
    { 'prop_com_gar_door_01', vector3(484.56, -1315.57, 30.2) },
    { 'v_ilev_cs_door', vector3(483.0, -1312.0, 29.0) },
}
-- The gates of the yard are taken away, as the story does when cars have to get in. false: leave them.
Config.Gates = {
    { 'prop_sc1_06_gate_l', vector3(498.7252, -1317.7551, 28.2534) },
    { 'prop_sc1_06_gate_r', vector3(494.6904, -1312.0663, 28.2534) },
}

Config.UseTarget = true      -- rsg-target for the buyer and the parts; without it prompts and keys are used
Config.Distance = 2.5        -- metres from the buyer
Config.PartDistance = 2.2    -- metres from a part

Config.PlayerCooldown = 15   -- minutes after handing over a car before the same character can bring another one
Config.CarMinutes = 20       -- the crew takes the car away after this, finished or not
Config.AloneMinutes = 3      -- and when nobody was near it for this long
Config.MinPolice = 0         -- players working as police needed before a car is taken (0: none)
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot do business here
Config.MinBody = 200         -- body health (0 to 1000) below which a car is refused as a wreck
-- Vehicle classes that do not fit or are not wanted: motorcycles, industrial, utility, cycles, boats, helicopters, planes, service,
-- military, commercial, trains and open wheel.
Config.BlockedClasses = { 8, 10, 11, 13, 14, 15, 16, 17, 19, 20, 21, 22 }

-- What a part of each kind is worth. price: dollars for a part without damage. scrap: pieces of scrap metal instead of money.
-- pins: how often E has to be pressed at the right moment. alert: percent chance that somebody hears it and calls the police.
-- prop: what the player carries. at, rot: how it is held (bone 60309, the left hand).
Config.Kinds = {
    door   = { price = 22, scrap = 3, pins = 2, alert = 4, prop = 'prop_car_door_01', at = vector3(0.025, 0.08, 0.255), rot = vector3(-145.0, 290.0, 0.0) },
    hood   = { price = 25, scrap = 3, pins = 2, alert = 4, prop = 'prop_car_bonnet_01', at = vector3(0.025, 0.08, 0.255), rot = vector3(-145.0, 290.0, 0.0) },
    trunk  = { price = 25, scrap = 3, pins = 2, alert = 4, prop = 'prop_car_bonnet_02', at = vector3(0.025, 0.08, 0.255), rot = vector3(-145.0, 290.0, 0.0) },
    wheel  = { price = 15, scrap = 2, pins = 2, alert = 4, prop = 'prop_wheel_01', at = vector3(0.025, 0.08, 0.255), rot = vector3(-145.0, 290.0, 0.0) },
    engine = { price = 90, scrap = 6, pins = 4, alert = 15, prop = 'prop_car_engine_01', at = vector3(0.025, 0.08, 0.255), rot = vector3(-145.0, 290.0, 0.0) },
}
Config.Bonus = 50            -- dollars extra for whoever brought the car, when every part was taken off
Config.DamageLoss = 50       -- percent a part is worth less on a car that came in as a complete wreck; half the damage costs half of it
Config.PayTo = 'cash'        -- 'cash' or 'bank'. rsg-economy's fare multiplier is applied on top
Config.ScrapItem = 'scrap'   -- comes with rsg-inventory; the workbench makes lockpicks from it

-- Taking a part off. Press E while the marker is in the light part of the bar, once for each pin.
Config.Work = {
    zone = 0.2,              -- width of the light part (0 to 1)
    seconds = 1.6,           -- the marker goes from one end to the other in this time
    faster = 0.88,           -- times this for every next pin
    missLoss = 20,           -- percent of its worth a part loses with every miss
    missAlert = 8,           -- percent added to the chance of an alert with every miss
}

-- The police hear about noise from the garage. Once for each car.
Config.Police = {
    job = 'police',
    blip = { sprite = 225, colour = 47, scale = 1.0 }, -- on their map; false for none
    seconds = 120,           -- how long it stays
}

-- Reputation for a car taken apart completely, for whoever brought it (needs rsg-reputation). Negative numbers take it away. false for none.
Config.Reputation = { street = 3, citizen = -3 }

Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

Config.Ace = 'rsg.admin'     -- permission for the staff command
Config.TestCommand = 'chopshop' -- /chopshop [model]: puts a car for the garage in the yard. /chopshop stop: takes the car away (false for none)
Config.TestSpot = vector4(489.1545, -1312.9886, 28.7, 116.6)

-- Discord log (rsg-core webhook channel "chopshop").
Config.LogCar = false        -- a car that was handed over
Config.LogDone = true        -- a car that was taken apart completely
Config.LogPaid = true
Config.LogAdmin = true       -- the staff command

-- The parts of a car. door: number of the door in the game. wheel, tyre: numbers of the wheel. bones: where it is. after: has to be off first.
Config.Parts = {
    { id = 'door_lf', kind = 'door', door = 0, bones = { 'door_dside_f', 'handle_dside_f' } },
    { id = 'door_rf', kind = 'door', door = 1, bones = { 'door_pside_f', 'handle_pside_f' } },
    { id = 'door_lr', kind = 'door', door = 2, bones = { 'door_dside_r', 'handle_dside_r' } },
    { id = 'door_rr', kind = 'door', door = 3, bones = { 'door_pside_r', 'handle_pside_r' } },
    { id = 'hood', kind = 'hood', door = 4, bones = { 'bonnet' } },
    { id = 'trunk', kind = 'trunk', door = 5, bones = { 'boot' } },
    { id = 'wheel_lf', kind = 'wheel', wheel = 0, tyre = 0, bones = { 'wheel_lf' } },
    { id = 'wheel_rf', kind = 'wheel', wheel = 1, tyre = 1, bones = { 'wheel_rf' } },
    { id = 'wheel_lr', kind = 'wheel', wheel = 2, tyre = 4, bones = { 'wheel_lr' } },
    { id = 'wheel_rr', kind = 'wheel', wheel = 3, tyre = 5, bones = { 'wheel_rr' } },
    { id = 'engine', kind = 'engine', after = 'hood', bones = { 'engine' } },
}
Config.Part = {}
for _, p in ipairs(Config.Parts) do Config.Part[p.id] = p end
