-- The dealers, the map and the page. Every game has its own copy of a dealer; the server decides everything that matters.
local SHOWN = 60.0                 -- metres from which a dealer exists
local MEN = { 'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_DRINKING', 'WORLD_HUMAN_STAND_MOBILE', 'WORLD_HUMAN_SMOKING_POT', 'WORLD_HUMAN_DRUG_DEALER', 'WORLD_HUMAN_DRUG_DEALER_HARD' }
local active, blips = {}, {}       -- [place] = true / the map icon
local npc                          -- { i, ped, scenario, target } the dealer nearby
local page                         -- number of the dealer whose page is open
local opening = false
local loggedIn = exports['rsg-core']:GetPlayerData() ~= nil
local calls = {}                   -- police: map icons of reported deals

local function notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'money' }) end
local function feet(i) local p = Config.Dealers[i].at return vector3(p.x, p.y, p.z + 1.0) end
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function load(request, loaded, name)
    local limit = GetGameTimer() + 5000
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end

---------------------------------------------------------------- the page and the mouse
local function close()
    if not page then return end
    page = nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hide' })
    if npc then PlayPedAmbientSpeechNative(npc.ped, 'GENERIC_BYE', 'SPEECH_PARAMS_FORCE') end
end

-- Keeps push-to-talk working while the page has the mouse: the game ignores every other control meanwhile.
local function hold(i)
    page = i
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    CreateThread(function()
        while page == i do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)
            if IsEntityDead(PlayerPedId()) or not active[i] or #(GetEntityCoords(PlayerPedId()) - feet(i)) > Config.Distance + 1.5 then close() end
            Wait(0)
        end
    end)
end

local function talk()
    local ped, i = PlayerPedId(), npc and npc.i
    if not i or opening or page or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) or IsPauseMenuActive() then return end
    opening = true
    local res = Callback.await('open', i)
    opening = false
    if not res or not res.ok then return notify(res and res.err or 'err_generic', 'error') end
    if not npc or npc.i ~= i then return end
    PlayPedAmbientSpeechNative(npc.ped, 'GENERIC_HI', 'SPEECH_PARAMS_FORCE')
    hold(i)
    SendNUIMessage({ action = 'show', labels = LocaleTable(), data = res })
end

-- Goods and money change hands.
local function handOver()
    local n = npc
    if not n or not load(RequestAnimDict, HasAnimDictLoaded, 'mp_common') then return end
    ClearPedTasks(n.ped)
    TaskPlayAnim(PlayerPedId(), 'mp_common', 'givetake1_a', 8.0, -8.0, 1500, 48, 0.0, false, false, false)
    TaskPlayAnim(n.ped, 'mp_common', 'givetake1_b', 8.0, -8.0, 1500, 48, 0.0, false, false, false)
    RemoveAnimDict('mp_common')
    PlaySoundFrontend(-1, 'ROBBERY_MONEY_TOTAL', 'HUD_FRONTEND_CUSTOM_SOUNDSET', true)
    SetTimeout(1700, function() if npc == n and DoesEntityExist(n.ped) then TaskStartScenarioInPlace(n.ped, n.scenario, 0, true) end end)
end

RegisterNUICallback('sell', function(d, cb)
    if not page or type(d) ~= 'table' then return cb({ ok = false, err = 'err_generic' }) end
    local i = page
    local res = Callback.await('sell', i, d.name, d.amount, d.price) or { ok = false, err = 'err_generic' }
    if res.ok then CreateThread(handOver)
    elseif res.err == 'err_price' then
        res.data = Callback.await('open', i) or nil -- the new prices
    end
    cb(res)
end)
RegisterNUICallback('close', function(_, cb) cb({}) close() end)

---------------------------------------------------------------- the dealer
local function removeNpc()
    local n = npc
    if not n then return end
    npc = nil
    if n.target and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(n.ped, { 'streetdealer_talk' }) end
    if DoesEntityExist(n.ped) then DeleteEntity(n.ped) end
end

local function makeNpc(i)
    local d = Config.Dealers[i]
    local model = joaat(d.model)
    if not IsModelInCdimage(model) or not load(RequestModel, HasModelLoaded, model) then return end
    local ped = CreatePed(26, model, d.at.x, d.at.y, d.at.z, d.at.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then return end
    SetPedDefaultComponentVariation(ped)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    -- As in the game, women do not use the last two.
    npc = { i = i, ped = ped, scenario = MEN[math.random(IsPedMale(ped) and 6 or 4)] }
    TaskStartScenarioInPlace(ped, npc.scenario, 0, true)
end

local function removeBlip(list, i)
    if list[i] and DoesBlipExist(list[i]) then RemoveBlip(list[i]) end
    list[i] = nil
end
local function makeBlip(i, cfg, key)
    local p = Config.Dealers[i].at
    local b = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
    return b
end

local function look()
    local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, SHOWN
    for i in ipairs(Config.Dealers) do
        local dist = loggedIn and active[i] and #(pos - feet(i)) or math.huge
        if dist < gap then best, gap = i, dist end
        if not Config.BlipRange or dist > Config.BlipRange then removeBlip(blips, i)
        elseif not blips[i] then
            blips[i] = makeBlip(i, Config.Blip, 'blip_dealer')
            SetBlipAsShortRange(blips[i], true)
        end
    end
    if npc and (npc.i ~= best or not DoesEntityExist(npc.ped)) then removeNpc() end
    if best and not npc then makeNpc(best) end
    if npc and not npc.target and useTarget() then
        npc.target = true
        exports['rsg-target']:addLocalEntity(npc.ped, { { name = 'streetdealer_talk', label = L('target_talk'), icon = 'fa-solid fa-comment-dollar', distance = Config.Distance,
            canInteract = function() return not page end, onSelect = function() CreateThread(talk) end } })
    end
end

CreateThread(function()
    local list
    repeat list = Callback.await('dealers') if not list then Wait(5000) end until list
    if not next(active) then for _, i in ipairs(list) do active[i] = true end end
    while true do
        local ok, err = pcall(look)
        if not ok then print(('^1[rsg-streetdealer] %s^0'):format(err)) end
        Wait(1000)
    end
end)
-- A restarted rsg-target has forgotten the dealer; the loop above adds it again.
AddEventHandler('onClientResourceStart', function(res) if res == 'rsg-target' and npc then npc.target = nil end end)

-- Without rsg-target: a prompt and the E key.
CreateThread(function()
    while true do
        local wait = 500
        if npc and not useTarget() and not page and not IsPedInAnyVehicle(PlayerPedId(), false) and #(GetEntityCoords(PlayerPedId()) - feet(npc.i)) < Config.Distance then
            wait = 0
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName(L('prompt_talk'))
            EndTextCommandDisplayHelp(0, false, true, -1)
            if IsControlJustPressed(0, 38) then CreateThread(talk) end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- from the server
RegisterNetEvent('rsg-streetdealer:client:dealers', function(list)
    active = {}
    for _, i in ipairs(list) do active[i] = true end
end)
RegisterNetEvent('rsg-streetdealer:client:waypoint', function(i)
    local d = Config.Dealers[i]
    if d then SetNewWaypoint(d.at.x, d.at.y) end
end)
RegisterNetEvent('rsg-streetdealer:client:police', function(i)
    local d, cfg = Config.Dealers[i], Config.Police.blip
    if not d then return end
    local area = GetLabelText(GetNameOfZone(d.at.x, d.at.y, d.at.z))
    exports['rsg-core']:Notify({ description = L('police_alert', area), type = 'warn', icon = 'shield' })
    if not cfg then return end
    removeBlip(calls, i)
    local b = makeBlip(i, cfg, 'blip_report')
    calls[i] = b
    SetTimeout(cfg.seconds * 1000, function() if calls[i] == b then removeBlip(calls, i) end end)
end)

local function clear()
    close()
    for i in pairs(calls) do removeBlip(calls, i) end
end
AddEventHandler('rsg-core:client:dataChanged', function(data)
    loggedIn = data ~= nil and data ~= false
    if not loggedIn then clear() end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clear()
    removeNpc()
    for i in pairs(blips) do removeBlip(blips, i) end
end)
