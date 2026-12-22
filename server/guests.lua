-- Guests: drinks at the bar and money thrown on stage, for everybody. The server sets the price, counts the drinks and
-- checks where the player stands. What they pay goes into the safe when the business has an owner.
local core = exports['rsg-core']
local fail, D = Biz.fail, Config.Drinks
local drinks, tipped = {}, {} -- drinks[citizenid] = times at which each drink has worn off; tipped[src] = time of the last tip

function Biz.drinkPrice() return D and math.floor(Economy.Price('service', D.Price)) or nil end

local function guestLog(src, key, event, title, amount)
    Biz.log(Config.LogGuests and amount >= Config.LogGuestsMin, event, src, title, 'info', key, { { name = 'Amount', value = '$' .. amount } })
end

-- The drinks somebody still feels.
local function had(cid, now)
    local left = {}
    for _, at in ipairs(drinks[cid] or {}) do if at > now then left[#left + 1] = at end end
    drinks[cid] = #left > 0 and left or nil
    return left
end

Biz.action('drink', Biz.ANY, function(src, _, key, b, d)
    if not D or not Config.Businesses[key].drinks then return fail('err_generic') end
    if b and Biz.trouble[key] then return fail('err_trouble') end
    if b and b.stock < 1 then return fail('err_empty') end
    local now = os.time()
    local list = had(d.citizenid, now)
    if #list >= D.Max then return fail('err_drunk') end
    local price = Biz.drinkPrice()
    local account = (d.money.cash or 0) >= price and 'cash' or (d.money.bank or 0) >= price and 'bank'
    if not account or not core:RemoveMoney(src, account, price, 'service:bar_drink') then return fail('err_money') end
    list[#list + 1] = now + D.WearOff * 60
    drinks[d.citizenid] = list
    local tax = Economy.Collect(price, 'sales tax: bar drink')
    if b then
        b.safe = b.safe + math.max(0, math.min(Biz.safeSize(b) - b.safe, math.floor(price - tax)))
        Biz.save(b)
    end
    if D.Thirst > 0 then core:AddNeed(src, 'thirst', D.Thirst) end
    guestLog(src, key, 'drink', 'Drink bought', price)
    return { ok = true, price = price, count = #list }
end)

Biz.action('tip', Biz.ANY, function(src, data, key, b, d)
    local tip = Config.Tip
    if not tip or not Config.Businesses[key].club then return fail('err_generic') end
    local now, amount = os.time(), data.big == true and tip.Big or tip.Small
    if tipped[src] and now - tipped[src] < tip.Cooldown then return fail('err_wait') end
    if b and Biz.trouble[key] then return fail('err_trouble') end
    if b and Biz.safeSize(b) - b.safe < amount then return fail('err_safe_full') end
    if (d.money.cash or 0) < amount or not core:RemoveMoney(src, 'cash', amount, 'service:club_tip') then return fail('err_cash') end
    tipped[src] = now
    if b then
        b.safe = b.safe + amount
        Biz.save(b)
    end
    guestLog(src, key, 'tip', 'Money thrown on stage', amount)
    return { ok = true, amount = amount }
end, function(def) return def.club and def.club.tip end)

AddEventHandler('playerDropped', function() tipped[source] = nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) tipped[src] = nil end)
-- Characters who have not been back since their drinks wore off.
CreateThread(function()
    while true do
        Wait(600000)
        local now, list = os.time(), {}
        for cid in pairs(drinks) do list[#list + 1] = cid end
        for _, cid in ipairs(list) do had(cid, now) end
    end
end)
