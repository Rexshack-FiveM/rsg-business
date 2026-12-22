-- Bars from the game's own property system. Names, places, pickups and attackers follow the game scripts.
-- price: before rsg-economy's shop multiplier and tax. unit: what one unit of stock sells for.
-- stage: where a live band plays (leave it out for none).
-- club: a club with dancers, bouncers and customers (see the Vanilla Unicorn). drinks = true: players can buy drinks from the npc.
-- npc: the person who opens the panel (x, y, floor, heading), ped: their model. sign: the for sale sign. drop: where the van is unloaded (ground).
Config.Businesses = {
    tequilala = {
        label = 'Tequi-la-la', price = 175000, unit = 57,
        npc = vector4(-561.91, 286.58, 81.18, 265.0), ped = 's_m_y_barman_01',
        sign = vector4(-560.38, 274.55, 82.02, -4.6), drop = vector3(-560.02, 301.15, 82.14),
        pickups = { 1, 2, 3, 4, 5 }, gang = 'g_m_y_mexgoon_02',
        -- For the live band: act is sing, guitar (with a prop) or drums. at: x, y, floor, heading.
        stage = {
            centre = vector3(-551.5, 284.5, 82.0), kit = vector4(-550.89, 284.21, 81.98, -75.0),
            band = {
                { act = 'drums', ped = 'a_m_y_hipster_03', at = vector4(-549.95, 284.37, 81.98, 95.0) },
                { act = 'sing', ped = 'a_m_y_hipster_02', at = vector4(-551.95, 284.55, 81.98, 90.0) },
                { act = 'guitar', ped = 'g_m_y_lost_02', at = vector4(-551.75, 282.60, 81.98, 80.0), prop = 'prop_el_guitar_01' },
                { act = 'guitar', ped = 'u_m_m_willyfist', at = vector4(-551.55, 286.60, 81.98, 100.0), prop = 'sf_prop_sf_el_guitar_02a' },
            },
        },
        attack = { vector4(-543.64, 303.54, 82.02, 231.6), vector4(-563.50, 303.36, 82.19, 191.7), vector4(-547.99, 299.53, 82.02, 170.3),
            vector4(-551.75, 301.21, 82.12, 132.7), vector4(-549.74, 303.09, 82.10, 167.6), vector4(-558.47, 303.04, 82.23, 161.1) },
    },
    -- The places come from the game's own scripts for the club, except the sign.
    vanillaunicorn = {
        label = 'Vanilla Unicorn', price = 300000, unit = 95, blip = 121, drinks = true,
        npc = vector4(128.78, -1282.80, 28.27, 116.99), ped = 's_f_y_bartender_01',
        idle = { 'mini@strip_club@drink@idle_a', 'idle_a_bartender' },
        sign = vector4(134.50, -1298.50, 28.23, 30.0), drop = vector3(135.47, -1309.90, 28.05),
        pickups = { 1, 2, 3, 4, 5 }, gang = 'g_m_y_ballaorig_01',
        club = {
            centre = vector3(114.64, -1290.34, 29.68),
            -- The doors are unlocked: model, x, y, z.
            doors = { { 'prop_strip_door_01', vector3(127.96, -1298.51, 29.42) }, { 'prop_magenta_door', vector3(96.09, -1284.85, 29.43) } },
            -- Where the dance starts at each pole. Without a show only the first is used. Models: everyday and sports clothes.
            poles = { vector4(112.86, -1286.91, 28.46, -60.0), vector4(104.44, -1294.14, 29.258, -60.0), vector4(102.50, -1290.78, 29.258, -60.0) },
            dancers = { 'a_f_y_fitness_02', 'a_f_y_vinewood_04', 'a_f_y_hipster_02' },
            dj = { ped = 'a_m_y_hipster_01', at = vector4(120.89, -1280.67, 28.48, 129.69) },
            bouncer = { ped = 's_m_m_bouncer_01', at = vector4(118.78, -1295.56, 28.27, 35.24) },
            door = { ped = 's_m_m_bouncer_01', at = vector4(130.56, -1298.85, 28.24, 200.48) }, -- in front of the entrance
            out = vector4(129.09, -1307.69, 28.18, 210.0), -- where somebody who is put out ends up
            tip = vector4(115.115, -1286.076, 27.26, 107.4), -- where players throw money
            rail = { vector4(114.609, -1289.88, 27.26, 35.3), vector4(111.156, -1284.13, 27.26, 210.9) }, -- customers who lean on the stage
            -- Seats of customers. The way they face comes from the game's own seat there.
            seats = { vector3(106.85, -1286.84, 27.73), vector3(110.08, -1291.60, 27.73), vector3(104.90, -1288.02, 27.73), vector3(108.99, -1292.22, 27.73),
                vector3(108.48, -1285.92, 27.73), vector3(121.31, -1283.91, 27.72), vector3(122.82, -1286.49, 27.72) },
            customers = { 'a_m_y_business_01', 'a_m_y_hipster_02', 'a_m_y_business_02', 'a_m_m_soucent_04', 'a_f_y_business_02', 'a_m_y_vinewood_03' },
            -- The stage: from, to, width.
            stage = { { vector3(111.19, -1287.89, 27.46), vector3(113.58, -1286.54, 27.46), 4.36 }, { vector3(103.12, -1292.54, 28.26), vector3(113.58, -1286.54, 27.46), 2.3 },
                { vector3(101.72, -1293.39, 28.26), vector3(104.40, -1291.79, 28.26), 7.49 } },
            -- The drink at the bar: x, y, z, turn.
            bar = vector4(130.19, -1283.79, 30.09, 30.0),
        },
        attack = { vector4(129.09, -1307.69, 28.18, 30.0), vector4(132.71, -1304.90, 28.20, 30.0), vector4(128.39, -1303.75, 28.23, 30.0),
            vector4(135.12, -1302.60, 28.19, 60.0), vector4(136.62, -1308.91, 28.00, 30.0) },
    },
}

-- Where the vans with supplies stand (x, y, ground, heading).
Config.Pickups = {
    vector4(824.90, -1064.19, 26.99, 181.0),
    vector4(-669.60, -1198.66, 9.61, 126.4), vector4(-1465.58, -390.75, 37.52, 123.5), vector4(797.75, -1793.01, 28.32, 226.2),
    vector4(806.32, -2017.45, 28.22, 82.6),
}
