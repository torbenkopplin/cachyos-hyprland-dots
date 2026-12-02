-- lib/touch.lua -- touchscreen gestures, through the hyprgrass plugin.
--
-- The same model as the touchpad: sideways scrolls the tape, vertical walks the
-- workspaces. Anything that moves something keeps it under the fingers.
-- docs/decisions/030-touch-gestures-use-hyprgrass.md has the why.

local M = {}

--- Hyprgrass's live gestures report touchpad units, where a whole monitor width
--- is gestures.workspace_swipe_distance. Returns a live gesture that hands
--- `move` the motion in whole pixels instead, carrying the remainder over.
--- `begin`, if given, gets the start event (its `pos` is where the fingers are).
---@param move fun(dx: integer, dy: integer)
---@param begin fun(e: table)|nil
---@return table
local function follow(move, begin)
    local sx, sy, rx, ry = 1, 1, 0, 0

    local function step(e)
        rx = rx + e.delta.x * sx
        ry = ry + e.delta.y * sy
        local dx = rx >= 0 and math.floor(rx) or math.ceil(rx)
        local dy = ry >= 0 and math.floor(ry) or math.ceil(ry)
        rx, ry = rx - dx, ry - dy
        if dx ~= 0 or dy ~= 0 then move(dx, dy) end
    end

    return {
        start = function(e)
            local dist = hl.get_config("gestures.workspace_swipe_distance") or 300
            sx, sy, rx, ry = e.monitor.width / dist, e.monitor.height / dist, 0, 0
            if begin then begin(e) end
            step(e)
        end,
        update = step,
    }
end

--- The window on screen at (x, y) in layout coordinates, a floating one first.
---@return table|nil
local function window_at(x, y)
    local shown = {}
    for _, m in ipairs(hl.get_monitors()) do
        if m.active_workspace then shown[m.active_workspace.id] = true end
        if m.special_workspace then shown[m.special_workspace.id] = true end
    end

    local tiled
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and not w.hidden and w.workspace and shown[w.workspace.id]
            and x >= w.at.x and x < w.at.x + w.size.x
            and y >= w.at.y and y < w.at.y + w.size.y then
            if w.floating then return w end
            tiled = tiled or w
        end
    end
    return tiled
end

--- A live gesture that acts on the window under the fingers. Hyprgrass's own
--- long-press mouse binds start the drag before moving the pointer, so they
--- pick whatever window the pointer was last over.
---@param act fun(w: table, dx: integer, dy: integer, x: number, y: number)
---@return table
local function on_window(act)
    local addr, x, y
    return follow(function(dx, dy)
        x, y = x + dx, y + dy
        local w = addr and hl.get_active_window()
        if w and w.address == addr then act(w, dx, dy, x, y) end
    end, function(e)
        local w = window_at(e.pos.x, e.pos.y)
        addr, x, y = w and w.address, e.pos.x, e.pos.y
        if w then hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address })) end
    end)
end

-- Floating: follows the fingers. Tiled: takes the place of whatever tiled window
-- the fingers are over, so it ends up where they let go.
local function drag(w, dx, dy, x, y)
    if w.floating then
        hl.dispatch(hl.dsp.window.move({ x = dx, y = dy, relative = true }))
        return
    end
    local under = window_at(x, y)
    if under and not under.floating and under.address ~= w.address then
        hl.dispatch(hl.dsp.window.swap({ with = "address:" .. under.address }))
    end
end

-- A tiled window's width is its column's, as a fraction of the monitor.
local function resize(w, dx, dy)
    if w.floating then
        hl.dispatch(hl.dsp.window.resize({ x = dx, y = dy, relative = true }))
        return
    end
    local mon = hl.get_active_monitor()
    if dx ~= 0 and mon then
        hl.dispatch(hl.dsp.layout(("colresize %+.4f"):format(dx / mon.width)))
    end
    if dy ~= 0 then
        hl.dispatch(hl.dsp.window.resize({ x = 0, y = dy, relative = true }))
    end
end

function M.setup()
    local hg = hl.plugin and hl.plugin.hyprgrass
    if not hg then return end

    hg.gesture({
        pattern = { kind = "swipe", fingers = 3, direction = "horizontal" },
        action  = follow(function(dx)
            hl.dispatch(hl.dsp.layout(("move %+d"):format(dx)))
        end),
    })

    -- Hyprgrass maps a full monitor of travel onto the whole swipe, so this one
    -- already follows the fingers.
    hg.gesture({
        pattern = { kind = "swipe", fingers = 3, direction = "vertical" },
        action  = "workspace",
    })

    hg.gesture({
        pattern = { kind = "swipe", fingers = 4, direction = "down" },
        action  = "close",
    })

    -- Three fingers and up never reach the app; two do, and the app opens its
    -- context menu first.
    hg.gesture({
        pattern = { kind = "longpress", fingers = 3, direction = "swipe" },
        action  = on_window(drag),
    })
    hg.gesture({
        pattern = { kind = "longpress", fingers = 4, direction = "swipe" },
        action  = on_window(resize),
    })
end

return M
