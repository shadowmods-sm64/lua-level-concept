-- name: Lua Level Test
-- description: Builds a test arena from pure Lua collision (see level_test_entry.lvl.lua) with a debug wireframe. Use /testlevel.

------------------------------------------------------------------------
-- Load the level description
------------------------------------------------------------------------
local function load_level()
    -- The dots in the file name may confuse require(), so try a few spellings.
    for _, name in ipairs({ "level_test_entry.lvl", "level_test_entry.lvl.lua", "level_test_entry" }) do
        local ok, res = pcall(require, name)
        if ok and type(res) == "table" then return res end
    end
    return nil
end

local LEVEL = load_level()
if LEVEL == nil then
    djui_chat_message_create("[LevelTest] Could not load level_test_entry.lvl.lua. Try renaming it to level_test_entry.lua")
    return
end

------------------------------------------------------------------------
-- State
------------------------------------------------------------------------
local FLIP = false         -- flip triangle winding if floors register as ceilings
local wire = true          -- debug wireframe overlay
local WIRE_RANGE = 2500    -- only draw triangles this close to Mario
local tris = {}            -- { a, b, c, color, cx, cy, cz }
local surfaces = {}        -- surfaces returned by smlua_collision_add_surface
local pendingBuild = false

------------------------------------------------------------------------
-- Geometry builders (all output triangles with outward-facing normals,
-- normal = (b - a) x (c - a), counter-clockwise when seen from outside)
------------------------------------------------------------------------
local function pt(o, x, y, z)
    return { x = math.floor(o.x + x + 0.5), y = math.floor(o.y + y + 0.5), z = math.floor(o.z + z + 0.5) }
end

local function tri(out, s, a, b, c)
    out[#out + 1] = { a = a, b = b, c = c, surf = s.surf, color = s.color }
end

local function quad(out, s, a, b, c, d)
    tri(out, s, a, b, c)
    tri(out, s, a, c, d)
end

local builders = {}

function builders.box(out, o, s)
    local x1, y1, z1 = s.p1[1], s.p1[2], s.p1[3]
    local x2, y2, z2 = s.p2[1], s.p2[2], s.p2[3]
    local function P(x, y, z) return pt(o, x, y, z) end
    quad(out, s, P(x1, y2, z1), P(x1, y2, z2), P(x2, y2, z2), P(x2, y2, z1)) -- top
    quad(out, s, P(x1, y1, z1), P(x2, y1, z1), P(x2, y1, z2), P(x1, y1, z2)) -- bottom
    quad(out, s, P(x2, y1, z1), P(x2, y2, z1), P(x2, y2, z2), P(x2, y1, z2)) -- +x
    quad(out, s, P(x1, y1, z1), P(x1, y1, z2), P(x1, y2, z2), P(x1, y2, z1)) -- -x
    quad(out, s, P(x1, y1, z2), P(x2, y1, z2), P(x2, y2, z2), P(x1, y2, z2)) -- +z
    quad(out, s, P(x1, y1, z1), P(x1, y2, z1), P(x2, y2, z1), P(x2, y1, z1)) -- -z
end

function builders.wedge(out, o, s)
    -- p1 = (x1, base y, z1), p2 = (x2, top y, z2); rises toward +x
    local x1, y0, z1 = s.p1[1], s.p1[2], s.p1[3]
    local x2, y1, z2 = s.p2[1], s.p2[2], s.p2[3]
    local function P(x, y, z) return pt(o, x, y, z) end
    quad(out, s, P(x1, y0, z1), P(x1, y0, z2), P(x2, y1, z2), P(x2, y1, z1)) -- slope
    quad(out, s, P(x2, y0, z1), P(x2, y1, z1), P(x2, y1, z2), P(x2, y0, z2)) -- back (+x)
    tri(out, s, P(x1, y0, z1), P(x2, y1, z1), P(x2, y0, z1))                 -- side (-z)
    tri(out, s, P(x1, y0, z2), P(x2, y0, z2), P(x2, y1, z2))                 -- side (+z)
    quad(out, s, P(x1, y0, z1), P(x2, y0, z1), P(x2, y0, z2), P(x1, y0, z2)) -- bottom
end

function builders.stairs(out, o, s)
    for i = 0, s.steps - 1 do
        builders.box(out, o, {
            p1 = { s.x + i * s.run, s.y, s.z1 },
            p2 = { s.x + (i + 1) * s.run, s.y + (i + 1) * s.rise, s.z2 },
            surf = s.surf, color = s.color,
        })
    end
end

function builders.pyramid(out, o, s)
    local cx, cz, y, r, h = s.c[1], s.c[2], s.y, s.r, s.h
    local function P(x, yy, z) return pt(o, x, yy, z) end
    local corners = {
        P(cx - r, y, cz - r), P(cx - r, y, cz + r), P(cx + r, y, cz + r), P(cx + r, y, cz - r),
    }
    local apex = P(cx, y + h, cz)
    for i = 1, 4 do
        tri(out, s, corners[i], corners[i % 4 + 1], apex)
    end
    quad(out, s, corners[1], corners[4], corners[3], corners[2]) -- base (faces down)
end

------------------------------------------------------------------------
-- Build / clear
------------------------------------------------------------------------
local function clear_level()
    for _, surf in ipairs(surfaces) do
        smlua_collision_delete_surface(surf)
    end
    surfaces = {}
    tris = {}
end

local function build_level()
    clear_level()
    local o = LEVEL.origin
    for _, s in ipairs(LEVEL.shapes) do
        local b = builders[s.kind]
        if b then b(tris, o, s) else djui_chat_message_create("[LevelTest] Unknown shape kind: " .. tostring(s.kind)) end
    end

    for _, t in ipairs(tris) do
        local a, b, c = t.a, t.b, t.c
        if FLIP then b, c = c, b end
        local surf = smlua_collision_add_surface(false, t.surf, a, b, c)
        if surf ~= nil then surfaces[#surfaces + 1] = surf end
        t.cx = (a.x + b.x + c.x) / 3
        t.cy = (a.y + b.y + c.y) / 3
        t.cz = (a.z + b.z + c.z) / 3
    end

    -- Self test: sample an empty part of the base floor (nothing else is built there)
    local st = LEVEL.selftest or { x = 1100, z = -1100 }
    local h = find_floor_height(o.x + st.x, o.y + 200, o.z + st.z)
    if math.abs(h - o.y) < 1 then
        djui_chat_message_create(string.format("[LevelTest] Built %d triangles. Floor test OK (%d).", #surfaces, h))
    else
        djui_chat_message_create(string.format("[LevelTest] Built %d triangles but floor test FAILED (got %d, expected %d). Winding may be wrong, try /testlevel flip", #surfaces, h, o.y))
    end
end

local function teleport_to_spawn()
    local m = gMarioStates[0]
    local o, sp = LEVEL.origin, LEVEL.spawn
    m.pos.x = o.x + sp.x
    m.pos.y = o.y + sp.y
    m.pos.z = o.z + sp.z
    m.vel.x, m.vel.y, m.vel.z = 0, 0, 0
    m.forwardVel = 0
    set_mario_action(m, ACT_FREEFALL, 0)
    skip_camera_interpolation()
end

------------------------------------------------------------------------
-- Hooks
------------------------------------------------------------------------
local function in_castle_grounds()
    return gNetworkPlayers[0].currLevelNum == LEVEL_CASTLE_GROUNDS
end

local function on_update()
    if pendingBuild and in_castle_grounds() and not is_transition_playing() then
        pendingBuild = false
        build_level()
        teleport_to_spawn()
    end
end

local function on_clear_areas()
    -- Surfaces are already gone when areas unload
    surfaces = {}
    tris = {}
end

local lineOut = { x = 0, y = 0, z = 0 }
local function project(p)
    local ok = djui_hud_world_pos_to_screen_pos(p, lineOut)
    return ok, lineOut.x, lineOut.y
end

local function on_hud_render()
    if not wire or #tris == 0 then return end
    djui_hud_set_resolution(RESOLUTION_DJUI)
    local m = gMarioStates[0]
    local r2 = WIRE_RANGE * WIRE_RANGE
    for _, t in ipairs(tris) do
        local dx, dy, dz = t.cx - m.pos.x, t.cy - m.pos.y, t.cz - m.pos.z
        if dx * dx + dy * dy + dz * dz < r2 then
            local ok1, x1, y1 = project(t.a)
            local ok2, x2, y2 = project(t.b)
            local ok3, x3, y3 = project(t.c)
            if ok1 and ok2 and ok3 then
                djui_hud_set_color(t.color[1], t.color[2], t.color[3], 255)
                djui_hud_render_line(x1, y1, x2, y2, 1)
                djui_hud_render_line(x2, y2, x3, y3, 1)
                djui_hud_render_line(x3, y3, x1, y1, 1)
            end
        end
    end
end

local function on_command(msg)
    if msg == "clear" then
        clear_level()
        djui_chat_message_create("[LevelTest] Cleared.")
    elseif msg == "probe" then
        local m = gMarioStates[0]
        local fh, f = find_floor(m.pos.x, m.pos.y + 50, m.pos.z)
        if f ~= nil then
            djui_chat_message_create(string.format("[LevelTest] floor y=%.0f type=%d normal=(%.2f, %.2f, %.2f)",
                fh, f.type, f.normal.x, f.normal.y, f.normal.z))
        else
            djui_chat_message_create("[LevelTest] no floor under Mario")
        end
        local ch, c = find_ceil(m.pos.x, m.pos.y + 50, m.pos.z)
        if c ~= nil then
            djui_chat_message_create(string.format("[LevelTest] ceiling y=%.0f normal=(%.2f, %.2f, %.2f)",
                ch, c.normal.x, c.normal.y, c.normal.z))
        end
    elseif msg == "wire" then
        wire = not wire
        djui_chat_message_create("[LevelTest] Wireframe " .. (wire and "on" or "off"))
    elseif msg == "flip" then
        FLIP = not FLIP
        djui_chat_message_create("[LevelTest] Winding flipped: " .. tostring(FLIP))
        if #tris > 0 then build_level() end
    elseif msg == "" or msg == "warp" then
        if in_castle_grounds() then
            build_level()
            teleport_to_spawn()
        else
            pendingBuild = true
            warp_to_level(LEVEL_CASTLE_GROUNDS, 1, 0)
        end
    else
        return false
    end
    return true
end

hook_event(HOOK_UPDATE, on_update)
hook_event(HOOK_ON_CLEAR_AREAS, on_clear_areas)
hook_event(HOOK_ON_HUD_RENDER, on_hud_render)
hook_chat_command("testlevel", "[warp|clear|wire|flip|probe] build the Lua test arena and teleport to it", on_command)