-- The club: dancers, DJ, bouncers and customers, drinks at the bar and money thrown on stage. Every player's own game makes
-- the people, so nothing here is networked. The server says whether a show is on and takes the money.
local C, D = Config.Club, Config.Drinks
local POLE, LEAN, BOUNCER, DJ = 'mini@strip_club@pole_dance@pole_dance', 'mini@strip_club@leaning@', 'mini@strip_club@idles@bouncer@', 'mini@strip_club@idles@dj@idle_0'
local NOTE, GLASS, BOTTLE = 'prop_anim_cash_note_b', 'p_cs_shot_glass_2_s', 'p_whiskey_bottle_s'
local here         -- the club this player is at: { key, club, ents, dicts, dancers, idlers, rail, seated, zone }
local guards = {}  -- [business] = the bouncer in front of the door
local seen, ends = nil, {} -- ends[business] = game time at which the show stops
local greeted, throwing = {}, false

---------------------------------------------------------------- small helpers
local function loadDict(dict)
    if not DoesAnimDictExist(dict) then return false end
    RequestAnimDict(dict)
    local tries = 0
    while not HasAnimDictLoaded(dict) and tries < 100 do Wait(20) tries = tries + 1 end
    return HasAnimDictLoaded(dict)
end

-- Kept for as long as the player is at the club.
local function keepDict(h, dict)
    if h.dicts[dict] == nil then h.dicts[dict] = loadDict(dict) end
    return h.dicts[dict]
end

local function makePed(model, at)
    if not Client.model(joaat(model)) then return end
    local ped = CreatePed(26, joaat(model), at.x, at.y, at.z, at.w or 0.0, false, false)
    SetModelAsNoLongerNeeded(joaat(model))
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    return ped
end

local function delete(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end
local function say(ped, line) if ped and DoesEntityExist(ped) then PlayPedAmbientSpeechNative(ped, line, 'SPEECH_PARAMS_FORCE_NORMAL') end end
local function showOn(key) return ends[key] ~= nil and GetGameTimer() < ends[key] end

---------------------------------------------------------------- the people
-- Plays one of the clips after the other, in a random order. clips: { dict, clip }
local function stepIdler(h, i)
    if not DoesEntityExist(i.ped) then return end
    local c = i.now
    if c and IsEntityPlayingAnim(i.ped, c[1], c[2], 3) and GetEntityAnimCurrentTime(i.ped, c[1], c[2]) < 0.97 then return end
    if c and GetGameTimer() < i.since + 1000 then return end -- just started
    local nextClip = i.clips[math.random(#i.clips)]
    if not keepDict(h, nextClip[1]) then return end
    i.now, i.since = nextClip, GetGameTimer()
    TaskPlayAnim(i.ped, nextClip[1], nextClip[2], 4.0, -4.0, -1, 2, 0.0, false, false, false)
end

local function bouncerClips()
    return { { BOUNCER .. 'base', 'base' }, { BOUNCER .. 'base', 'base' }, { BOUNCER .. 'idle_a', 'idle_a' }, { BOUNCER .. 'idle_b', 'idle_b' }, { BOUNCER .. 'idle_c', 'idle_c' } }
end

-- One dance after the other at the same pole, each in a scene of its own.
local function stepDancer(h, d)
    if not DoesEntityExist(d.ped) then return end
    if d.scene and IsSynchronizedSceneRunning(d.scene) and GetSynchronizedScenePhase(d.scene) < 0.99 then return end
    d.dance = d.dance % 3 + 1
    local dict, p = POLE .. d.dance, d.pole
    if not keepDict(h, dict) then return end
    d.scene = CreateSynchronizedScene(p.x, p.y, p.z, 0.0, 0.0, p.w, 2)
    SetSynchronizedSceneHoldLastFrame(d.scene, true)
    TaskSynchronizedScene(d.ped, d.scene, dict, 'pd_dance_0' .. d.dance, 4.0, -4.0, 0, 0, 1000.0, 0)
end

local function setDancers(h, count)
    for i = #h.dancers, count + 1, -1 do delete(h.dancers[i].ped) h.dancers[i] = nil end
    for i = #h.dancers + 1, count do
        local models = h.club.dancers
        local ped = makePed(models[(i - 1) % #models + 1], h.club.poles[i])
        if here ~= h then return delete(ped) end
        if not ped then return end
        h.dancers[i] = { ped = ped, pole = h.club.poles[i], dance = i - 1 }
    end
end

-- Throws notes from the hand. The people at the rail go back to leaning, the player goes on.
local function throwNotes(ped, count)
    local female = not IsPedMale(ped)
    local dict, clip = LEAN .. 'toss', female and 'toss_female' or 'toss'
    if not loadDict(dict) then return end
    TaskPlayAnim(ped, dict, clip, 4.0, -4.0, -1, 2, 0.0, false, false, false)
    local notes, hasModel = {}, Client.model(joaat(NOTE))
    for i = 1, hasModel and count or 0 do
        local p = GetEntityCoords(ped)
        local note = CreateObject(joaat(NOTE), p.x, p.y, p.z, false, false, false)
        if note ~= 0 then
            SetEntityCollision(note, false, false)
            AttachEntityToEntity(note, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, (i - 1) * 0.004, 0.0, 0.0, (i - 1) * 25.0, false, false, false, false, 2, true)
            notes[#notes + 1] = note
        end
    end
    SetModelAsNoLongerNeeded(joaat(NOTE))
    local limit = GetGameTimer() + 6000
    Wait(200)
    while DoesEntityExist(ped) and GetGameTimer() < limit and IsEntityPlayingAnim(ped, dict, clip, 3) and GetEntityAnimCurrentTime(ped, dict, clip) < 0.82 do Wait(0) end
    local a = DoesEntityExist(ped) and math.rad(GetEntityHeading(ped)) or 0.0
    for _, note in ipairs(notes) do
        if DoesEntityExist(note) then
            DetachEntity(note, true, false)
            SetEntityVelocity(note, -math.sin(a) * 1.2 + math.random() * 0.6 - 0.3, math.cos(a) * 1.2 + math.random() * 0.6 - 0.3, 0.4)
        end
    end
    SetTimeout(2500, function() for _, note in ipairs(notes) do delete(note) end end)
    while DoesEntityExist(ped) and GetGameTimer() < limit and IsEntityPlayingAnim(ped, dict, clip, 3) and GetEntityAnimCurrentTime(ped, dict, clip) < 0.98 do Wait(50) end
    RemoveAnimDict(dict)
end

local function stepRail(h, r, show)
    if r.busy or not DoesEntityExist(r.ped) then return end
    local now, sex = GetGameTimer(), IsPedMale(r.ped) and '' or '_female'
    if not r.at then
        if not keepDict(h, LEAN .. 'enter') or not keepDict(h, LEAN .. 'base') then return end
        TaskPlayAnim(r.ped, LEAN .. 'enter', 'enter' .. sex, 4.0, -8.0, -1, 10, 0.0, false, false, false)
        r.at, r.leaning = now + math.random(6000, 15000), false
        r.enterUntil = now + math.max(500, math.floor(GetAnimDuration(LEAN .. 'enter', 'enter' .. sex) * 1000) - 100)
    elseif not r.leaning then
        if now < r.enterUntil then return end
        r.leaning = true
        TaskPlayAnim(r.ped, LEAN .. 'base', 'base' .. sex, 4.0, -4.0, -1, 1, 0.0, false, false, false)
    elseif now >= r.at then
        r.busy = true
        CreateThread(function()
            throwNotes(r.ped, 1)
            r.at = GetGameTimer() + (show and math.random(5000, 14000) or math.random(20000, 45000))
            r.leaning, r.enterUntil, r.busy = false, 0, false
        end)
    end
end

-- The first customers lean on the stage, the others sit down. A seat that somebody already has is left alone.
local function setCustomers(h, count)
    local rail, models = h.club.rail, h.club.customers
    local onRail = math.min(count, #rail)
    for i = #h.rail, onRail + 1, -1 do delete(h.rail[i].ped) h.rail[i] = nil end
    for i = #h.rail + 1, onRail do
        local ped = makePed(models[(i - 1) % #models + 1], rail[i])
        if here ~= h then return delete(ped) end
        if not ped then return end
        h.rail[i] = { ped = ped }
    end
    local wanted = math.min(count - onRail, #h.club.seats)
    for i = 1, #h.club.seats do
        local s = h.club.seats[i]
        if i > wanted then
            delete(h.seated[i])
            h.seated[i] = nil
        elseif not h.seated[i] and DoesScenarioExistInArea(s.x, s.y, s.z, 1.0, true) then
            local ped = makePed(models[(i + #rail - 1) % #models + 1], s)
            if here ~= h then return delete(ped) end
            if ped then
                h.seated[i] = ped
                TaskUseNearestScenarioToCoordWarp(ped, s.x, s.y, s.z, 1.0, -1)
            end
        end
    end
end

---------------------------------------------------------------- throwing money
local function tip(big)
    local h = here
    if throwing or Client.busy or not h then return end
    local ped, s = PlayerPedId(), h.club.tip
    if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then return end
    throwing = true
    local res = Callback.await('tip', { id = h.key, big = big })
    if res and res.ok then
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        SetEntityHeading(ped, s.w)
        throwNotes(ped, big and 6 or 1)
        ClearPedTasks(ped)
        exports['rsg-core']:Notify({ description = L('tipped', res.amount), type = 'success', icon = 'briefcase' })
    else
        Client.notify(res and res.err or 'err_generic', 'error')
    end
    throwing = false
end

local function addTipZone(h)
    if h.zone or not Config.Tip or not Client.useTarget() then return end
    local s = h.club.tip
    local function option(name, label, amount, big)
        return { name = name, label = L(label, amount), icon = 'fa-solid fa-money-bill', distance = 2.5, onSelect = function() CreateThread(function() tip(big) end) end }
    end
    h.zone = exports['rsg-target']:addSphereZone({ coords = vector3(s.x, s.y, s.z + 0.9), radius = 0.9, name = 'rsg-business:tip:' .. h.key,
        options = { option('business_tip', 'target_tip', Config.Tip.Small, false), option('business_tip_big', 'target_tip_big', Config.Tip.Big, true) } })
end
AddEventHandler('onClientResourceStart', function(res) if res == 'rsg-target' and here then here.zone = nil end end)

-- Without rsg-target: a marker and the E key.
CreateThread(function()
    while true do
        local wait, h = 1000, here
        if h and Config.Tip and not Client.useTarget() and not throwing and not Client.busy and not Client.isOpen then
            local s = h.club.tip
            local gap = #(GetEntityCoords(PlayerPedId()) - vector3(s.x, s.y, s.z + 1.0))
            if gap < 8.0 then
                wait = 0
                DrawMarker(1, s.x, s.y, s.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 0.3, 45, 212, 191, 140, false, false, 2, false, nil, nil, false)
                if gap < 1.3 then
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName(L('help_tip', Config.Tip.Small))
                    EndTextCommandDisplayHelp(0, false, true, -1)
                    if IsControlJustPressed(0, 38) then CreateThread(function() tip(false) end) end
                end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- arriving and leaving
local function leave()
    local h = here
    if not h then return end
    here = nil
    if h.zone and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(h.zone) end
    for _, d in ipairs(h.dancers) do delete(d.ped) end
    for _, i in ipairs(h.idlers) do delete(i.ped) end
    for _, r in ipairs(h.rail) do delete(r.ped) end
    for _, p in pairs(h.seated) do delete(p) end
    for dict, loaded in pairs(h.dicts) do if loaded then RemoveAnimDict(dict) end end
end

-- A station of rsg-nightclubs at the decks: players are the DJ there, so ours stays away.
local function playersDj(at)
    if not at or GetResourceState('rsg-nightclubs') ~= 'started' then return false end
    local ok, has = pcall(function() return exports['rsg-nightclubs']:HasBooth(vector3(at.x, at.y, at.z), 2.0) end)
    return ok and has == true
end

local function arrive(key, club, interior)
    local h = { key = key, club = club, interior = interior, dicts = {}, dancers = {}, idlers = {}, rail = {}, seated = {} }
    here = h
    local dj = {}
    for i = 1, 5 do dj[i] = { DJ .. i, 'idle_0' .. i } end
    for _, who in ipairs({ { club.dj, dj }, { club.bouncer, bouncerClips() } }) do
        local ped = who[1] and not (who[1] == club.dj and playersDj(club.dj.at)) and makePed(who[1].ped, who[1].at) or nil
        if here ~= h then return delete(ped) end
        if ped then h.idlers[#h.idlers + 1] = { ped = ped, clips = who[2], bouncer = who[1] == club.bouncer } end
    end
end

local function unlock(club)
    for _, d in ipairs(club.doors or {}) do
        local id = joaat(('rsg_business_%s_%.0f'):format(d[1], d[2].x))
        if not IsDoorRegisteredWithSystem(id) then AddDoorToSystem(id, joaat(d[1]), d[2].x, d[2].y, d[2].z, false, false, false) end
        DoorSystemSetDoorState(id, 0, false, false)
    end
end

---------------------------------------------------------------- the bouncers' rules
local warnedAt

local function offence(h, ped)
    for _, a in ipairs(h.club.stage) do
        if IsEntityInAngledArea(ped, a[1].x, a[1].y, a[1].z, a[2].x, a[2].y, a[2].z, a[3], false, false, 0) then return 'club_warn_stage' end
    end
    if IsPedArmed(ped, 7) then return 'club_warn_weapon' end
end

local function putOut(h)
    local ped, o = PlayerPedId(), h.club.out
    DoScreenFadeOut(500)
    Wait(600)
    SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
    ClearPedTasksImmediately(ped)
    SetEntityCoords(ped, o.x, o.y, o.z, false, false, false, false)
    SetEntityHeading(ped, o.w)
    Wait(700)
    DoScreenFadeIn(500)
    Client.notify('club_out', 'warn')
end

local function rules(h)
    if not C.Rules or Client.busy then return end
    local ped, now = PlayerPedId(), GetGameTimer()
    if IsEntityDead(ped) or GetInteriorFromEntity(ped) ~= h.interior or (Client.map[h.key] or {}).role then warnedAt = nil return end
    local what = offence(h, ped)
    if warnedAt and now - warnedAt > 120000 then warnedAt = nil end -- forgotten
    if not what then return end
    local player = exports['rsg-core']:GetPlayerData()
    if player and player.job and C.Exempt[player.job.name] then return end
    if not warnedAt then
        warnedAt = now
        Client.notify(what, 'warn')
        for _, i in ipairs(h.idlers) do if i.bouncer then TaskLookAtEntity(i.ped, ped, 5000, 0, 2) end end
    elseif now - warnedAt > C.Grace * 1000 then
        warnedAt = nil
        putOut(h)
    end
end

---------------------------------------------------------------- the bouncer in front of the door
local function stepGuard(key, club, pos)
    local g, at = guards[key], club.door.at
    local gap = #(pos - vector3(at.x, at.y, at.z + 1.0))
    if g and (gap > 70.0 or not DoesEntityExist(g.ped)) then
        delete(g.ped)
        for dict, loaded in pairs(g.dicts) do if loaded then RemoveAnimDict(dict) end end
        guards[key] = nil
        return
    end
    if not g then
        if gap > 60.0 then return end
        unlock(club)
        local ped = makePed(club.door.ped, at)
        if not ped then return end
        g = { ped = ped, clips = bouncerClips(), dicts = {} }
        guards[key] = g
    end
    stepIdler(g, g)
    local ped = PlayerPedId()
    if gap < 4.0 and not IsPedInAnyVehicle(ped, false) and not IsEntityDead(ped) and (not greeted[key] or GetGameTimer() - greeted[key] > 180000) then
        greeted[key] = GetGameTimer()
        TaskLookAtEntity(g.ped, ped, 4000, 0, 2)
        say(g.ped, 'BOUNCER_GREET_PLAYER_NEUTRAL')
    end
end

CreateThread(function()
    while true do
        Wait(here and 250 or 1000)
        if Client.map ~= seen then
            seen, ends = Client.map, {}
            for key, m in pairs(seen) do if m.band then ends[key] = GetGameTimer() + m.band * 1000 end end
        end
        local pos, want, inside = GetEntityCoords(PlayerPedId()), nil, 0
        for key, def in pairs(Config.Businesses) do
            local club = def.club
            if club then
                if club.door then stepGuard(key, club, pos) end
                if #(pos - club.centre) < C.Range then
                    inside = GetInteriorAtCoords(club.centre.x, club.centre.y, club.centre.z)
                    if inside == 0 or IsInteriorReady(inside) then want = key end -- made too early they would not be drawn
                end
            end
        end
        if here and here.key ~= want then leave() end
        if want and not here then arrive(want, Config.Businesses[want].club, inside) end
        local h = here
        if h then
            local show = showOn(h.key)
            if h.show ~= show then
                h.show = show
                setDancers(h, show and #h.club.poles or 1)
                setCustomers(h, show and C.ShowCustomers or C.Customers)
            end
            for _, d in ipairs(h.dancers) do stepDancer(h, d) end
            for _, i in ipairs(h.idlers) do stepIdler(h, i) end
            for _, r in ipairs(h.rail) do stepRail(h, r, show) end
            addTipZone(h)
            rules(h)
        end
    end
end)

---------------------------------------------------------------- drinks
local WORDS = { 'one', 'two', 'three', 'four' }
local WALKS = { [2] = 'move_m@drunk@slightlydrunk', [3] = 'move_m@drunk@moderatedrunk', [4] = 'move_m@drunk@verydrunk' }
local drunk, soberAt = 0, 0

local function feel(count)
    local before = drunk
    drunk = count
    soberAt = GetGameTimer() + D.WearOff * 60000
    if not D.Effects then return end
    local ped = PlayerPedId()
    if count < 2 then
        if before >= 2 then
            StopGameplayCamShaking(false)
            ResetPedMovementClipset(ped, 1.0)
        end
        return
    end
    local walk = WALKS[math.min(count, 4)]
    RequestAnimSet(walk)
    local tries = 0
    while not HasAnimSetLoaded(walk) and tries < 100 do Wait(20) tries = tries + 1 end
    if HasAnimSetLoaded(walk) then
        SetPedMovementClipset(ped, walk, 1.0)
        RemoveAnimSet(walk)
    end
    ShakeGameplayCam('DRUNK_SHAKE', (math.min(count, 4) - 1) * 0.4)
end

CreateThread(function()
    if not D then return end
    while true do
        Wait(1000)
        if drunk > 0 then
            if IsEntityDead(PlayerPedId()) then feel(0)
            elseif GetGameTimer() >= soberAt then feel(drunk - 1) end
        end
    end
end)

-- The player and the barmaid drink in one scene, as in the game itself.
local function drinkScene(key, def, count)
    local bar, word, ped, maid = def.club and def.club.bar, WORDS[(count - 1) % #WORDS + 1], PlayerPedId(), Client.npcPed(key)
    local dict = 'mini@strip_club@drink@' .. word
    if not bar or not loadDict(dict) then return end
    SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
    local scene = CreateSynchronizedScene(bar.x, bar.y, bar.z, 0.0, 0.0, bar.w, 2)
    TaskSynchronizedScene(ped, scene, dict, word .. '_player', 1.5, -1.0, 261, 0, 1000.0, 0)
    if maid then
        FreezeEntityPosition(maid, false)
        TaskSynchronizedScene(maid, scene, dict, word .. '_bartender', 2.0, -1.0, 5, 0, 1000.0, 0)
    end
    local props = {}
    for _, p in ipairs({ { GLASS, '_shot_glass' }, { BOTTLE, '_whiskey' } }) do
        if Client.model(joaat(p[1])) then
            local obj = CreateObject(joaat(p[1]), bar.x, bar.y, bar.z, false, false, false)
            SetModelAsNoLongerNeeded(joaat(p[1]))
            if obj ~= 0 then
                props[#props + 1] = obj
                SetEntityCollision(obj, false, false)
                PlaySynchronizedEntityAnim(obj, scene, word .. p[2], dict, 1000.0, -2.0, 4, 1000.0)
                ForceEntityAiAndAnimationUpdate(obj)
            end
        end
    end
    local limit = GetGameTimer() + 30000
    while GetGameTimer() < limit and IsSynchronizedSceneRunning(scene) and GetSynchronizedScenePhase(scene) < 0.98 and not IsEntityDead(ped) do Wait(50) end
    for _, obj in ipairs(props) do delete(obj) end
    if not IsEntityDead(ped) then ClearPedTasks(ped) end
    if maid and DoesEntityExist(maid) then
        local s = def.npc
        ClearPedTasksImmediately(maid)
        SetEntityCoords(maid, s.x, s.y, s.z, false, false, false, false)
        SetEntityHeading(maid, s.w)
        FreezeEntityPosition(maid, true)
        Client.idleNpc(maid, def)
    end
    RemoveAnimDict(dict)
end

function Client.drink(key)
    local ped = PlayerPedId()
    if not D or Client.busy or Client.isOpen or throwing or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then return end
    Client.busy = true
    local res = Callback.await('drink', { id = key })
    if res and res.ok then
        local ok, err = pcall(drinkScene, key, Config.Businesses[key], res.count)
        if not ok then print(('^1[rsg-business] drink: %s^0'):format(tostring(err))) end
        exports['rsg-core']:Notify({ description = L('drink_paid', res.price), type = 'success', icon = 'briefcase' })
        feel(res.count)
    else
        Client.notify(res and res.err or 'err_generic', 'error')
    end
    Client.busy = false
end

---------------------------------------------------------------- cleanup
AddEventHandler('rsg-core:client:dataChanged', function(data) if not data and D and drunk > 0 then feel(0) end end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    leave()
    for _, g in pairs(guards) do delete(g.ped) end
    if D and drunk >= 2 then feel(0) end
end)
