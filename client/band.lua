-- The band. The server says when it plays; every player's own game puts it on the stage, so nothing here is networked.
local B = Config.Band
local DRUMS, DRUM_CLIP = 'anim@scripted@freemode_npc@fix_astu_prod_drums@', 'art_ig2_drums_p1'
local STICK, KIT, MIC = 'sf_prop_sf_drum_stick_01a', 'sf_prop_sf_drum_kit_01a', 'v_ilev_fos_mic'
local EMITTER = 'SE_Script_Placed_Prop_Emitter_Boombox'
local CLUB_PROPS = { 'v_club_roc_micstd', 'prop_el_guitar_03' } -- stand where the band stands; hidden while it plays
local seen, ends = nil, {} -- ends[business] = game time at which the band stops
local show                 -- { key, ents, scene, dicts, music }

local function loadDict(dict)
    if not DoesAnimDictExist(dict) then return false end
    RequestAnimDict(dict)
    local tries = 0
    while not HasAnimDictLoaded(dict) and tries < 100 do Wait(20) tries = tries + 1 end
    if not HasAnimDictLoaded(dict) then return false end
    show.dicts[#show.dicts + 1] = dict
    return true
end

local function makeProp(model, x, y, z, h)
    if not Client.model(joaat(model)) then return end
    local obj = CreateObjectNoOffset(joaat(model), x, y, z, false, false, false)
    SetModelAsNoLongerNeeded(joaat(model))
    if obj == 0 then return end
    SetEntityHeading(obj, h or 0.0)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    show.ents[#show.ents + 1] = obj
    return obj
end

local function hold(ped, model, bone, x, y, z, rx, ry, rz)
    local p = GetEntityCoords(ped)
    local obj = makeProp(model, p.x, p.y, p.z)
    if obj then AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, bone), x, y, z, rx, ry, rz, true, true, false, true, 1, true) end
end

local function makePlayer(who)
    if not Client.model(joaat(who.ped)) then return end
    local s = who.at
    local ped = CreatePed(26, joaat(who.ped), s.x, s.y, s.z, s.w, false, false)
    SetModelAsNoLongerNeeded(joaat(who.ped))
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    show.ents[#show.ents + 1] = ped
    return ped
end

local function play(ped, dict, clip)
    if loadDict(dict) then TaskPlayAnim(ped, dict, clip, 4.0, -4.0, -1, 1, math.random() * 0.8, false, false, false) end
end

local acts = {}
function acts.sing(ped, who)
    play(ped, 'anim@amb@nightclub@mini@dance@dance_solo@male@var_b@', 'med_center')
    if loadDict('mp_facial') then PlayFacialAnim(ped, 'mic_chatter', 'mp_facial') end
    local a = math.rad(who.at.w)
    makeProp(MIC, who.at.x - math.sin(a) * 0.45, who.at.y + math.cos(a) * 0.45, who.at.z, who.at.w)
end
function acts.guitar(ped, who)
    play(ped, 'amb@world_human_musician@guitar@male@idle_a', 'idle_b')
    hold(ped, who.prop, 24818, -0.1, 0.31, 0.1, 0.0, 20.0, 150.0)
end
-- The drummer and the kit play in one scene, as in the game's own music studio, so the sticks meet the drums. The scene is
-- turned and moved so that the kit ends up at its spot. Without a clip for the kit the drummer sits at a fixed spot.
function acts.drums(ped, who, stage)
    local k = stage.kit
    local kit = B.DrumKit and makeProp(KIT, k.x, k.y, k.z, k.w) or nil
    if not loadDict(DRUMS) then return end
    hold(ped, STICK, 60309, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
    hold(ped, STICK, 28422, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
    local kitClip = DRUM_CLIP .. '_drums'
    if GetAnimDuration(DRUMS, kitClip) > 0.0 then
        local off = GetAnimInitialOffsetPosition(DRUMS, kitClip, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2)
        local turn = k.w - GetAnimInitialOffsetRotation(DRUMS, kitClip, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2).z
        local a = math.rad(turn)
        local x, y = k.x - (off.x * math.cos(a) - off.y * math.sin(a)), k.y - (off.x * math.sin(a) + off.y * math.cos(a))
        FreezeEntityPosition(ped, false)
        show.scene = CreateSynchronizedScene(x, y, k.z - off.z, 0.0, 0.0, turn, 2)
        SetSynchronizedSceneLooped(show.scene, true)
        TaskSynchronizedScene(ped, show.scene, DRUMS, DRUM_CLIP, 1000.0, -1000.0, 0, 0, 1000.0, 0)
        if kit then
            FreezeEntityPosition(kit, false)
            PlaySynchronizedEntityAnim(kit, show.scene, kitClip, DRUMS, 1000.0, -1000.0, 0, 1000.0)
            ForceEntityAiAndAnimationUpdate(kit)
        end
    else
        SetEntityCoordsNoOffset(ped, who.at.x, who.at.y, who.at.z + 1.2, false, false, false)
        TaskPlayAnim(ped, DRUMS, DRUM_CLIP, 4.0, -4.0, -1, 1, 0.0, false, false, false)
    end
end

local function stop()
    local s = show
    if not s then return end
    show = nil
    if s.music then SetStaticEmitterEnabled(EMITTER, false) end
    for _, e in ipairs(s.ents) do if DoesEntityExist(e) then DeleteEntity(e) end end
    if s.scene then DetachSynchronizedScene(s.scene) end
    for _, d in ipairs(s.dicts) do RemoveAnimDict(d) end
    local c = Config.Businesses[s.key].stage.centre
    for _, m in ipairs(CLUB_PROPS) do RemoveModelHide(c.x, c.y, c.z, 6.0, joaat(m), false) end
end

local function start(key)
    local stage = Config.Businesses[key].stage
    local c = stage.centre
    show = { key = key, ents = {}, dicts = {} }
    for _, m in ipairs(CLUB_PROPS) do CreateModelHide(c.x, c.y, c.z, 6.0, joaat(m), true) end
    for _, who in ipairs(stage.band) do
        local ped = makePlayer(who)
        if ped then acts[who.act](ped, who, stage) end
    end
    if B.Radio and show.ents[1] then
        LinkStaticEmitterToEntity(EMITTER, show.ents[1])
        SetEmitterRadioStation(EMITTER, B.Radio)
        SetStaticEmitterEnabled(EMITTER, true)
        show.music = true
    end
end

CreateThread(function()
    if not B then return end
    while true do
        Wait(1000)
        local now = GetGameTimer()
        if Client.map ~= seen then
            seen, ends = Client.map, {}
            for key, m in pairs(seen) do if m.band then ends[key] = now + m.band * 1000 end end
        end
        local pos, want = GetEntityCoords(PlayerPedId()), nil
        for key, at in pairs(ends) do
            local def = Config.Businesses[key]
            if def and def.stage and now < at and #(pos - def.stage.centre) < B.Range then
                local inside = GetInteriorAtCoords(def.stage.centre.x, def.stage.centre.y, def.stage.centre.z + 1.0)
                if inside == 0 or IsInteriorReady(inside) then want = key end
            end
        end
        if show and show.key ~= want then stop() end
        if want and not show then start(want) end
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then stop() end end)
