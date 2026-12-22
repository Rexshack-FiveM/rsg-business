-- Robberies and attacks. The host's game makes the people; everybody of the team sees them and can help.
local C = Config.Trouble
local list = {}    -- [business] = what the server says
local blips = {}   -- [business] = blips
local hosting = {} -- [business] = id this game is running

local function clearBlips(key)
    for _, b in ipairs(blips[key] or {}) do if DoesBlipExist(b) then RemoveBlip(b) end end
    blips[key] = nil
end

local function markBusiness(key)
    clearBlips(key)
    local s = Config.Businesses[key].sign
    local b = AddBlipForCoord(s.x, s.y, s.z)
    SetBlipSprite(b, 161) -- pulsing circle
    SetBlipColour(b, 47)
    SetBlipScale(b, 1.0)
    SetBlipRoute(b, true)
    SetBlipRouteColour(b, 47)
    Client.nameBlip(b, L('blip_trouble', Config.Businesses[key].label))
    blips[key] = { b }
end

local function markPeople(key, t)
    clearBlips(key)
    blips[key] = {}
    for i, net in ipairs(t.nets) do
        local ent = Client.entity(net)
        if ent and IsEntityAPed(ent) and not IsPedDeadOrDying(ent, true) or (ent and t.kind == 'robbery' and i == 1) then
            local b = AddBlipForEntity(ent)
            SetBlipSprite(b, 1)
            SetBlipColour(b, 47)
            SetBlipScale(b, 0.7)
            Client.nameBlip(b, L(t.kind == 'robbery' and 'blip_thief' or 'blip_attacker'))
            blips[key][#blips[key] + 1] = b
        end
    end
end

---------------------------------------------------------------- everybody of the team
local function watch(key, id)
    local nextSlow, asking = 0, false
    while list[key] and list[key].id == id and list[key].nets do
        local t, wait, now = list[key], 400, GetGameTimer()
        if now >= nextSlow then
            nextSlow = now + 1500
            markPeople(key, t)
            if t.kind == 'attack' then
                local alive, seen = 0, 0
                for _, net in ipairs(t.nets) do
                    local ped = Client.entity(net)
                    if ped then
                        seen = seen + 1
                        if not IsPedDeadOrDying(ped, true) then alive = alive + 1 end
                    end
                end
                if seen > 0 then Client.hud('trouble', { title = Config.Businesses[key].label, text = L('hud_attack', alive) }) end
                if alive == 0 and hosting[key] == id then CreateThread(function() Callback.await('troubleCleared', id) end) end
            else
                Client.hud('trouble', { title = Config.Businesses[key].label, text = L('hud_robbery') })
            end
        end
        local thief = t.kind == 'robbery' and Client.entity(t.nets[1])
        if thief then
            local ped, pos = PlayerPedId(), GetEntityCoords(thief)
            local gap = #(GetEntityCoords(ped) - pos)
            if gap < 60.0 then
                wait = 0
                DrawMarker(2, pos.x, pos.y, pos.z + 1.6, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.5, 0.5, 0.4, 251, 146, 60, 200, true, false, 2, false, nil, nil, false)
                if gap < 4.0 and not IsPedInAnyVehicle(ped, false) and not IsEntityDead(ped) and (IsPedDeadOrDying(thief, true) or not IsPedInAnyVehicle(thief, false)) then
                    Client.help('help_recover')
                    if IsControlJustPressed(0, 38) and not asking then
                        asking = true
                        CreateThread(function() Callback.await('troubleRecover', id) Wait(500) asking = false end)
                    end
                end
            end
        end
        Wait(wait)
    end
end

local function changed(key, t)
    if not Config.Businesses[key] then return end
    list[key] = t
    if not t then
        clearBlips(key)
        hosting[key] = nil
        Client.hud('trouble', nil)
    elseif t.nets then
        CreateThread(function() watch(key, t.id) end)
    else
        hosting[key] = nil
        markBusiness(key)
        Client.hud('trouble', { title = Config.Businesses[key].label, text = L(t.kind == 'robbery' and 'hud_go_robbery' or 'hud_go_attack') })
    end
end
RegisterNetEvent('rsg-business:client:trouble', changed)
-- Back at the character screen: the next character may have nothing to do with it.
AddEventHandler('rsg-core:client:dataChanged', function(data)
    if data then return end
    for key in pairs(Config.Businesses) do if list[key] then changed(key, nil) end end
end)

---------------------------------------------------------------- the host
local function makePed(model, x, y, z, h)
    local ped = CreatePed(26, model, x, y, z, h, true, true)
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedMoney(ped, 0)
    return ped
end

local function netOf(ent)
    local tries = 0
    while not NetworkGetEntityIsNetworked(ent) and tries < 40 do NetworkRegisterEntityAsNetworked(ent) Wait(25) tries = tries + 1 end
    return NetworkGetNetworkIdFromEntity(ent)
end

-- The thief drives off, and runs when the car is stopped or wrecked.
local function runThief(key, id, thief, car)
    local stuck, nextTask = 0, 0
    while hosting[key] == id and DoesEntityExist(thief) and not IsPedDeadOrDying(thief, true) do
        local now, inCar = GetGameTimer(), IsPedInVehicle(thief, car, false)
        if NetworkHasControlOfEntity(thief) then
            if inCar then
                stuck = GetEntitySpeed(car) < 1.5 and stuck + 1 or 0
                if stuck > 12 or not IsVehicleDriveable(car, false) then
                    TaskLeaveVehicle(thief, car, 256)
                    Wait(1500)
                    nextTask = 0
                elseif now >= nextTask then
                    nextTask = now + 15000
                    TaskVehicleMissionPedTarget(thief, car, PlayerPedId(), 8, 32.0, 786468, 600.0, 10.0, true) -- 8: flee
                end
            elseif now >= nextTask then
                nextTask = now + 10000
                TaskSmartFleePed(thief, PlayerPedId(), 500.0, -1, false, false)
            end
        end
        Wait(500)
    end
end

local function hostRobbery(key, id)
    local s, model = Config.Businesses[key].sign, joaat(C.Robbery.Ped)
    local carModel = joaat(C.Robbery.Cars[math.random(#C.Robbery.Cars)])
    if not Client.model(model) or not Client.model(carModel) then return end
    local found, at, heading = GetClosestVehicleNodeWithHeading(s.x, s.y, s.z, 1, 3.0, 0)
    if not found then at, heading = vector3(s.x, s.y, s.z), s.w end
    local car = CreateVehicle(carModel, at.x, at.y, at.z + 0.5, heading, true, true)
    if car == 0 then return end
    SetEntityAsMissionEntity(car, true, true)
    SetVehicleOnGroundProperly(car)
    SetVehicleEngineOn(car, true, true, false)
    local thief = makePed(model, at.x, at.y, at.z + 1.0, heading)
    if not thief then DeleteEntity(car) return end
    SetPedIntoVehicle(thief, car, -1)
    SetVehicleDoorsLocked(car, 1)
    CreateThread(function() runThief(key, id, thief, car) end)
    return { thief, car }
end

local function runGang(key, id, peds)
    while hosting[key] == id do
        for _, ped in ipairs(peds) do
            if DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) and NetworkHasControlOfEntity(ped) and not IsPedInCombat(ped, 0) then
                TaskCombatPed(ped, PlayerPedId(), 0, 16)
            end
        end
        Wait(2000)
    end
end

local function hostAttack(key, id)
    local def, peds = Config.Businesses[key], {}
    local model = joaat(def.gang)
    if not Client.model(model) then return end
    local group = select(2, AddRelationshipGroup('RSG_BUSINESS_GANG')) -- so they do not fight each other
    for i = 1, math.min(C.Attack.Peds, #def.attack) do
        local a = def.attack[i]
        local ped = makePed(model, a.x, a.y, a.z + 1.0, a.w)
        if ped then
            peds[#peds + 1] = ped
            SetPedRelationshipGroupHash(ped, group)
            GiveWeaponToPed(ped, joaat(C.Attack.Weapons[math.random(#C.Attack.Weapons)]), 120, false, true)
            SetPedAccuracy(ped, C.Attack.Accuracy)
            SetPedCombatAttributes(ped, 5, true)  -- fights armed people when unarmed
            SetPedCombatAttributes(ped, 46, true) -- always fights
            SetPedFleeAttributes(ped, 0, false)
        end
    end
    if #peds == 0 then return end
    CreateThread(function() runGang(key, id, peds) end)
    return peds
end

RegisterNetEvent('rsg-business:client:host', function(t)
    local key, id = t.key, t.id
    hosting[key] = id
    local ents = (t.kind == 'robbery' and hostRobbery or hostAttack)(key, id)
    local ok = false
    if ents then
        local nets = {}
        for i, e in ipairs(ents) do nets[i] = netOf(e) end
        Wait(300)
        ok = Callback.await('troubleReady', id, nets)
    end
    if not ok then -- the server did not take them: nothing may stay behind
        if hosting[key] == id then hosting[key] = nil end
        for _, e in ipairs(ents or {}) do if DoesEntityExist(e) then DeleteEntity(e) end end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for key in pairs(blips) do clearBlips(key) end
end)
