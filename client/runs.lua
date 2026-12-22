-- The supply run: the route to the van, the van, and the way back.
local R = Config.Run
local run, blip, blipKey

local function route(key, pos, label)
    if blipKey == key then return end
    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
    blip, blipKey = nil, key
    if not key then return end
    blip = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(blip, 1)
    SetBlipColour(blip, 5)
    SetBlipRoute(blip, true)
    SetBlipRouteColour(blip, 5)
    Client.nameBlip(blip, L(label))
end

-- The van is made by the server a little above the ground, with its engine off.
local function settle(van)
    if not NetworkHasControlOfEntity(van) or not HasCollisionLoadedAroundEntity(van) then return false end
    SetVehicleOnGroundProperly(van)
    return true
end
local function startEngine(van)
    local fuel = tonumber(Entity(van).state.fuel)
    if (fuel and fuel <= 0) or GetVehicleEngineHealth(van) <= 0 then return end
    SetVehicleNeedsToBeHotwired(van, false)
    SetVehicleUndriveable(van, false)
    SetVehicleEngineOn(van, true, false, false)
end

-- Same rule as the server, for the bar on the screen only.
local function loadPercent(van)
    local damage = math.max(0.0, 1000.0 - GetVehicleBodyHealth(van))
    if damage <= R.CarefulDamage then return 100 end
    local lost = (damage - R.CarefulDamage) / math.max(1, R.FullDamage - R.CarefulDamage)
    return math.floor(math.max(R.MinShare, 1.0 - lost * (1.0 - R.MinShare)) * 100 + 0.5)
end

local function loop(id)
    local settled, tries, nextSlow, nextTry, shown = false, 0, 0, 0, nil
    while run and run.id == id do
        local wait, now = 250, GetGameTimer()
        local def, at = Config.Businesses[run.key], Config.Pickups[run.pickup]
        local van, ped = Client.entity(run.net), PlayerPedId()
        local driver = van and GetPedInVehicleSeat(van, -1) == ped
        if now >= nextSlow then
            nextSlow = now + 250
            if van and not settled then settled = settle(van) end
            local text, percent
            if driver then
                route('drop', def.drop, 'blip_drop')
                text, percent = 'hud_drop', loadPercent(van)
            elseif run.stage == 'drive' and van then
                local p = GetEntityCoords(van)
                route(('van%d%d'):format(p.x // 20, p.y // 20), p, 'blip_van')
                text, percent = 'hud_back', loadPercent(van)
            else
                route('pickup', at, 'blip_van')
                text = 'hud_pickup'
            end
            local line = text .. (percent or '')
            if line ~= shown then
                shown = line
                Client.hud('run', { title = def.label, text = L(text), percent = percent, label = L('hud_load') })
            end
            if driver then
                if GetIsVehicleEngineRunning(van) then tries = 15 -- from now on the driver may switch it off
                elseif tries < 15 or IsControlPressed(0, 71) then tries = tries + 1 startEngine(van) end
            end
        end
        if van and not driver and #(GetEntityCoords(ped) - GetEntityCoords(van)) < 40.0 then
            wait = 0
            local p = GetEntityCoords(van)
            DrawMarker(2, p.x, p.y, p.z + 3.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.7, 0.7, 0.6, 45, 212, 191, 190, true, false, 2, false, nil, nil, false)
        elseif driver then
            local d = def.drop
            local gap = #(GetEntityCoords(van) - d)
            if gap < 80.0 then
                wait = 0
                DrawMarker(1, d.x, d.y, d.z - 0.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 6.0, 6.0, 1.2, 45, 212, 191, 120, false, false, 2, false, nil, nil, false)
                if gap < R.DropRadius then
                    if GetEntitySpeed(van) > 1.0 then
                        Client.help('help_drop')
                    elseif now >= nextTry and run.stage == 'drive' then
                        nextTry = now + 3000
                        CreateThread(function()
                            Wait(500) -- the server has to see where the van stands
                            local res = Callback.await('runDeliver', id)
                            if (not res or not res.ok) and run and run.id == id then Client.notify(res and res.err or 'err_generic', 'error') end
                        end)
                    end
                end
            end
        end
        Wait(wait)
    end
end

local function stop()
    local van, ped = run and Client.entity(run.net), PlayerPedId()
    run = nil
    route(nil)
    Client.hud('run', nil)
    if van and IsPedInVehicle(ped, van, false) then TaskLeaveVehicle(ped, van, 0) end
end

RegisterNetEvent('rsg-business:client:run', function(new)
    if not new then return stop() end
    local fresh = not run or run.id ~= new.id
    run = new
    if fresh then CreateThread(function() loop(new.id) end) end
end)

if Config.CancelCommand then
    RegisterCommand(Config.CancelCommand, function()
        local res = Callback.await('runCancel')
        if not res or not res.ok then Client.notify(res and res.err or 'err_generic', 'error') end
    end, false)
end

-- Back at the character screen: the server has already ended the run.
AddEventHandler('rsg-core:client:dataChanged', function(data) if not data and run then stop() end end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() and blip then RemoveBlip(blip) end end)
