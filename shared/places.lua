-- Where everything is. Places and headings come from the game's own scripts (am_mp_car_meet_property.c, am_mp_car_meet_sandbox.c,
-- tuner_sandbox_activity.c), except the ones marked as an estimate. The building and the track are part of the game; rsg-ipl loads them.
Places = {
    -- The hall and the test track are far below and inside the hills: a player is in one of them when they are between these corners.
    hall = { low = vector3(-2225.5, 980.0, -29.9), high = vector3(-1831.0, 1241.5, -9.4) },
    track = { low = vector3(-2225.5, 972.0, 23.0), high = vector3(-1831.0, 1249.0, 43.7) },

    -- door: where you go in. foot, cars: where you come out.
    outside = { door = vector3(779.3, -1867.5, 28.3), foot = vector4(784.37, -1869.01, 28.22, 265.0),
        cars = { vector4(785.45, -1868.11, 28.21, 264.0), vector4(793.40, -1868.95, 28.17, 264.0) } }, -- the second one is an estimate
    inside = { door = vector3(-2220.2, 1158.7, -24.26), foot = vector4(-2218.29, 1154.02, -24.26, 233.9),
        cars = { vector4(-2220.2, 1158.7, -23.3, 177.9), vector4(-2220.2, 1150.5, -23.3, 177.9) } }, -- the second one is an estimate
    -- Between the hall and the track.
    toTrack = { door = vector3(-2146.5, 1106.2, -25.0) }, -- you arrive on a free place of Grid
    toHall = { door = vector3(-2140.46, 1106.02, 24.66), foot = vector4(-2155.67, 1109.67, -25.37, 90.0),
        cars = { vector4(-2155.67, 1106.12, -24.78, 90.0), vector4(-2162.70, 1106.12, -24.78, 90.0) } }, -- the second one is an estimate

    organiser = vector4(-2175.30, 1108.37, -25.36, 116.5), -- Mimi, who sells the membership and knows everything
    interior = vector3(-2000.0, 1113.21, -25.36),
}

-- The parking places in the hall. visitor: a car of the meet stands there, the others are for players.
Slots = {
    { pos = vector4(-2207.98, 1086.28, -23.82, 89.23) },
    { pos = vector4(-2207.75, 1089.48, -23.62, 275.12), visitor = true },
    { pos = vector4(-2207.28, 1115.90, -24.00, 90.04) },
    { pos = vector4(-2199.39, 1117.98, -23.78, 116.48), visitor = true },
    { pos = vector4(-2186.74, 1105.18, -23.61, 150.10) },
    { pos = vector4(-2186.76, 1090.04, -24.00, 270.57), visitor = true },
    { pos = vector4(-2186.85, 1093.02, -23.70, 92.34) },
    { pos = vector4(-2165.59, 1096.14, -25.02, 90.99) },
    { pos = vector4(-2165.79, 1089.57, -25.01, 92.74) },
    { pos = vector4(-2187.24, 1116.95, -23.97, 264.42), visitor = true },
    { pos = vector4(-2199.15, 1089.31, -24.00, 267.01) },
    { pos = vector4(-2207.57, 1112.84, -23.61, 85.86), visitor = true },
    { pos = vector4(-2207.49, 1124.02, -23.90, 49.90) },
    { pos = vector4(-2207.49, 1128.50, -23.82, 132.70) },
    { pos = vector4(-2157.59, 1085.96, -24.71, 270.58), visitor = true },
    { pos = vector4(-2178.51, 1138.23, -24.72, 245.25) },
    { pos = vector4(-2178.34, 1134.15, -24.74, 74.88), visitor = true },
    { pos = vector4(-2199.79, 1126.04, -23.91, 93.00) },
    { pos = vector4(-2196.21, 1139.16, -23.83, 278.28), visitor = true },
    { pos = vector4(-2187.09, 1082.95, -23.70, 81.74) },
    { pos = vector4(-2199.93, 1073.35, -23.82, 250.01), visitor = true },
    { pos = vector4(-2186.90, 1120.12, -23.97, 91.55) },
    { pos = vector4(-2186.92, 1126.97, -23.63, 92.35) },
    { pos = vector4(-2157.67, 1088.98, -25.02, 269.28) },
    { pos = vector4(-2165.56, 1122.99, -24.94, 86.24) },
    { pos = vector4(-2177.77, 1082.61, -24.72, 269.65) },
    { pos = vector4(-2178.33, 1095.95, -24.93, 108.36), visitor = true },
    { pos = vector4(-2177.44, 1103.56, -24.81, 285.10) },
    { pos = vector4(-2177.86, 1112.46, -24.81, 279.00), visitor = true },
    { pos = vector4(-2178.00, 1115.81, -24.81, 270.00) },
    { pos = vector4(-2177.91, 1126.20, -24.58, 270.50) },
    { pos = vector4(-2157.62, 1122.99, -24.92, 294.54), visitor = true },
    { pos = vector4(-2165.87, 1082.99, -25.10, 89.86) },
    { pos = vector4(-2165.86, 1099.12, -25.02, 90.38), visitor = true },
    { pos = vector4(-2165.73, 1116.06, -24.74, 92.45) },
    { pos = vector4(-2165.71, 1113.01, -24.72, 84.78) },
    { pos = vector4(-2157.41, 1092.66, -25.02, 273.08), visitor = true },
    { pos = vector4(-2157.49, 1099.39, -24.57, 269.77) },
    { pos = vector4(-2157.77, 1119.50, -24.74, 87.79) },
    { pos = vector4(-2153.24, 1073.69, -25.00, 346.32) },
    { pos = vector4(-2144.74, 1078.30, -24.81, 99.44) },
    { pos = vector4(-2144.24, 1146.94, -24.94, 282.97), visitor = true },
    { pos = vector4(-2144.35, 1088.62, -24.93, 267.48), visitor = true },
    { pos = vector4(-2144.51, 1091.56, -24.85, 87.33) },
    { pos = vector4(-2178.01, 1092.90, -24.92, 90.00) },
    { pos = vector4(-2154.18, 1140.53, -25.01, 353.24) },
    { pos = vector4(-2157.52, 1112.61, -25.01, 275.95) },
    { pos = vector4(-2169.71, 1073.66, -25.00, 12.14) },
    { pos = vector4(-2215.45, 1095.95, -23.87, 0.00) },
    { pos = vector4(-2186.99, 1130.10, -23.46, 93.53) },
}
-- The places whose cars play the music of the meet: number of the place and number of the game's speaker.
Music = { [19] = 1, [21] = 2, [27] = 3, [42] = 4, [43] = 5 }

-- Places along the wall of the test track, for arriving cars, test cars and the start of a checkpoint dash.
Grid = {
    vector4(-2121.07, 1103.78, 24.66, 270.00),
    vector4(-2121.30, 1100.07, 24.66, 266.60),
    vector4(-2121.52, 1095.72, 24.66, 266.60),
    vector4(-2121.38, 1091.13, 24.66, 267.80),
    vector4(-2122.53, 1082.59, 24.66, 267.80),
    vector4(-2122.74, 1078.35, 24.66, 267.80),
    vector4(-2122.88, 1073.87, 24.66, 267.80),
    vector4(-2122.75, 1069.99, 24.66, 267.80),
    vector4(-2121.89, 1066.05, 24.66, 267.80),
    vector4(-2121.55, 1107.56, 24.66, 272.60),
    vector4(-2121.55, 1114.96, 24.66, 272.60),
    vector4(-2121.29, 1119.57, 24.66, 272.60),
    vector4(-2120.85, 1124.45, 24.66, 272.60),
    vector4(-2121.41, 1128.78, 24.66, 268.40),
    vector4(-2121.33, 1133.19, 24.66, 268.40),
    vector4(-2121.69, 1139.38, 24.66, 269.60),
    vector4(-2121.68, 1143.10, 24.66, 269.60),
    vector4(-2121.15, 1147.12, 24.66, 269.60),
    vector4(-2121.63, 1151.37, 24.66, 273.80),
    vector4(-2122.23, 1156.92, 24.66, 268.20),
    vector4(-2122.15, 1163.82, 24.66, 272.40),
    vector4(-2121.86, 1168.12, 24.66, 272.40),
    vector4(-2121.63, 1172.13, 24.66, 272.40),
    vector4(-2121.85, 1176.43, 24.67, 272.40),
    vector4(-2121.64, 1180.86, 24.67, 270.40),
    vector4(-2122.38, 1056.44, 24.66, 270.40),
    vector4(-2122.47, 1052.63, 24.66, 270.40),
    vector4(-2122.08, 1048.73, 24.66, 270.40),
    vector4(-2125.38, 1044.57, 24.67, 270.40),
    vector4(-2127.11, 1039.37, 24.67, 270.40),
    vector4(-2129.00, 1039.37, 24.67, 270.40),
    vector4(-2130.11, 1039.37, 24.67, 270.40),
}
DashStart = { 7, 4, 1, 14 } -- numbers from Grid, far enough apart

-- The time trial: the first one is the start and the finish.
Trial = {
    vector3(-2088.00, 1120.43, 24.67),
    vector3(-2092.30, 1063.03, 24.67),
    vector3(-2117.46, 1007.83, 24.67),
    vector3(-2062.43, 1005.88, 24.67),
    vector3(-2047.25, 1121.41, 24.67),
    vector3(-2023.68, 1026.21, 24.67),
    vector3(-1849.71, 1035.92, 24.67),
    vector3(-1913.47, 1061.54, 24.67),
    vector3(-1853.69, 1082.72, 24.67),
    vector3(-1862.63, 1224.53, 24.67),
    vector3(-1887.60, 1149.94, 24.67),
    vector3(-1994.16, 1142.10, 24.67),
    vector3(-1991.90, 1075.80, 24.67),
    vector3(-1938.77, 1082.35, 24.67),
    vector3(-1949.69, 1199.32, 24.67),
    vector3(-2016.87, 1172.23, 24.67),
    vector3(-2057.99, 1199.12, 24.67),
    vector3(-2123.12, 1211.67, 24.67),
    vector3(-2089.23, 1214.85, 24.67),
}

-- One-on-one: two pairs of lanes, so two races can go on at the same time. Racers go to far and back, and finish at `finish`.
Lanes = {
    { finish = vector3(-1894.09, 1148.89, 24.67), { start = vector4(-2127.0, 1152.25, 24.67, 270.0), far = vector3(-1853.65, 1158.55, 24.67), near = vector3(-2116.60, 1163.72, 24.67) },
        { start = vector4(-2127.0, 1144.98, 24.67, 270.0), far = vector3(-1853.65, 1138.55, 24.67), near = vector3(-2116.60, 1133.47, 24.67) } },
    { finish = vector3(-1894.09, 1073.39, 24.67), { start = vector4(-2127.0, 1078.99, 24.67, 270.0), far = vector3(-1853.65, 1084.30, 24.67), near = vector3(-2116.60, 1088.72, 24.67) },
        { start = vector4(-2127.0, 1069.42, 24.67, 270.0), far = vector3(-1853.65, 1063.80, 24.67), near = vector3(-2116.60, 1059.72, 24.67) } },
}

-- Checkpoint dash: the checkpoints are picked from a field of 10 by 10 points.
Field = { origin = vector3(-1850.69, 998.05, 24.67), x = -30.0, y = 25.0, count = 10, gap = 3 }

function InBox(pos, box)
    return pos.x > box.low.x and pos.x < box.high.x and pos.y > box.low.y and pos.y < box.high.y and pos.z > box.low.z and pos.z < box.high.z
end
function ZoneAt(pos) return InBox(pos, Places.hall) and 'hall' or InBox(pos, Places.track) and 'track' or nil end

-- The checkpoints of one racer in a one-on-one race.
function LanePoints(lane, side, legs)
    local L, list = Lanes[lane], {}
    for i = 1, legs do list[i] = i == legs and L.finish or i % 2 == 1 and L[side].far or L[side].near end
    return list
end

function LevelOf(points)
    local n = 1
    for i, l in ipairs(Config.Levels) do if points >= l.at then n = i end end
    return n
end
