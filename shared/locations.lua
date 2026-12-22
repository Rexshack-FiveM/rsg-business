-- Bars from the game's own property system. Names, places, pickups and attackers follow the game scripts.
-- price: before rsg-economy's shop multiplier and tax. unit: what one unit of stock sells for.
-- stage: where a live band plays (leave it out for none).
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
}

-- Where the vans with supplies stand (x, y, ground, heading).
Config.Pickups = {
    vector4(824.90, -1064.19, 26.99, 181.0),
    vector4(-669.60, -1198.66, 9.61, 126.4), vector4(-1465.58, -390.75, 37.52, 123.5), vector4(797.75, -1793.01, 28.32, 226.2),
    vector4(806.32, -2017.45, 28.22, 82.6),
}
