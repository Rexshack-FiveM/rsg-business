Config = {}

Config.UseTarget = true      -- rsg-target on the NPC; without it a marker and the E key are used
Config.Distance = 3.0        -- metres from the NPC to open the panel
Config.Npc = { Scenario = 'WORLD_HUMAN_STAND_IMPATIENT', Range = 25.0 } -- the person at each bar, made within Range metres; false for an invisible spot
Config.MaxPerPlayer = 1      -- businesses one character may own
Config.SellBack = 0.5        -- part of the price paid that comes back on selling (upgrades are not refunded)
Config.RefundRemoved = true  -- a business taken out of shared/locations.lua: its owner gets the price paid and the safe back at the next login
Config.PayTo = 'bank'        -- where money taken out of the safe and run pay goes: 'bank' or 'cash'
Config.CancelCommand = 'barcancel'            -- drops the supply run you are on (false for none)
Config.ReleaseCommand = 'businessrelease'     -- staff: /businessrelease <business>, puts it up for sale again without paying the owner
Config.Ace = 'rsg.admin'
Config.Blip = { sprite = 93, scale = 0.8, mine = 5, forSale = 3, other = 0 } -- false for none
Config.BlipOwner = '%s (%s)' -- name on the map once it has an owner: the business, then the owner. false leaves the owner out
Config.SaleSign = 'prop_forsale_dyn_01'       -- stands at a business without an owner (false for none)

-- Trading. Every Minutes minutes a business with stock sells one unit and the money goes into the safe.
-- It also trades while the owner is offline, but stops when the stock is empty or the safe is full.
Config.Trade = {
    Minutes = 10,
    StartStock = 12,
    Stock = 60,              -- units that fit before upgrades
    SafeUnits = 150,         -- the safe holds this many times what one unit sells for
    LowStock = 6,            -- the team is told when the stock drops to this
    PopularityStart = 50,
    PopularityLoss = 0.25,   -- lost with every sale; twice as much while there is no stock
    IncomeAtZero = 0.6,      -- income at popularity 0 and at 100, times the price of a unit (shared/locations.lua)
    IncomeAtFull = 1.2,
}

-- Upgrades: the price of each level is a part of what the owner paid for the business.
Config.Upgrades = {
    storage   = { prices = { 0.10, 0.20 }, add = 30 },    -- more units of stock per level
    equipment = { prices = { 0.15, 0.30 }, add = 0.15 },  -- more income per level
    staff     = { prices = { 0.08, 0.16 }, add = 0.30 },  -- less popularity lost per level
    security  = { prices = { 0.08, 0.16 }, add = 0.40 },  -- longer between robberies and attacks per level
}

-- A live band, booked at the panel and paid from the safe. Every sale while it plays raises the popularity instead of
-- lowering it. Needs a `stage` in shared/locations.lua. false for none.
Config.Band = {
    Price = 150, Minutes = 60,
    Cooldown = 60,           -- minutes after a night before the next one can be booked
    Popularity = 3,          -- gained with every sale while the band plays
    Range = 25.0,            -- metres from the stage at which a player's game shows it
    DrumKit = true,          -- places a drum kit; false when the stage of your map already has one
    Radio = 'RADIO_04_PUNK', -- station the band plays along to (Channel X); false for none
}

-- The stage show of a club (a business with a `club` in shared/locations.lua). Booked at the panel and paid from the safe,
-- like the band. Without a show one dancer is on stage; during a show every pole is taken and the customers tip. false for none.
Config.Show = {
    Price = 250, Minutes = 60, Cooldown = 60,
    Popularity = 3,          -- gained with every sale during the show
    Tips = 0.25,             -- customers' tips with every sale during the show, as a part of that sale; they go into the safe
}
Config.Club = {
    Range = 35.0,            -- metres from the middle of the club at which a player's game shows the people inside
    Customers = 4, ShowCustomers = 9, -- customers without and during a show, at most the spots in shared/locations.lua
    Rules = true,            -- the bouncer puts out visitors who stay on the stage or keep a weapon out; owner and staff may
    Grace = 8,               -- seconds to stop after the warning
    Exempt = { police = true }, -- jobs that may
}

-- Drinks at the bar of a business with a `drinks` in shared/locations.lua. The money goes into the safe when it has an owner.
Config.Drinks = {
    Price = 15,              -- before rsg-economy's service multiplier and tax
    Thirst = 10,
    Max = 4,                 -- the bar stops serving somebody with this many drinks in them
    WearOff = 4,             -- minutes until one drink has worn off
    Effects = true,          -- unsteady walk and camera from the second drink on
}
-- What a player can throw on stage, from cash into the safe.
Config.Tip = { Small = 10, Big = 100, Cooldown = 5 } -- Cooldown: seconds between two tips

Config.Team = { Max = 5, MaxWage = 250 } -- staff per business, and the most the owner can set as pay for one supply run

-- Free supplies: drive to the pickup, take the van and bring it back in one piece.
Config.Run = {
    Van = 'benson', Plate = 'BAR', Fuel = 100,
    Units = 24,              -- stock in a full load
    CarefulDamage = 100,     -- body damage (of 1000) up to which nothing is lost
    FullDamage = 700,        -- at this much damage only MinShare is left
    MinShare = 0.25,
    Popularity = 5, PopularityCareful = 8,
    Cooldown = 600,          -- seconds between two runs for the same business
    Timeout = 2700,          -- seconds for one run
    SpawnDistance = 200.0,   -- the van appears when the driver is this close
    DropRadius = 9.0,
    MaxSpeed = 50.0,         -- m/s; a faster delivery is refused and reported to rsg-anticheat
}

-- Bought supplies: paid from the safe, delivered without any work.
Config.Order = { Units = 24, PriceShare = 0.45, Minutes = 20 } -- PriceShare: part of what a unit sells for

-- Robberies and attacks. They only happen while the owner or staff are online.
Config.Trouble = {
    Enabled = true,
    MinMinutes = 90, MaxMinutes = 210, -- time with somebody of the team online between two of them
    RespondSeconds = 600,    -- time to get to the business
    RespondDistance = 90.0,  -- it starts when somebody of the team is this close
    LimitSeconds = 480,      -- time to finish it from then on
    LeaveDistance = 300.0,   -- attack: lost when the whole team is further away than this
    PopularityWon = 5, PopularityLost = 8,
    Robbery = { MinSafe = 200, Share = 0.25, EscapeDistance = 450.0, Ped = 'a_m_m_eastsa_02', Cars = { 'asea', 'premier', 'emperor', 'ingot' } },
    Attack = { MinStock = 5, Share = 0.3, Peds = 5, Accuracy = 10, Weapons = { 'WEAPON_BAT', 'WEAPON_KNIFE', 'WEAPON_PISTOL' } },
}

-- Reputation (needs rsg-reputation; its daily limits apply). false for none.
Config.Reputation = { track = 'business', run = 3, careful = 1, trouble = 2 }

Config.LogRows = 30          -- rows on the history tab
Config.LogKeepDays = 30

-- Discord log (rsg-core webhook channel "business").
Config.LogOwner = true       -- bought, sold, released
Config.LogMoney = true       -- money taken out of the safe
Config.LogAlert = 25000      -- this much or more gets the alert level
Config.LogManage = true      -- upgrades, staff, orders
Config.LogGuests = true      -- drinks and tips of players of LogGuestsMin or more
Config.LogGuestsMin = 100
Config.LogRuns = true
Config.LogTrouble = true
