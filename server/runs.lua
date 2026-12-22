-- Supply runs: the van stands at a pickup, somebody of the team drives it back. The server makes the van, checks where it
-- is and what shape it is in, and adds the stock. One run at a time for each business and each player.
local core = exports['rsg-core']
local fail, R = Biz.fail, Config.Run
local runs, lastRun, lastPickup, nextId = Biz.runs, {}, {}, 0

local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
local function remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end
local function pedOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return ped end
end
local function send(key, r) TriggerClientEvent('rsg-business:client:run', r.src, { key = key, id = r.id, pickup = r.pickup, stage = r.stage, net = r.net }) end

local function runOf(src)
    for key, r in pairs(runs) do if r.src == src then return key, r end end
end

-- now: the player is gone, so nobody has to get out of the van first.
function Biz.endRun(key, reason, now)
    local r = runs[key]
    if not r then return end
    runs[key], lastRun[key] = nil, os.time()
    if now then return remove(r.van) end
    TriggerClientEvent('rsg-business:client:run', r.src, nil)
    if reason then Biz.notify(r.src, reason, 'warn') end
    if r.van then SetTimeout(6000, function() remove(r.van) end) end
end

Biz.action('runStart', Biz.TEAM, function(src, _, key, b, d)
    if runs[key] or runOf(src) then return fail('err_run_busy') end
    if b.stock >= Biz.capacity(b) then return fail('err_stock_full') end
    if lastRun[key] and os.time() - lastRun[key] < R.Cooldown then return fail('err_run_cooldown') end
    local options = {}
    for _, i in ipairs(Config.Businesses[key].pickups) do if i ~= lastPickup[key] then options[#options + 1] = i end end
    local pickup = options[math.random(#options)] or Config.Businesses[key].pickups[1]
    nextId = nextId + 1
    lastPickup[key] = pickup
    runs[key] = { src = src, cid = d.citizenid, name = Biz.name(d), id = nextId, pickup = pickup, stage = 'go', at = os.time() }
    send(key, runs[key])
    Biz.notify(src, 'run_started', 'info')
    return Biz.view(src, key)
end)

Callback.register('runCancel', function(src)
    local key = runOf(src)
    if not key then return fail('err_no_run') end
    Biz.endRun(key, 'run_cancelled')
    return { ok = true }
end)

-- Parked traffic is moved off the spot. False when a player's or a script's vehicle stands there.
local function clearSpot(at)
    local parked = {}
    for _, v in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(v) - vector3(at.x, at.y, at.z)) < 5.0 then
            local kind = GetEntityPopulationType(v) -- 2 to 5: made by the game itself
            if kind < 2 or kind > 5 or GetPedInVehicleSeat(v, -1) ~= 0 then return false end
            parked[#parked + 1] = v
        end
    end
    for _, v in ipairs(parked) do DeleteEntity(v) end
    return true
end

local function makeVan(key, r)
    local at = Config.Pickups[r.pickup]
    if not clearSpot(at) then r.making = nil return end -- tried again a second later
    local van = CreateVehicleServerSetter(joaat(R.Van), 'automobile', at.x, at.y, at.z + 0.8, at.w)
    local tries = 0
    while (not van or van == 0 or not DoesEntityExist(van)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not van or van == 0 or not DoesEntityExist(van) then r.making = nil return end
    if runs[key] ~= r then return remove(van) end -- ended meanwhile
    SetVehicleNumberPlateText(van, ('%s%04d'):format(R.Plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(van, 1)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(van, R.Fuel) else Entity(van).state:set('fuel', R.Fuel, true) end
    r.van, r.net = van, NetworkGetNetworkIdFromEntity(van)
    send(key, r)
end

-- Part of the load that is still whole.
function Biz.loadShare(damage)
    if damage <= R.CarefulDamage then return 1.0 end
    local lost = (damage - R.CarefulDamage) / math.max(1, R.FullDamage - R.CarefulDamage)
    return math.max(R.MinShare, 1.0 - lost * (1.0 - R.MinShare))
end

Callback.register('runDeliver', function(src, id)
    local key, r = runOf(src)
    local b = key and Biz.bars[key]
    if not b or r.id ~= id or r.stage ~= 'drive' or not r.van or not DoesEntityExist(r.van) or core:IsDead(src) then return fail('err_generic') end
    local role = Biz.role(b, core:GetCitizenId(src))
    if not role or GetPedInVehicleSeat(r.van, -1) ~= pedOf(src) then return fail('err_generic') end
    local drop = Config.Businesses[key].drop
    if #(GetEntityCoords(r.van) - drop) > R.DropRadius + 5.0 then return fail('err_generic') end
    local dist, took = flat(r.from, drop), os.time() - r.drivenAt
    if took + 1 < dist / R.MaxSpeed then
        Biz.flag(src, ('supply run %dm in %ds'):format(math.floor(dist), took), 4)
        return fail('err_generic')
    end
    local damage = math.max(0, r.body - GetVehicleBodyHealth(r.van))
    local careful = damage <= R.CarefulDamage
    local units = math.min(math.max(1, math.floor(R.Units * Biz.loadShare(damage) + 0.5)), math.max(0, Biz.capacity(b) - b.stock))
    Biz.endRun(key) -- before anything is added, so a load counts once
    b.stock = b.stock + units
    Biz.popularity(b, careful and R.PopularityCareful or R.Popularity)
    local pay = role ~= 'owner' and b.wage > 0 and b.safe >= b.wage and b.wage or 0
    b.safe = b.safe - pay
    if pay > 0 and not core:AddMoney(src, Config.PayTo, pay, 'job:bar') then b.safe, pay = b.safe + pay, 0 end
    Biz.save(b)
    Biz.notify(src, careful and 'run_done' or 'run_done_damaged', 'success', units)
    if pay > 0 then Biz.notify(src, 'run_paid', 'success', pay) end
    if Config.Reputation then Biz.reputation(src, Config.Reputation.run + (careful and Config.Reputation.careful or 0)) end
    Biz.note(key, r.name, 'run', units)
    Biz.log(Config.LogRuns, 'run', src, 'Supplies delivered', 'success', key, { { name = 'Units', value = tostring(units) }, { name = 'Paid', value = '$' .. pay } })
    return { ok = true }
end)

local function tick(key, r, now)
    if core:IsDead(r.src) then return Biz.endRun(key, 'run_dead') end
    if now - r.at > R.Timeout then return Biz.endRun(key, 'run_timeout') end
    local ped = pedOf(r.src)
    if not ped then return end
    if not r.van then
        if not r.making and flat(GetEntityCoords(ped), Config.Pickups[r.pickup]) < R.SpawnDistance then
            r.making = true
            CreateThread(function() makeVan(key, r) end)
        end
        return
    end
    if not DoesEntityExist(r.van) then return Biz.endRun(key, 'run_lost') end
    if r.stage == 'go' then
        if GetPedInVehicleSeat(r.van, -1) == ped then
            r.stage, r.drivenAt, r.from, r.body = 'drive', now, GetEntityCoords(r.van), 1000.0
            send(key, r)
        end
    elseif now - r.drivenAt > 5 and GetVehicleEngineHealth(r.van) <= 0 then -- only trusted once somebody's game reported it
        Biz.endRun(key, 'run_lost')
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for key in pairs(runs) do list[#list + 1] = key end
        for _, key in ipairs(list) do
            if runs[key] then
                local ok, err = pcall(tick, key, runs[key], now)
                if not ok then print(('^1[rsg-business] run: %s^0'):format(tostring(err))) end
            end
        end
    end
end)

local function gone(src)
    local key = runOf(src)
    if key then Biz.endRun(key, nil, true) end
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, r in pairs(runs) do remove(r.van) end
end)
