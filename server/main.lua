-- Street dealers. The server decides who is where, what they pay and how much they still buy, and moves the goods and the money.
local core = exports['rsg-core']
local DAY = 86400
local today                    -- number of the day the list below is for
local dealers = {}             -- [place] = { premium = product name, prices = { [product name] = dollars before rsg-economy } }
local busy = {}                -- [src] = a deal is going on. Always cleared when it ends, also for somebody who left
local reported = {}            -- [place] = time of the last call to the police
local ready = false            -- the table exists

local blocked, products = {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
for _, p in ipairs(Config.Products) do products[p.name] = p end

local function fail(err) return { ok = false, err = err } end
local function int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
local function notify(src, key, kind, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = 'money' }) end

---------------------------------------------------------------- the day
-- Numbers that only depend on the day, so a restart gives the same dealers and prices.
local function dice(seed)
    local x = (seed * 2654435761 + 12345) % 4294967296
    return function(n) -- 1 to n
        x = (x * 1664525 + 1013904223) % 4294967296
        return (x >> 12) % n + 1
    end
end

local function dayNow() return (os.time() - Config.NewDayHour * 3600) // DAY end

local function pickPremium(roll)
    local sum = 0
    for _, p in ipairs(Config.Products) do sum = sum + p.premium end
    local n = roll(sum)
    for _, p in ipairs(Config.Products) do
        n = n - p.premium
        if n <= 0 then return p.name end
    end
end

-- Its own dice for every place, so a dealer that staff add has the same prices each time.
local function makeDealer(day, i)
    local roll, d = dice(day * 100 + i), { prices = {} }
    d.premium = pickPremium(roll)
    for _, p in ipairs(Config.Products) do
        local price = p.min + roll(p.max - p.min + 1) - 1
        d.prices[p.name] = p.name == d.premium and math.floor(price * Config.PremiumFactor + 0.5) or price
    end
    return d
end

local function places()
    local list = {}
    for i in pairs(dealers) do list[#list + 1] = i end
    table.sort(list)
    return list
end
local function send() TriggerClientEvent('rsg-streetdealer:client:dealers', -1, places()) end

local function newDay(day)
    local roll, order, chosen = dice(day), {}, {}
    for i in ipairs(Config.Dealers) do order[i] = i end
    for i = #order, 2, -1 do
        local j = roll(i)
        order[i], order[j] = order[j], order[i]
    end
    for _, i in ipairs(order) do
        if #chosen >= Config.DealersPerDay then break end
        local at, free = Config.Dealers[i].at, true
        for _, j in ipairs(chosen) do
            local other = Config.Dealers[j].at
            if #(vector3(at.x, at.y, at.z) - vector3(other.x, other.y, other.z)) < Config.Apart then free = false break end
        end
        if free then chosen[#chosen + 1] = i end
    end
    today, dealers, reported = day, {}, {}
    for _, i in ipairs(chosen) do dealers[i] = makeDealer(day, i) end
end

---------------------------------------------------------------- a deal
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end

-- On their feet, in the normal world and next to a dealer who is there today. Returns what is wrong, or nil.
local function check(src, i)
    local ped = GetPlayerPed(src)
    if not i or not ready or not ped or ped == 0 or core:IsDead(src) ~= false then return fail('err_generic') end
    if not dealers[i] then return fail('err_gone') end
    local at = Config.Dealers[i].at
    if GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 or #(GetEntityCoords(ped) - vector3(at.x, at.y, at.z + 1.0)) > Config.Distance + 2.0 then
        return fail('err_far')
    end
    if blocked[jobOf(src)] then return fail('err_job') end
end

local function soldToday(cid, i)
    local sold, total = {}, 0
    for _, row in ipairs(MySQL.query.await('SELECT product, sold FROM rsg_streetdealer_sales WHERE day = ? AND citizenid = ? AND dealer = ?', { today, cid, i }) or {}) do
        sold[row.product] = row.sold
        total = total + row.sold
    end
    return sold, total
end

local function priceOf(i, name) return math.floor(Economy.Price('fare', dealers[i].prices[name])) end

-- What the page shows. The one that pays extra comes first.
local function offer(src, i, sold)
    local list = {}
    for _, p in ipairs(Config.Products) do
        local def = exports['rsg-inventory']:Items(p.name)
        local row = { name = p.name, label = def and def.label or p.item.label, price = priceOf(i, p.name), have = exports['rsg-inventory']:GetItemCount(src, p.name),
            left = math.max(0, p.limit - (sold[p.name] or 0)), limit = p.limit, premium = p.name == dealers[i].premium }
        if row.premium then table.insert(list, 1, row) else list[#list + 1] = row end
    end
    return { ok = true, dealer = i, products = list, left = (today + 1) * DAY + Config.NewDayHour * 3600 - os.time() }
end

local function reputation(src)
    if type(Config.Reputation) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(Config.Reputation) do
            local ok, err = pcall(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_streetdealer')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_streetdealer') end
            end)
            if not ok then print(('^1[rsg-streetdealer] reputation failed: %s^0'):format(err)) end
        end
    end)
end

local function police(i)
    local cfg, now = Config.Police, os.time()
    if math.random(100) > cfg.chance or now - (reported[i] or 0) < cfg.quiet then return end
    reported[i] = now
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if jobOf(id) == cfg.job then TriggerClientEvent('rsg-streetdealer:client:police', id, i) end
    end
end

-- One deal at a time for each player: the database answers later, and nothing may be sold twice meanwhile.
local function alone(src, fn, ...)
    if busy[src] then return fail('err_generic') end
    busy[src] = true
    local ok, res = pcall(fn, src, ...)
    busy[src] = nil
    if ok then return res end
    print(('^1[rsg-streetdealer] %s^0'):format(tostring(res)))
    return fail('err_generic')
end

local function open(src, i)
    local bad, cid = check(src, i), core:GetCitizenId(src)
    if bad or not cid then return bad or fail('err_generic') end
    local sold = soldToday(cid, i)
    return dealers[i] and offer(src, i, sold) or fail('err_gone')
end

local function count(day, cid, i, name, n)
    if n > 0 then
        MySQL.query.await('INSERT INTO rsg_streetdealer_sales (day, citizenid, dealer, product, sold) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE sold = sold + VALUES(sold)', { day, cid, i, name, n })
    else
        MySQL.query.await('UPDATE rsg_streetdealer_sales SET sold = sold - ? WHERE day = ? AND citizenid = ? AND dealer = ? AND product = ?', { -n, day, cid, i, name })
    end
end

-- amount: how many. shown: the price each that the player saw; when it changed meanwhile nothing is sold.
local function sell(src, i, name, amount, shown)
    local bad, cid, p = check(src, i), core:GetCitizenId(src), products[name]
    if bad then return bad end
    amount = int(amount, 1, 100000)
    if not cid or not p or not amount then return fail('err_generic') end
    local day = today
    local sold, before = soldToday(cid, i)
    local n = math.min(amount, p.limit - (sold[name] or 0))
    if n <= 0 then return fail('err_limit') end
    n = math.min(n, exports['rsg-inventory']:GetItemCount(src, name))
    if n <= 0 then return fail('err_none') end
    count(day, cid, i, name, n) -- first, so the limit holds whatever happens next
    -- The database took a moment: still the same player, the same day and the same place?
    bad = check(src, i)
    if not bad and (core:GetCitizenId(src) ~= cid or today ~= day) then bad = fail('err_generic') end
    local price = not bad and priceOf(i, name) or 0
    if not bad and price ~= shown then bad = fail('err_price') end
    if not bad and not exports['rsg-inventory']:RemoveItem(src, name, n) then bad = fail('err_none') end
    if bad then
        count(day, cid, i, name, -n)
        return bad
    end
    local total = price * n
    if total <= 0 or not core:AddMoney(src, Config.PayTo, total, 'crime:streetdealer') then
        exports['rsg-inventory']:AddItem(src, name, n)
        count(day, cid, i, name, -n)
        return fail('err_generic')
    end
    if before == 0 then reputation(src) end
    police(i)
    if Config.LogSale and total >= Config.LogSaleMin then
        core:Log('streetdealer', 'sale', { src = src, title = 'Sold to a street dealer', level = 'success', fields = {
            { name = 'Dealer', value = tostring(i) }, { name = 'Goods', value = ('%dx %s'):format(n, name) }, { name = 'Paid', value = '$' .. total } } })
    end
    sold[name] = (sold[name] or 0) + n
    local res = offer(src, i, sold)
    res.sold, res.total = n, total
    return res
end

Callback.register('open', function(src, i) return alone(src, open, int(i, 1, #Config.Dealers)) end)
Callback.register('sell', function(src, i, name, amount, shown) return alone(src, sell, int(i, 1, #Config.Dealers), name, amount, shown) end)
Callback.register('dealers', function() return places() end)

---------------------------------------------------------------- database, items and the clock
local function addItems()
    local inv, tries = exports['rsg-inventory'], 0
    while (GetResourceState('rsg-inventory') ~= 'started' or not next(inv:Items() or {})) and tries < 100 do Wait(200) tries = tries + 1 end
    for _, p in ipairs(Config.Products) do
        local ok, row = pcall(MySQL.scalar.await, 'SELECT name FROM rsg_items WHERE name = ?', { p.name })
        if ok and not row and p.item then
            local added, err = inv:AddItemDefinition(p.name, p.item)
            if not added then print(('^1[rsg-streetdealer] item %s was not added: %s^0'):format(p.name, tostring(err))) end
        end
    end
end

newDay(dayNow())
CreateThread(function()
    for statement in (LoadResourceFile(GetCurrentResourceName(), 'sql/rsg-streetdealer.sql') or ''):gmatch('[^;]+') do
        if statement:find('%S') then MySQL.query.await(statement) end
    end
    ready = true
    CreateThread(addItems)
    MySQL.update('DELETE FROM rsg_streetdealer_sales WHERE day < ?', { today })
    send()
    while true do
        Wait(15000)
        if dayNow() ~= today then
            newDay(dayNow())
            send()
            MySQL.update('DELETE FROM rsg_streetdealer_sales WHERE day < ?', { today })
        end
    end
end)

-- Staff: /streetdealer <1-50>
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local i, cid = int(tonumber(args[1]), 1, #Config.Dealers), core:GetCitizenId(src)
        if not i then return notify(src, 'usage', 'info', Config.TestCommand, #Config.Dealers) end
        dealers[i] = dealers[i] or makeDealer(today, i)
        if cid then MySQL.update('DELETE FROM rsg_streetdealer_sales WHERE day = ? AND citizenid = ? AND dealer = ?', { today, cid, i }) end
        send()
        TriggerClientEvent('rsg-streetdealer:client:waypoint', src, i)
        notify(src, 'dealer_ready', 'success', i)
        if Config.LogAdmin then core:Log('streetdealer', 'admin', { src = src, title = 'Street dealer placed by staff', level = 'admin', fields = { { name = 'Dealer', value = tostring(i) } } }) end
    end, false)
end

AddEventHandler('rsg-core:server:characterDeleted', function(cid) MySQL.update('DELETE FROM rsg_streetdealer_sales WHERE citizenid = ?', { cid }) end)

exports('GetDealers', function() -- today's dealers
    local list = {}
    for _, i in ipairs(places()) do list[#list + 1] = { place = i, coords = Config.Dealers[i].at, premium = dealers[i].premium } end
    return list
end)
