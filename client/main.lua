-- Map icons, for sale signs, the target and the panel. The server decides everything; this only asks.
Client = { map = {}, isOpen = false }
local labels = LocaleTable()
local blips, zones, signs, npcs = {}, {}, {}, {}
local current, opening = nil, false

function Client.notify(key, kind) exports['rsg-core']:Notify({ description = L(key), type = kind or 'info', icon = 'briefcase' }) end
function Client.help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
function Client.entity(net)
    if net and NetworkDoesNetworkIdExist(net) then
        local ent = NetworkGetEntityFromNetworkId(net)
        if ent ~= 0 and DoesEntityExist(ent) then return ent end
    end
end
function Client.nameBlip(blip, text)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(blip)
end
-- One line on the screen: { title, text, percent }. Each part (run, trouble) has its own.
function Client.hud(id, data) SendNUIMessage({ action = 'hud', id = id, data = data or false }) end

local function doorOf(def) return vector3(def.npc.x, def.npc.y, def.npc.z + 1.0) end

---------------------------------------------------------------- the panel
-- Keeps push-to-talk working while the panel has the mouse: the game ignores every other control meanwhile.
local function holdControls()
    CreateThread(function()
        while Client.isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)
            if IsEntityDead(PlayerPedId()) then Client.close() end
            Wait(0)
        end
    end)
end

function Client.close()
    if not Client.isOpen then return end
    Client.isOpen, current = false, nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hide' })
end

local function open(key)
    local ped = PlayerPedId()
    if opening or Client.isOpen or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) or IsPauseMenuActive() then return end
    opening = true
    local res = Callback.await('open', { id = key })
    opening = false
    if not res or not res.ok then return Client.notify(res and res.err or 'err_generic', 'error') end
    Client.isOpen, current = true, key
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    holdControls()
    SendNUIMessage({ action = 'show', labels = labels, data = res })
end

local allowed = { open = true, buy = true, sell = true, withdraw = true, order = true, band = true, upgrade = true, wage = true, hire = true, fire = true, runStart = true, runCancel = true }
RegisterNUICallback('rpc', function(data, cb)
    if not Client.isOpen or type(data) ~= 'table' or not allowed[data.name] then return cb({ ok = false, err = 'err_generic' }) end
    local body = type(data.data) == 'table' and data.data or {}
    body.id = current -- always the business the panel was opened at
    cb(Callback.await(data.name, body) or { ok = false, err = 'err_generic' })
end)
RegisterNUICallback('close', function(_, cb) Client.close() cb({}) end)
-- While a text box has the cursor the game gets no keys, so typing digits cannot use the hotbar.
RegisterNUICallback('typing', function(data, cb)
    cb({})
    if Client.isOpen then SetNuiFocusKeepInput(not (data and data.on == true)) end
end)

---------------------------------------------------------------- map icons and targets
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function drawBlips()
    for _, b in ipairs(blips) do if DoesBlipExist(b) then RemoveBlip(b) end end
    blips = {}
    if not Config.Blip then return end
    for key, def in pairs(Config.Businesses) do
        local m = Client.map[key] or {}
        local b = AddBlipForCoord(def.sign.x, def.sign.y, def.sign.z)
        SetBlipSprite(b, Config.Blip.sprite)
        SetBlipScale(b, Config.Blip.scale)
        SetBlipColour(b, m.role and Config.Blip.mine or m.owned and Config.Blip.other or Config.Blip.forSale)
        SetBlipAsShortRange(b, true)
        Client.nameBlip(b, m.owned and def.label or L('blip_sale', def.label))
        blips[#blips + 1] = b
    end
end

local function optionFor(key)
    return { name = 'business_' .. key, label = L('target_open', Config.Businesses[key].label), icon = 'fa-solid fa-store', distance = Config.Distance,
        onSelect = function() CreateThread(function() open(key) end) end }
end

local function removeZone(key)
    if zones[key] and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zones[key]) end
    zones[key] = nil
end

-- An invisible spot, for Config.Npc = false or when the NPC cannot be made.
local function addZone(key)
    if zones[key] or not useTarget() then return end
    zones[key] = exports['rsg-target']:addSphereZone({ coords = doorOf(Config.Businesses[key]), radius = 1.3, name = 'rsg-business:' .. key, options = { optionFor(key) } })
end

RegisterNetEvent('rsg-business:client:map', function(map)
    Client.map = type(map) == 'table' and map or {}
    drawBlips()
end)

---------------------------------------------------------------- for sale signs, seen by this player only
function Client.model(model)
    if not IsModelInCdimage(model) then return false end
    RequestModel(model)
    local tries = 0
    while not HasModelLoaded(model) and tries < 100 do Wait(20) tries = tries + 1 end
    return HasModelLoaded(model)
end

---------------------------------------------------------------- the NPC, also seen by this player only
local function removeNpc(key)
    local n = npcs[key]
    if not n then return end
    npcs[key] = nil
    if n.target and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(n.ped, 'business_' .. key) end
    if DoesEntityExist(n.ped) then DeleteEntity(n.ped) end
end

local function makeNpc(key, def)
    local model, s = joaat(def.ped), def.npc
    if not Client.model(model) then return end
    local inside, tries = GetInteriorAtCoords(s.x, s.y, s.z + 1.0), 0
    while inside ~= 0 and not IsInteriorReady(inside) and tries < 40 do Wait(50) tries = tries + 1 end -- made too early they would not be drawn
    local ped = CreatePed(26, model, s.x, s.y, s.z, s.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    if Config.Npc.Scenario then TaskStartScenarioInPlace(ped, Config.Npc.Scenario, 0, true) end
    npcs[key] = { ped = ped }
end

CreateThread(function()
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for key, def in pairs(Config.Businesses) do
            if not Config.Npc then
                addZone(key)
            else
                local n, close = npcs[key], #(pos - doorOf(def)) < Config.Npc.Range
                if n and (not close or not DoesEntityExist(n.ped)) then removeNpc(key) n = nil end
                if close and not n then makeNpc(key, def) n = npcs[key] end
                if n then
                    removeZone(key)
                    if not n.target and useTarget() then
                        n.target = true
                        exports['rsg-target']:addLocalEntity(n.ped, optionFor(key))
                    end
                elseif close then
                    addZone(key)
                end
            end
        end
        Wait(1000)
    end
end)
-- A restarted rsg-target has forgotten everything; the loop above adds it again.
AddEventHandler('onClientResourceStart', function(res)
    if res ~= 'rsg-target' then return end
    zones = {}
    for _, n in pairs(npcs) do n.target = nil end
end)

CreateThread(function()
    if not Config.SaleSign then return end
    local model = joaat(Config.SaleSign)
    while true do
        Wait(1500)
        local pos = GetEntityCoords(PlayerPedId())
        for key, def in pairs(Config.Businesses) do
            local m = Client.map[key]
            local want = m and not m.owned and #(pos - doorOf(def)) < 100.0
            if want and not signs[key] and Client.model(model) then
                local s = def.sign
                signs[key] = CreateObject(model, s.x, s.y, s.z, false, false, false)
                SetEntityHeading(signs[key], s.w)
                PlaceObjectOnGroundProperly(signs[key])
                FreezeEntityPosition(signs[key], true)
                SetModelAsNoLongerNeeded(model)
            elseif not want and signs[key] then
                if DoesEntityExist(signs[key]) then DeleteEntity(signs[key]) end
                signs[key] = nil
            end
        end
    end
end)

---------------------------------------------------------------- start, and the marker used without rsg-target
CreateThread(function()
    local tries = 0
    local map = Callback.await('map')
    while not map and tries < 20 do Wait(2000) tries = tries + 1 map = Callback.await('map') end
    if map then Client.map = map end
    drawBlips()
    while true do
        local wait = 1000
        if not useTarget() and not Client.isOpen then
            local ped = PlayerPedId()
            local pos = GetEntityCoords(ped)
            for key, def in pairs(Config.Businesses) do
                local d = doorOf(def)
                local gap = #(pos - d)
                if gap < 20.0 and not IsPedInAnyVehicle(ped, false) then
                    wait = 0
                    DrawMarker(1, d.x, d.y, d.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.6, 45, 212, 191, 140, false, false, 2, false, nil, nil, false)
                    if gap < Config.Distance then
                        Client.help('prompt_open')
                        if IsControlJustPressed(0, 38) then open(key) end
                    end
                end
            end
        end
        Wait(wait)
    end
end)

AddEventHandler('rsg-core:client:dataChanged', function(data) if not data then Client.close() end end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    Client.close()
    for key in pairs(Config.Businesses) do removeNpc(key) removeZone(key) end
    for _, s in pairs(signs) do if DoesEntityExist(s) then DeleteEntity(s) end end
end)
