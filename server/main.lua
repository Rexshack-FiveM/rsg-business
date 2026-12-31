-- Player owned businesses: buying, the safe, stock, staff, upgrades and trading. The server owns every number; the client
-- only names the business and the action. Supply runs are in runs.lua, robberies and attacks in trouble.lua.
local core = exports['rsg-core']
local RES = GetCurrentResourceName()
Biz = { bars = {}, runs = {}, trouble = {}, ready = false } -- bars[key] = the record of an owned business
local bars, buying, stamps = Biz.bars, {}, {}
local T = Config.Trade
local COLUMNS = { 'stock', 'safe', 'popularity', 'wage', 'up_storage', 'up_equipment', 'up_staff', 'up_security', 'order_qty', 'order_at', 'band_until' }

local function fail(err) return { ok = false, err = err } end
Biz.fail = fail

function Biz.int(v, min, max)
    if type(v) == 'string' and v:match('^%d+$') then v = tonumber(v) end
    local n = type(v) == 'number' and math.tointeger(v)
    if n and n >= min and n <= max then return n end
end

function Biz.name(d)
    local ci = d.charinfo or {}
    return ((ci.firstname or '') .. ' ' .. (ci.lastname or '')):sub(1, 60)
end

function Biz.notify(src, key, kind, ...) core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'briefcase' }) end

function Biz.log(switch, event, src, title, level, key, fields)
    if not switch then return end
    local list = { { name = 'Business', value = Config.Businesses[key] and Config.Businesses[key].label or key } }
    for _, f in ipairs(fields or {}) do list[#list + 1] = f end
    core:Log('business', event, { src = src, title = title, level = level or 'info', fields = list })
end

function Biz.flag(src, what, weight)
    if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Flag(src, 'business', what, weight or 1) end
end

-- In its own thread, so nothing ever waits for rsg-reputation.
function Biz.reputation(src, points)
    local track = Config.Reputation and Config.Reputation.track
    if not track or (points or 0) <= 0 or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        local ok, err = pcall(function() exports['rsg-reputation']:Add(src, track, points, 'job_bar') end)
        if not ok then print(('^1[rsg-business] reputation failed: %s^0'):format(err)) end
    end)
end

---------------------------------------------------------------- the record
-- Changes are made in memory first, so two requests at once always see each other. Saving follows.
function Biz.save(b, wait)
    local set, values = {}, {}
    for i, c in ipairs(COLUMNS) do set[i], values[i] = c .. ' = ?', b[c] end
    values[#values + 1] = b.key
    values[#values + 1] = b.owner
    local query = 'UPDATE rsg_business SET ' .. table.concat(set, ', ') .. ' WHERE business = ? AND owner = ?'
    if wait then return MySQL.update.await(query, values) end
    MySQL.update(query, values)
end

function Biz.note(key, who, kind, amount)
    MySQL.insert('INSERT INTO rsg_business_log (business, name, kind, amount, created) VALUES (?, ?, ?, ?, ?)', { key, who or '', kind, amount or 0, os.time() })
end

function Biz.capacity(b) return T.Stock + b.up_storage * Config.Upgrades.storage.add end

-- What one unit sells for right now.
function Biz.income(b)
    local share = T.IncomeAtZero + (T.IncomeAtFull - T.IncomeAtZero) * b.popularity / 100
    local base = Config.Businesses[b.key].unit * share * (1 + b.up_equipment * Config.Upgrades.equipment.add)
    return math.max(1, math.floor(Economy.Price('fare', math.max(1, math.floor(base + 0.5)))))
end

-- What can be booked for the stage: a show in a club, a band elsewhere. Both use the column band_until.
function Biz.event(key)
    local def = Config.Businesses[key]
    if def.club then return Config.Show, 'show' end
    if def.stage then return Config.Band, 'band' end
end

-- Seconds the band or show still goes on, 0 when there is none.
function Biz.bandLeft(b) return Biz.event(b.key) and math.max(0, b.band_until - os.time()) or 0 end

function Biz.safeSize(b) return Config.Businesses[b.key].unit * T.SafeUnits end

function Biz.popularity(b, change) b.popularity = math.max(0.0, math.min(100.0, b.popularity + change)) end

function Biz.role(b, cid)
    if not cid then return nil end
    if b.owner == cid then return 'owner' end
    return b.staff[cid] and b.staff[cid].role or nil
end

-- Online players who own or work at the business.
function Biz.team(b)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if Biz.role(b, core:GetCitizenId(src)) then list[#list + 1] = src end
    end
    return list
end

function Biz.tell(b, key, kind, ...)
    for _, src in ipairs(Biz.team(b)) do Biz.notify(src, key, kind, ...) end
end

---------------------------------------------------------------- what everybody can see on the map
local function mapFor(src)
    local cid, out = core:GetCitizenId(src), {}
    for key, def in pairs(Config.Businesses) do
        local b = bars[key]
        out[key] = { drink = def.drinks and Biz.drinkPrice() or nil, owned = b ~= nil, owner = b and b.owner_name or nil, role = b and Biz.role(b, cid) or nil, band = b and Biz.bandLeft(b) > 0 and Biz.bandLeft(b) or nil }
    end
    return out
end
function Biz.sync(src)
    for _, id in ipairs(src and { src } or GetPlayers()) do TriggerClientEvent('rsg-business:client:map', tonumber(id), mapFor(tonumber(id))) end
end
Callback.register('map', function(src) return Biz.ready and mapFor(src) or false end)

---------------------------------------------------------------- the panel
local function near(src, key, at)
    local ped, s = GetPlayerPed(src), at or Config.Businesses[key].npc
    return ped and ped ~= 0 and #(GetEntityCoords(ped) - vector3(s.x, s.y, s.z + 1.0)) <= Config.Distance + 3.0
end

local function buyPrice(key) return math.floor(Economy.Price('shop', Config.Businesses[key].price)) end
local function upgradePrice(b, kind)
    local share = Config.Upgrades[kind].prices[b['up_' .. kind] + 1]
    return share and math.floor(Economy.Price('service', math.max(1, math.floor(b.price * share)))) or nil
end
local function orderSize(b) return math.min(Config.Order.Units, Biz.capacity(b) - b.stock) end
local function orderPrice(b, units) return math.max(1, math.ceil(units * Config.Businesses[b.key].unit * Config.Order.PriceShare)) end

function Biz.view(src, key, msg)
    local def, b, cid = Config.Businesses[key], bars[key], core:GetCitizenId(src)
    local out = { ok = true, id = key, label = def.label, msg = msg }
    if not b then
        out.forSale = { club = def.club ~= nil, price = buyPrice(key), unit = def.unit, minutes = T.Minutes, stock = T.StartStock, back = math.floor(Config.SellBack * 100) }
        return out
    end
    local role = Biz.role(b, cid)
    out.owner, out.role = b.owner_name, role
    if not role then return out end
    local size, run, trouble = orderSize(b), Biz.runs[key], Biz.trouble[key]
    out.stock, out.capacity, out.popularity = b.stock, Biz.capacity(b), math.floor(b.popularity + 0.5)
    out.income, out.minutes, out.wage = Biz.income(b), T.Minutes, b.wage
    out.run = run and { mine = run.src == src, name = run.name } or nil
    out.trouble = trouble and trouble.kind or nil
    out.ordered = b.order_qty > 0 and { units = b.order_qty, minutes = math.max(1, math.ceil((b.order_at - os.time()) / 60)) } or nil
    local event, kind = Biz.event(key)
    if event then
        local left, again = Biz.bandLeft(b), b.band_until + event.Cooldown * 60 - os.time()
        out.band = { kind = kind, price = event.Price, minutes = event.Minutes, gain = event.Popularity, tips = event.Tips and math.floor(event.Tips * 100 + 0.5) or nil,
            left = left > 0 and math.ceil(left / 60) or nil, wait = left == 0 and again > 0 and math.ceil(again / 60) or nil }
    end
    out.log = MySQL.query.await('SELECT name, kind, amount, created FROM rsg_business_log WHERE business = ? ORDER BY id DESC LIMIT ?', { key, Config.LogRows }) or {}
    if role == 'worker' then return out end
    out.safe, out.safeSize = b.safe, Biz.safeSize(b)
    if size > 0 then out.order = { units = size, price = orderPrice(b, size), minutes = Config.Order.Minutes } end
    if role ~= 'owner' then return out end
    out.sell, out.maxWage, out.places = math.floor(b.price * Config.SellBack), Config.Team.MaxWage, Config.Team.Max
    out.staff, out.upgrades = {}, {}
    for id, s in pairs(b.staff) do out.staff[#out.staff + 1] = { citizenid = id, name = s.name, role = s.role } end
    table.sort(out.staff, function(x, y) return x.name < y.name end)
    for _, kind in ipairs({ 'storage', 'equipment', 'staff', 'security' }) do
        local up = Config.Upgrades[kind]
        out.upgrades[#out.upgrades + 1] = { id = kind, level = b['up_' .. kind], max = #up.prices, price = upgradePrice(b, kind),
            add = up.add < 1 and math.floor(up.add * 100 + 0.5) or up.add }
    end
    return out
end

local ANY, TEAM = false, { owner = true, manager = true, worker = true }
local MANAGERS, OWNER = { owner = true, manager = true }, { owner = true }

-- roles false: also for people who do not work there. fn(src, data, key, b, d). spot(def): where to stand, if not at the npc.
local function action(name, roles, fn, spot)
    Callback.register(name, function(src, data)
        local key = type(data) == 'table' and data.id
        if type(key) ~= 'string' or not Config.Businesses[key] or not Biz.ready then return fail('err_generic') end
        local d = core:GetPlayerData(src)
        if not d or core:IsDead(src) then return fail('err_generic') end
        if not near(src, key, spot and spot(Config.Businesses[key])) then return fail('err_far') end
        local b, now = bars[key], GetGameTimer()
        if name ~= 'open' then
            if stamps[src] and now - stamps[src] < 400 then return fail('err_wait') end
            stamps[src] = now
        end
        if roles then
            local role = b and Biz.role(b, d.citizenid)
            if not role or not roles[role] then return fail('err_access') end
        end
        return fn(src, data, key, b, d)
    end)
end
Biz.action, Biz.TEAM, Biz.ANY = action, TEAM, ANY

action('open', ANY, function(src, _, key) return Biz.view(src, key) end)

---------------------------------------------------------------- buying and selling
action('buy', ANY, function(src, _, key, b, d)
    local cid = d.citizenid
    if b then return fail('err_sold') end
    if buying[key] or buying[cid] then return fail('err_wait') end
    local count = 0
    for _, o in pairs(bars) do if o.owner == cid then count = count + 1 end end
    if count >= Config.MaxPerPlayer then return fail('err_owns') end
    local price = buyPrice(key)
    if (d.money.bank or 0) < price or not core:RemoveMoney(src, 'bank', price, 'shop:business') then return fail('err_bank') end
    buying[key], buying[cid] = true, true
    -- The primary key makes sure a business has one owner.
    local ok, n = pcall(MySQL.update.await, 'INSERT IGNORE INTO rsg_business (business, owner, owner_name, price, stock, popularity) VALUES (?, ?, ?, ?, ?, ?)',
        { key, cid, Biz.name(d), price, T.StartStock, T.PopularityStart })
    buying[key], buying[cid] = nil, nil
    if not ok or n ~= 1 then
        core:PayCharacter(cid, 'bank', price, 'refund:business')
        return fail('err_generic')
    end
    bars[key] = { key = key, owner = cid, owner_name = Biz.name(d), price = price, stock = T.StartStock, safe = 0, popularity = T.PopularityStart + 0.0, wage = 0,
        up_storage = 0, up_equipment = 0, up_staff = 0, up_security = 0, order_qty = 0, order_at = 0, band_until = 0, staff = {} }
    Economy.Collect(price, 'sales tax: business')
    Biz.note(key, Biz.name(d), 'bought', price)
    Biz.log(Config.LogOwner, 'bought', src, 'Business bought', 'alert', key, { { name = 'Price', value = '$' .. price } })
    Biz.sync()
    return Biz.view(src, key, L('bought'))
end)

-- Takes the business away from its owner. The staff and history go with it.
local function release(key)
    local b = bars[key]
    if not b then return false end
    if Biz.endRun then Biz.endRun(key, 'run_cancelled') end
    if Biz.endTrouble then Biz.endTrouble(key) end
    bars[key] = nil
    local ok, err = pcall(MySQL.update.await, 'DELETE FROM rsg_business WHERE business = ?', { key })
    if not ok then -- still in the database, so it still has its owner
        bars[key] = b
        print(('^1[rsg-business] releasing %s: %s^0'):format(key, tostring(err)))
        return false
    end
    pcall(MySQL.update.await, 'DELETE FROM rsg_business_staff WHERE business = ?', { key })
    pcall(MySQL.update.await, 'DELETE FROM rsg_business_log WHERE business = ?', { key })
    Biz.sync()
    return true
end

action('sell', OWNER, function(src, _, key, b)
    if Biz.trouble[key] then return fail('err_trouble') end
    if Biz.runs[key] then return fail('err_run_busy') end
    if buying[key] then return fail('err_wait') end
    buying[key] = true -- nobody can buy it before the old record is gone
    local back, safe = math.floor(b.price * Config.SellBack), b.safe
    b.safe = 0
    local ok = release(key)
    buying[key] = nil
    if not ok then
        b.safe = b.safe + safe
        return fail('err_generic')
    end
    if back > 0 then core:PayCharacter(b.owner, 'bank', back, 'refund:business') end
    if safe > 0 then core:PayCharacter(b.owner, 'bank', safe, 'business:bar') end
    Biz.log(Config.LogOwner, 'sold', src, 'Business sold', 'alert', key, { { name = 'Returned', value = '$' .. back }, { name = 'Safe', value = '$' .. safe } })
    return Biz.view(src, key, L('sold', back + safe))
end)

---------------------------------------------------------------- running it
action('withdraw', OWNER, function(src, data, key, b, d)
    local amount = Biz.int(data.amount, 1, 2000000000)
    if not amount then return fail('err_amount') end
    if Biz.trouble[key] then return fail('err_trouble') end -- the takings cannot be carried off while a thief is after them
    if b.safe < amount then return fail('err_safe') end
    b.safe = b.safe - amount
    Biz.save(b, true)
    if not core:AddMoney(src, Config.PayTo, amount, 'business:bar') then
        b.safe = b.safe + amount
        Biz.save(b)
        return fail('err_generic')
    end
    Biz.note(key, Biz.name(d), 'withdraw', amount)
    Biz.log(Config.LogMoney, 'withdraw', src, 'Money taken out of the safe', amount >= Config.LogAlert and 'alert' or 'success', key, { { name = 'Amount', value = '$' .. amount } })
    return Biz.view(src, key, L('withdrawn', amount))
end)

action('order', MANAGERS, function(src, _, key, b, d)
    if b.order_qty > 0 then return fail('err_ordered') end
    if Biz.trouble[key] then return fail('err_trouble') end
    local units = orderSize(b)
    if units < 1 then return fail('err_stock_full') end
    local price = orderPrice(b, units)
    if b.safe < price then return fail('err_safe') end
    b.safe, b.order_qty, b.order_at = b.safe - price, units, os.time() + Config.Order.Minutes * 60
    Biz.save(b)
    Biz.note(key, Biz.name(d), 'order', price)
    Biz.log(Config.LogManage, 'order', src, 'Supplies ordered', 'info', key, { { name = 'Units', value = tostring(units) }, { name = 'Price', value = '$' .. price } })
    return Biz.view(src, key, L('ordered', units, Config.Order.Minutes))
end)

action('band', MANAGERS, function(src, _, key, b, d)
    local band, kind = Biz.event(key)
    if not band then return fail('err_generic') end
    if Biz.trouble[key] then return fail('err_trouble') end
    if os.time() < b.band_until + band.Cooldown * 60 then return fail('err_' .. kind) end
    if b.safe < band.Price then return fail('err_safe') end
    b.safe, b.band_until, b.band_on = b.safe - band.Price, os.time() + band.Minutes * 60, true
    Biz.save(b)
    Biz.sync()
    Biz.note(key, Biz.name(d), kind, band.Price)
    Biz.log(Config.LogManage, kind, src, kind == 'show' and 'Stage show booked' or 'Live band booked', 'info', key, { { name = 'Price', value = '$' .. band.Price } })
    return Biz.view(src, key, L(kind .. '_booked', band.Minutes))
end)

action('upgrade', OWNER, function(src, data, key, b, d)
    local kind = data.kind
    if type(kind) ~= 'string' or not Config.Upgrades[kind] then return fail('err_generic') end
    local price = upgradePrice(b, kind)
    if not price then return fail('err_maxed') end
    if (d.money.bank or 0) < price or not core:RemoveMoney(src, 'bank', price, 'service:business_upgrade') then return fail('err_bank') end
    b['up_' .. kind] = b['up_' .. kind] + 1
    Biz.save(b)
    Economy.Collect(price, 'sales tax: business upgrade')
    Biz.note(key, Biz.name(d), 'upgrade', price)
    Biz.log(Config.LogManage, 'upgrade', src, 'Business upgraded', 'info', key, { { name = 'Upgrade', value = kind }, { name = 'Price', value = '$' .. price } })
    return Biz.view(src, key, L('upgraded'))
end)

action('wage', OWNER, function(src, data, key, b)
    local amount = Biz.int(data.amount, 0, Config.Team.MaxWage)
    if not amount then return fail('err_amount') end
    b.wage = amount
    Biz.save(b)
    return Biz.view(src, key, L('saved'))
end)

-- The new member has to stand at the business too.
action('hire', OWNER, function(src, data, key, b)
    local target, role = Biz.int(data.player, 1, 65535), data.role
    if role ~= 'worker' and role ~= 'manager' then return fail('err_generic') end
    local td = target and target ~= src and core:GetPlayerData(target)
    if not td or td.citizenid == b.owner or not near(target, key) then return fail('err_nobody') end
    local count = 0
    for cid in pairs(b.staff) do if cid ~= td.citizenid then count = count + 1 end end
    if count >= Config.Team.Max then return fail('err_staff_full') end
    b.staff[td.citizenid] = { name = Biz.name(td), role = role }
    MySQL.query('INSERT INTO rsg_business_staff (business, citizenid, name, role) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE role = VALUES(role), name = VALUES(name)',
        { key, td.citizenid, Biz.name(td), role })
    Biz.notify(target, 'hired', 'success', Config.Businesses[key].label)
    Biz.sync(target)
    Biz.log(Config.LogManage, 'hire', src, 'Staff hired', 'info', key, { { name = 'Name', value = Biz.name(td) }, { name = 'Role', value = role } })
    return Biz.view(src, key, L('saved'))
end)

action('fire', OWNER, function(src, data, key, b)
    local cid = data.citizenid
    local who = type(cid) == 'string' and b.staff[cid]
    if not who then return fail('err_nobody') end
    b.staff[cid] = nil
    MySQL.update('DELETE FROM rsg_business_staff WHERE business = ? AND citizenid = ?', { key, cid })
    local run = Biz.runs[key]
    if run and run.cid == cid then Biz.endRun(key, 'run_cancelled') end
    for _, id in ipairs(GetPlayers()) do -- they no longer hear how trouble ends
        if Biz.trouble[key] and core:GetCitizenId(tonumber(id)) == cid then TriggerClientEvent('rsg-business:client:trouble', tonumber(id), key, nil) end
    end
    Biz.sync()
    Biz.log(Config.LogManage, 'fire', src, 'Staff removed', 'info', key, { { name = 'Name', value = who.name } })
    return Biz.view(src, key, L('saved'))
end)

---------------------------------------------------------------- trading
function Biz.trade(b)
    local def = Config.Businesses[b.key]
    local loss = T.PopularityLoss * math.max(0, 1 - b.up_staff * Config.Upgrades.staff.add)
    local room = Biz.safeSize(b) - b.safe
    if b.stock > 0 and room > 0 then
        local event, income = Biz.bandLeft(b) > 0 and Biz.event(b.key), Biz.income(b)
        if event then
            loss = -event.Popularity
            income = income + math.floor(income * (event.Tips or 0) + 0.5) -- the customers tip
        end
        b.stock = b.stock - 1
        b.safe = b.safe + math.min(room, income)
        if b.stock == T.LowStock then Biz.tell(b, 'stock_low', 'warn', def.label) end
        if b.stock == 0 then Biz.tell(b, 'stock_empty', 'warn', def.label) end
        if b.safe >= Biz.safeSize(b) then Biz.tell(b, 'safe_full', 'warn', def.label) end
    elseif b.stock <= 0 then
        loss = loss * 2
    end
    Biz.popularity(b, -loss)
    Biz.save(b)
end

local function arrive(b, now)
    if b.order_qty < 1 or now < b.order_at then return end
    local units = math.min(b.order_qty, math.max(0, Biz.capacity(b) - b.stock))
    b.stock, b.order_qty, b.order_at = b.stock + units, 0, 0
    Biz.save(b)
    Biz.note(b.key, '', 'arrived', units)
    Biz.tell(b, 'order_arrived', 'success', Config.Businesses[b.key].label, units)
end

local function minutes()
    local minute = 0
    while true do
        Wait(60000)
        minute = minute + 1
        local now, list = os.time(), {}
        for _, b in pairs(bars) do list[#list + 1] = b end
        for _, b in ipairs(list) do
            local ok, err = pcall(function()
                arrive(b, now)
                if b.band_on and Biz.bandLeft(b) == 0 then b.band_on = nil Biz.sync() end
                if minute % T.Minutes == 0 then Biz.trade(b) end
                Biz.troubleMinute(b)
            end)
            if not ok then print(('^1[rsg-business] %s: %s^0'):format(b.key, tostring(err))) end
        end
    end
end

---------------------------------------------------------------- businesses taken out of the config
-- Their owner cannot reach them any more, so they get the price paid and the safe back.
local function refundRemoved(src)
    if not Config.RefundRemoved then return end
    local cid = core:GetCitizenId(src)
    if not cid then return end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_business WHERE owner = ?', { cid }) or {}) do
        -- The row goes first, so it is paid once.
        if not Config.Businesses[r.business] and MySQL.update.await('DELETE FROM rsg_business WHERE business = ? AND owner = ?', { r.business, cid }) == 1 then
            local amount = math.floor(r.price + r.safe)
            if core:GetCitizenId(src) == cid and core:AddMoney(src, 'bank', amount, 'refund:business') then
                MySQL.update('DELETE FROM rsg_business_staff WHERE business = ?', { r.business })
                MySQL.update('DELETE FROM rsg_business_log WHERE business = ?', { r.business })
                Biz.notify(src, 'removed_refund', 'info', amount)
                Biz.log(Config.LogOwner, 'released', src, 'Removed business refunded', 'warn', r.business, { { name = 'Returned', value = '$' .. amount } })
            else -- they left meanwhile: next time
                MySQL.update.await('INSERT IGNORE INTO rsg_business (business, owner, owner_name, price, safe) VALUES (?, ?, ?, ?, ?)', { r.business, cid, r.owner_name, r.price, r.safe })
            end
        end
    end
end

---------------------------------------------------------------- staff command, cleanup and start
RegisterCommand(Config.ReleaseCommand, function(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return Biz.notify(src, 'err_access', 'error') end
    local key = args[1]
    if not key or not bars[key] then
        local keys = {}
        for k in pairs(bars) do keys[#keys + 1] = k end
        local text = 'Owned: ' .. (#keys > 0 and table.concat(keys, ', ') or '-')
        if src == 0 then return print(text) end
        return core:Notify(src, { description = text, type = 'info' })
    end
    local owner = bars[key].owner_name
    if buying[key] then return end -- being sold right now
    buying[key] = true
    local ok = release(key)
    buying[key] = nil
    if not ok then return end
    Biz.log(Config.LogOwner, 'released', src ~= 0 and src or nil, 'Business taken back by staff', 'admin', key, { { name = 'Owner', value = owner } })
    if src == 0 then print(key .. ' is for sale again.') else Biz.notify(src, 'released', 'success') end
end, false)

AddEventHandler('rsg-core:server:playerLoaded', function(src)
    if not Biz.ready then return end
    Biz.sync(src)
    Biz.troubleSync(src)
    CreateThread(function() refundRemoved(src) end)
end)
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    for key in pairs(Config.Businesses) do
        local b = bars[key]
        if b and b.owner == cid then release(key) elseif b then b.staff[cid] = nil end
    end
    MySQL.update('DELETE FROM rsg_business_staff WHERE citizenid = ?', { cid })
    MySQL.update('DELETE FROM rsg_business WHERE owner = ?', { cid }) -- also one that is no longer in the config
end)
AddEventHandler('playerDropped', function() stamps[source] = nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) stamps[src] = nil end)

-- For staff (rsg-admin): every business that has an owner.
exports('GetTaken', function()
    local list = {}
    for key, b in pairs(bars) do list[#list + 1] = { key = key, label = Config.Businesses[key].label, owner = b.owner, name = b.owner_name, price = b.price, safe = b.safe } end
    return list
end)
-- For staff: takes a business back without paying anything. owner: who has it according to the caller.
exports('TakeBack', function(key, owner)
    local b = bars[key]
    if not b or b.owner ~= owner or buying[key] then return false end
    buying[key] = true
    local ok = release(key)
    buying[key] = nil
    if ok then Biz.log(Config.LogOwner, 'released', nil, 'Business taken back by staff', 'admin', key, { { name = 'Owner', value = b.owner_name } }) end
    return ok
end)

-- For rsg-importexport: supplies that are ordered from the import and export company.
local function supplier() return Biz.ready and GetInvokingResource() == 'rsg-importexport' end
-- cid: may this character order for the business? room: units of stock that still fit.
exports('SupplyInfo', function(key, cid)
    local b = supplier() and bars[key]
    if not b then return nil end
    local role = Biz.role(b, cid)
    return { label = Config.Businesses[key].label, can = role ~= nil and MANAGERS[role] == true, safe = b.safe, room = math.max(0, Biz.capacity(b) - b.stock - b.order_qty) }
end)
-- The takings of a business are counted as new money when they leave the safe, so also here (business:bar).
local function supplyMoney(b, amount) TriggerEvent('rsg-core:server:offlineMoneyChanged', b.owner, 'bank', amount, 'business:bar', RES) end
exports('SupplyPay', function(key, cid, amount)
    local b = supplier() and bars[key]
    local role = b and Biz.role(b, cid)
    amount = Biz.int(amount, 1, 10000000)
    if not role or not MANAGERS[role] or not amount or Biz.trouble[key] or b.safe < amount then return false end
    b.safe = b.safe - amount
    Biz.save(b)
    supplyMoney(b, amount)
    Biz.note(key, L('supplier'), 'order', amount)
    return true
end)
-- false: nobody has the business any more.
exports('SupplyBack', function(key, amount)
    amount = Biz.int(amount, 1, 10000000)
    if not supplier() or not amount then return nil end
    local b = bars[key]
    if not b then return false end
    b.safe = b.safe + amount
    Biz.save(b)
    supplyMoney(b, -amount)
    return true
end)
exports('SupplyArrive', function(key, _, units)
    local b = supplier() and bars[key]
    units = Biz.int(units, 1, 1000)
    if not b or not units then return false end
    b.stock = b.stock + units
    Biz.save(b)
    Biz.note(key, L('supplier'), 'arrived', units)
    Biz.tell(b, 'order_arrived', 'success', Config.Businesses[key].label, units)
    return true
end)

exports('GetOwner', function(key) return bars[key] and bars[key].owner or nil end)
exports('GetRole', function(src, key) return bars[key] and Biz.role(bars[key], core:GetCitizenId(src)) or nil end)

CreateThread(function()
    for statement in (LoadResourceFile(RES, 'sql/rsg-business.sql') or ''):gmatch('[^;]+') do
        if statement:find('%S') then MySQL.query.await(statement) end
    end
    -- 1.3.0 added band_until.
    local has = MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?', { 'rsg_business', 'band_until' })
    if (tonumber(has) or 0) == 0 then MySQL.query.await('ALTER TABLE rsg_business ADD COLUMN band_until INT UNSIGNED NOT NULL DEFAULT 0') end
    MySQL.update.await('DELETE FROM rsg_business_log WHERE created < ?', { os.time() - Config.LogKeepDays * 86400 })
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_business') or {}) do
        if Config.Businesses[r.business] then
            r.key, r.staff, r.popularity = r.business, {}, tonumber(r.popularity) + 0.0
            r.band_on = Biz.bandLeft(r) > 0 or nil
            bars[r.business] = r
        end
    end
    for _, s in ipairs(MySQL.query.await('SELECT * FROM rsg_business_staff') or {}) do
        if bars[s.business] then bars[s.business].staff[s.citizenid] = { name = s.name, role = s.role } end
    end
    Biz.ready = true
    Biz.sync()
    for _, id in ipairs(GetPlayers()) do CreateThread(function() refundRemoved(tonumber(id)) end) end
    minutes()
end)
