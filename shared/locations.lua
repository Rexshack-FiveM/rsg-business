-- The four bars of the game's own property system. Names, places, pickups and attackers follow the game scripts.
-- price: before rsg-economy's shop multiplier and tax. unit: what one unit of stock sells for.
-- sign: the for sale sign and the panel (x, y, ground, heading). drop: where the van is unloaded (ground).
Config.Businesses = {
    tequilala = {
        label = 'Tequi-la-la', price = 175000, unit = 57,
        sign = vector4(-560.38, 274.55, 82.02, -4.6), drop = vector3(-560.02, 301.15, 82.14),
        pickups = { 3, 4, 5, 6, 7 }, gang = 'g_m_y_mexgoon_02',
        attack = { vector4(-543.64, 303.54, 82.02, 231.6), vector4(-563.50, 303.36, 82.19, 191.7), vector4(-547.99, 299.53, 82.02, 170.3),
            vector4(-551.75, 301.21, 82.12, 132.7), vector4(-549.74, 303.09, 82.10, 167.6), vector4(-558.47, 303.04, 82.23, 161.1) },
    },
    pitchers = {
        label = 'Pitchers', price = 110000, unit = 40,
        sign = vector4(221.08, 340.78, 104.59, 159.6), drop = vector3(198.53, 342.24, 104.96),
        pickups = { 3, 4, 5, 6, 7 }, gang = 'g_m_y_ballaorig_01',
        attack = { vector4(231.28, 345.21, 104.39, 324.6), vector4(236.51, 339.32, 104.53, 112.8), vector4(224.33, 348.30, 104.45, 165.7),
            vector4(234.10, 341.67, 104.53, 110.0), vector4(229.00, 344.37, 104.54, 153.6), vector4(221.38, 346.37, 104.57, 165.8) },
    },
    hookies = {
        label = 'Hookies', price = 90000, unit = 33,
        sign = vector4(-2201.40, 4291.00, 47.32, -94.0), drop = vector3(-2169.83, 4277.37, 47.96),
        pickups = { 1, 2 }, gang = 'g_m_y_lost_01',
        attack = { vector4(-2215.32, 4275.05, 46.48, 17.0), vector4(-2195.43, 4262.31, 47.27, 241.4), vector4(-2200.85, 4268.19, 47.31, 331.2),
            vector4(-2202.82, 4294.15, 47.45, 263.7), vector4(-2196.27, 4265.06, 47.34, 325.5), vector4(-2204.49, 4290.06, 47.38, 269.6) },
    },
    henhouse = {
        label = 'The Hen House', price = 45000, unit = 20,
        sign = vector4(-296.72, 6259.73, 30.49, 45.6), drop = vector3(-323.36, 6264.43, 30.45),
        pickups = { 1, 2 }, gang = 'g_m_y_korean_01',
        attack = { vector4(-325.11, 6263.83, 30.42, 196.0), vector4(-312.98, 6250.11, 30.49, 319.1), vector4(-326.18, 6268.34, 30.47, 262.0),
            vector4(-323.93, 6259.66, 30.35, 292.5), vector4(-318.78, 6259.58, 30.52, 295.1), vector4(-314.93, 6255.54, 30.52, 309.8) },
    },
}

-- Where the vans with supplies stand (x, y, ground, heading).
Config.Pickups = {
    vector4(642.22, 2774.89, 40.99, 273.1), vector4(-1916.12, 2060.31, 139.74, 256.8), vector4(824.90, -1064.19, 26.99, 181.0),
    vector4(-669.60, -1198.66, 9.61, 126.4), vector4(-1465.58, -390.75, 37.52, 123.5), vector4(797.75, -1793.01, 28.32, 226.2),
    vector4(806.32, -2017.45, 28.22, 82.6),
}
