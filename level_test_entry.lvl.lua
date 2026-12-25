-- level_test_entry.lvl.lua
-- Pure data: describes the test arena. main.lua interprets it.
-- All coordinates are relative to `origin`. Y is up. Keep everything within about +/-8000 of origin.
--
-- Shape kinds:
--   box     { p1 = {x,y,z}, p2 = {x,y,z} }                      axis-aligned box (min/max corners)
--   wedge   { p1 = {x,y,z}, p2 = {x,y,z} }                      ramp rising toward +x (p1 = low end base, p2 = high end top)
--   stairs  { x, y, z1, z2, steps, rise, run }                  stairs rising toward +x
--   pyramid { c = {cx,cz}, y, r, h }                            square pyramid, r = half base width
--
-- `surf` is a SURFACE_* constant, `color` is only used for the debug wireframe.

return {
    name = "Shape Test",

    -- Where the arena is built. High above Castle Grounds so it doesn't touch vanilla geometry.
    origin = { x = 0, y = 4000, z = 0 },

    -- Where Mario is placed (relative to origin)
    spawn = { x = 0, y = 150, z = 0 },

    shapes = {
        -- Main floor, top surface at y = 0
        { kind = "box", p1 = { -1500, -60, -1500 }, p2 = { 1500, 0, 1500 }, surf = SURFACE_DEFAULT, color = { 120, 220, 120 } },

        -- Walkable ramp (300 high over 600 run, about 27 degrees)
        { kind = "wedge", p1 = { -1200, 0, -200 }, p2 = { -600, 300, 200 }, surf = SURFACE_DEFAULT, color = { 240, 200, 80 } },

        -- Stairs: 8 steps, 40 high, 100 deep
        { kind = "stairs", x = -400, y = 0, z1 = -150, z2 = 150, steps = 8, rise = 40, run = 100, surf = SURFACE_DEFAULT, color = { 230, 140, 60 } },

        -- Steep pyramid (about 53 degrees, Mario should slide off)
        { kind = "pyramid", c = { 600, -600 }, y = 0, r = 300, h = 400, surf = SURFACE_DEFAULT, color = { 200, 120, 220 } },

        -- Tall pillar
        { kind = "box", p1 = { 500, 0, 500 }, p2 = { 600, 500, 600 }, surf = SURFACE_DEFAULT, color = { 120, 160, 255 } },

        -- Low wall to jump over
        { kind = "box", p1 = { -300, 0, -1000 }, p2 = { 700, 150, -960 }, surf = SURFACE_DEFAULT, color = { 255, 255, 255 } },

        -- Floating platforms (jump staircase)
        { kind = "box", p1 = { -300, 250, 600 }, p2 = { -100, 270, 800 }, surf = SURFACE_DEFAULT, color = { 120, 255, 255 } },
        { kind = "box", p1 = { 0, 400, 700 }, p2 = { 200, 420, 900 }, surf = SURFACE_DEFAULT, color = { 120, 255, 255 } },
        { kind = "box", p1 = { 300, 550, 800 }, p2 = { 500, 570, 1000 }, surf = SURFACE_DEFAULT, color = { 120, 255, 255 } },

        -- Very slippery pad
        { kind = "box", p1 = { -1400, 0, -1400 }, p2 = { -900, 20, -900 }, surf = SURFACE_VERY_SLIPPERY, color = { 150, 200, 255 } },

        -- Burning pad
        { kind = "box", p1 = { 900, 0, 900 }, p2 = { 1300, 10, 1300 }, surf = SURFACE_BURNING, color = { 255, 80, 40 } },
    },
}
