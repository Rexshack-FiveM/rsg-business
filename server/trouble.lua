-- Robberies (a thief drives off with part of the takings) and attacks (a gang goes for the stock). The first of the team to
-- arrive becomes the host: their game makes the people and drives them. Nothing can be won here, only kept, and what is at
-- stake stays in the safe until it is lost. So a client that lies gains nothing.
local core = exports['rsg-core']
local C, all, due, nextId = Config.Trouble, Biz.trouble, {}, 0
local MODELS = {}
for _, m in ipairs(C.Robbery.Cars) do MODELS[joaat(m) & 0xFFFFFFFF] = 2 end
MODELS[joaat(C.Robbery.Ped) & 0xFFFFFFFF] = 1
for _, def in pairs(Config.Businesses) do MODELS[joaat(def.gang) & 0xFFFFFFFF] = 1 end

local function signOf(key) local s = Config.Businesses[key].sign return vector3(s.x, s.y, s.z) end
local function posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped) end
end

-- The living member of the team nearest to a place.
local function nearest(b, at)
    local best, gap
    for _, src in ipairs(Biz.team(b)) do
        local pos = not core:IsDead(src) and posOf(src)
        local d = pos and #(pos - at)
        if d and (not gap or d < gap) then best, gap = src, d end
    end
    return best, gap or math.huge
end

local function info(key, t) return { key = key, id = t.id, kind = t.kind, stage = t.stage, nets = t.nets } end
local function broadcast(b, t)
    for _, src in ipairs(Biz.team(b)) do TriggerClientEvent('rsg-business:client:trouble', src, b.key, t and info(b.key, t) or nil) end
end
function Biz.troubleSync(src)
    for key, t in pairs(all) do
        local b = Biz.bars[key]
        if b and Biz.role(b, core:GetCitizenId(src)) then TriggerClientEvent('rsg-business:client:trouble', src, key, info(key, t)) end
    end
end

local function clear(t, delay)
    local ents = t.ents or {}
    t.ents, t.nets, t.host = nil, nil, nil
    local function run() for _, e in ipairs(ents) do if DoesEntityExist(e) then DeleteEntity(e) end end end
    if delay then SetTimeout(delay, run) else run() end
end

function Biz.endTrouble(key)
    local t = all[key]
    if not t then return end
    all[key] = nil
    clear(t, 15000)
    if Biz.bars[key] then broadcast(Biz.bars[key], nil) end
end

local function rest(b)
    due[b.key] = math.random(C.MinMinutes, C.MaxMinutes) * (1 + b.up_security * Config.Upgrades.security.add)
end

function Biz.startTrouble(b, kind)
    nextId = nextId + 1
    local t = { id = nextId, kind = kind, stage = 'alert', at = os.time(), tries = 0 }
    all[b.key] = t
    broadcast(b, t)
    Biz.tell(b, kind .. '_alert', 'error', Config.Businesses[b.key].label)
    Biz.log(Config.LogTrouble, 'trouble', nil, kind == 'robbery' and 'Business robbed' or 'Business attacked', 'warn', b.key)
end

-- Called every minute for every owned business.
function Biz.troubleMinute(b)
    if not C.Enabled or all[b.key] or #Biz.team(b) == 0 then return end
    if not due[b.key] then return rest(b) end
    due[b.key] = due[b.key] - 1
    if due[b.key] > 0 then return end
    local kinds = {}
    if b.safe >= C.Robbery.MinSafe then kinds[#kinds + 1] = 'robbery' end
    if b.stock >= C.Attack.MinStock then kinds[#kinds + 1] = 'attack' end
    rest(b)
    if #kinds > 0 then Biz.startTrouble(b, kinds[math.random(#kinds)]) end
end

local function won(b, t, src)
    Biz.endTrouble(b.key)
    Biz.popularity(b, C.PopularityWon)
    Biz.save(b)
    Biz.tell(b, t.kind .. '_won', 'success', Config.Businesses[b.key].label)
    if src and Config.Reputation then Biz.reputation(src, Config.Reputation.trouble) end
    Biz.note(b.key, '', t.kind .. '_won', 0)
    Biz.log(Config.LogTrouble, 'trouble', src, t.kind == 'robbery' and 'Takings recovered' or 'Attack beaten off', 'success', b.key)
end

local function lost(b, t)
    Biz.endTrouble(b.key)
    local amount
    if t.kind == 'robbery' then
        amount = math.floor(b.safe * C.Robbery.Share)
        b.safe = b.safe - amount
    else
        amount = math.min(b.stock, math.ceil(b.stock * C.Attack.Share))
        b.stock = b.stock - amount
    end
    Biz.popularity(b, -C.PopularityLost)
    Biz.save(b)
    Biz.tell(b, t.kind .. '_lost', 'error', Config.Businesses[b.key].label, amount)
    Biz.note(b.key, '', t.kind .. '_lost', amount)
    Biz.log(Config.LogTrouble, 'trouble', nil, t.kind == 'robbery' and 'Takings lost' or 'Stock lost', 'warn', b.key, { { name = 'Lost', value = tostring(amount) } })
end

-- Back to waiting for somebody to come: the host left, was knocked out or could not make the people.
local function reopen(b, t)
    if not t.nets then t.tries = t.tries + 1 end
    clear(t)
    t.stage = 'alert'
    if t.tries >= 4 then return Biz.endTrouble(b.key) end -- it does not work for anybody: nobody loses anything
    broadcast(b, t)
end

-- The host's game made the people. Only entities it owns, of the right kind and close to the business are taken.
Callback.register('troubleReady', function(src, id, nets)
    local key, t
    for k, v in pairs(all) do if v.id == id then key, t = k, v end end
    if not t or t.host ~= src or t.nets or type(nets) ~= 'table' or #nets < 1 or #nets > 10 then return false end
    local ents, list = {}, {}
    for i = 1, #nets do
        local net, ent, tries = Biz.int(nets[i], 1, 65535), 0, 0
        if not net then return false end
        repeat
            ent = NetworkGetEntityFromNetworkId(net)
            if ent and ent ~= 0 and DoesEntityExist(ent) then break end
            tries = tries + 1
            Wait(100)
        until tries > 30
        if not ent or ent == 0 or not DoesEntityExist(ent) or NetworkGetEntityOwner(ent) ~= src or #(GetEntityCoords(ent) - signOf(key)) > 350.0 then return false end
        local kind = MODELS[GetEntityModel(ent) & 0xFFFFFFFF]
        if not kind or kind ~= GetEntityType(ent) or (kind == 1 and IsPedAPlayer(ent)) then return false end
        ents[#ents + 1], list[#list + 1] = ent, net
    end
    if all[key] ~= t or t.host ~= src or t.nets then return false end
    t.ents, t.nets, t.startedAt = ents, list, os.time()
    broadcast(Biz.bars[key], t)
    return true
end)

local function active(src, id, kind)
    for key, t in pairs(all) do
        local b = t.id == id and t.kind == kind and t.nets and Biz.bars[key]
        if b and Biz.role(b, core:GetCitizenId(src)) and not core:IsDead(src) then return b, t end
    end
end

-- The thief is always the first entity.
Callback.register('troubleRecover', function(src, id)
    local b, t = active(src, id, 'robbery')
    local thief, pos = t and t.ents[1], posOf(src)
    if not thief or not pos or not DoesEntityExist(thief) or #(GetEntityCoords(thief) - pos) > 9.0 then return false end
    if GetEntityHealth(thief) > 100 and GetVehiclePedIsIn(thief, false) ~= 0 then return false end
    won(b, t, src)
    return true
end)

Callback.register('troubleCleared', function(src, id)
    local b, t = active(src, id, 'attack')
    if not b or os.time() - t.startedAt < 8 or #(posOf(src) - signOf(b.key)) > C.LeaveDistance then return false end
    for _, e in ipairs(t.ents) do if DoesEntityExist(e) and GetEntityHealth(e) > 100 then return false end end
    won(b, t, src)
    return true
end)

local function tick(key, t, now)
    local b = Biz.bars[key]
    if not b then return Biz.endTrouble(key) end
    if t.stage == 'alert' then
        if now - t.at > C.RespondSeconds then return lost(b, t) end
        local src, gap = nearest(b, signOf(key))
        if src and gap <= C.RespondDistance then
            t.stage, t.host, t.activeAt = 'active', src, now
            TriggerClientEvent('rsg-business:client:host', src, info(key, t))
        end
        return
    end
    if not GetPlayerName(t.host) or core:IsDead(t.host) or not Biz.role(b, core:GetCitizenId(t.host)) then return reopen(b, t) end
    if not t.nets then
        if now - t.activeAt > 25 then reopen(b, t) end
        return
    end
    if now - t.startedAt > C.LimitSeconds then return lost(b, t) end
    if t.kind == 'attack' then
        local _, gap = nearest(b, signOf(key))
        if gap > C.LeaveDistance then lost(b, t) end
        return
    end
    local thief = t.ents[1]
    if not DoesEntityExist(thief) then
        t.missing = (t.missing or 0) + 1
        if t.missing > 5 then lost(b, t) end
        return
    end
    t.missing = nil
    local _, gap = nearest(b, GetEntityCoords(thief))
    if gap > C.Robbery.EscapeDistance then lost(b, t) end
end

CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for key in pairs(all) do list[#list + 1] = key end
        for _, key in ipairs(list) do
            if all[key] then
                local ok, err = pcall(tick, key, all[key], now)
                if not ok then print(('^1[rsg-business] trouble: %s^0'):format(tostring(err))) end
            end
        end
    end
end)

-- Staff test: /businesstrouble <business> <robbery|attack>
RegisterCommand('businesstrouble', function(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return Biz.notify(src, 'err_access', 'error') end
    local b, kind = Biz.bars[args[1] or ''], args[2]
    if not b or all[b.key] or (kind ~= 'robbery' and kind ~= 'attack') then
        if src == 0 then print('businesstrouble <business> <robbery|attack>') else Biz.notify(src, 'err_generic', 'error') end
        return
    end
    Biz.startTrouble(b, kind)
end, false)

local function gone(src)
    for key, t in pairs(all) do if t.host == src and Biz.bars[key] then reopen(Biz.bars[key], t) end end
end
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, t in pairs(all) do clear(t) end
end)
