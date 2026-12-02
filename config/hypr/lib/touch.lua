-- lib/touch.lua -- touchscreen gestures, through the hyprgrass plugin.
--
-- The same model as the touchpad: sideways scrolls the tape, vertical walks the
-- workspaces. Anything that moves something keeps it under the fingers.
-- docs/decisions/030-touch-gestures-use-hyprgrass.md has the why.

local M = {}

--- A live gesture that hands `move` the motion in whole logical pixels.
--- hyprgrass reports touchpad units: a monitor width is workspace_swipe_distance.
---@param move fun(dx: integer, dy: integer, mon: table)
---@param begin fun(e: table)|nil   gets the start event; `e.pos` is where the fingers started
---@param finish fun(e: table)|nil
---@return table
local function follow(move, begin, finish)
    local mon, sx, sy, rx, ry = nil, 1, 1, 0, 0

    return {
        -- No step here: Hyprland calls update with the same event straight after.
        start = function(e)
            local dist = hl.get_config("gestures.workspace_swipe_distance") or 300
            mon = e.monitor
            sx, sy, rx, ry = mon.width / dist, mon.height / dist, 0, 0
            if begin then begin(e) end
        end,
        update = function(e)
            rx = rx + e.delta.x * sx
            ry = ry + e.delta.y * sy
            local dx = rx >= 0 and math.floor(rx) or math.ceil(rx)
            local dy = ry >= 0 and math.floor(ry) or math.ceil(ry)
            rx, ry = rx - dx, ry - dy
            if dx ~= 0 or dy ~= 0 then move(dx, dy, mon) end
        end,
        finish = finish,
    }
end

--- The window on screen at (x, y) in layout coordinates: fullscreen, then the
--- topmost floating, then tiled.
---@return table|nil
local function window_at(x, y)
    local shown = {}
    for _, m in ipairs(hl.get_monitors()) do
        if m.active_workspace then shown[m.active_workspace.id] = true end
        if m.active_special_workspace then shown[m.active_special_workspace.id] = true end
    end

    local floating, tiled
    local windows = hl.get_windows()
    for i = #windows, 1, -1 do   -- later in the list is higher up
        local w = windows[i]
        if w.mapped and not w.hidden and w.workspace and shown[w.workspace.id]
            and x >= w.at.x and x < w.at.x + w.size.x
            and y >= w.at.y and y < w.at.y + w.size.y then
            if w.fullscreen and w.fullscreen ~= 0 then return w end
            if w.floating then floating = floating or w else tiled = tiled or w end
        end
    end
    return floating or tiled
end

--- A live gesture on the window under the fingers. hyprgrass holds the touches
--- back, so Hyprland never focuses what they land on.
---@param act fun(w: table, dx: integer, dy: integer, x: number, y: number, mon: table)
---@param finish fun(w: table|nil, e: table)|nil
---@return table
local function on_window(act, finish)
    local addr, x, y
    local function target()
        local w = addr and hl.get_active_window()
        return (w and w.address == addr) and w or nil
    end
    return follow(function(dx, dy, mon)
        x, y = x + dx, y + dy
        local w = target()
        if w then act(w, dx, dy, x, y, mon) end
    end, function(e)
        local w = window_at(e.pos.x, e.pos.y)
        addr, x, y = w and w.address, e.pos.x, e.pos.y
        if w then hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address })) end
    end, finish and function(e) finish(target(), e) end)
end

-- Floating: follows the fingers. Tiled: swaps into the place of the tiled
-- window under them, once per window, so unequal widths cannot swap it back.
local function drag()
    local last
    return on_window(function(w, dx, dy, x, y)
        if w.floating then
            hl.dispatch(hl.dsp.window.move({ x = dx, y = dy, relative = true }))
            return
        end
        local under = window_at(x, y)
        if not under or under.floating or under.address == w.address then
            last = nil
        elseif under.address ~= last then
            last = under.address
            hl.dispatch(hl.dsp.window.swap({ with = "address:" .. under.address }))
        end
    end)
end

-- A tiled window's width is its column's, as a fraction of the monitor.
local function resize(w, dx, dy, _, _, mon)
    if w.floating then
        hl.dispatch(hl.dsp.window.resize({ x = dx, y = dy, relative = true }))
        return
    end
    if dx ~= 0 then
        hl.dispatch(hl.dsp.layout(("colresize %+.4f"):format(dx / mon.width)))
    end
    if dy ~= 0 then
        hl.dispatch(hl.dsp.window.resize({ x = 0, y = dy, relative = true }))
    end
end

-- Closes the window under the fingers once they have come a quarter of the
-- screen down.
local function close()
    local down, height = 0, math.huge
    return on_window(function(_, _, dy, _, _, mon)
        down, height = down + dy, mon.height
    end, function(w, e)
        if w and not e.cancelled and down > height / 4 then
            hl.dispatch(hl.dsp.window.close({ window = "address:" .. w.address }))
        end
        down = 0
    end)
end

---@return boolean
local function has_touchscreen()
    for _, d in ipairs(hl.get_devices()) do
        if d.type == "touch" then return true end
    end
    return false
end

function M.setup()
    -- The first parse can come before the input devices exist, so the check is
    -- made when the session starts. Loading the plugin reloads the config.
    hl.on("hyprland.start", function()
        if has_touchscreen() then
            hl.exec_cmd("command -v hyprpm >/dev/null && hyprpm reload")
        end
    end)

    local hg = hl.plugin and hl.plugin.hyprgrass
    if not hg or not has_touchscreen() then return end

    hg.gesture({
        pattern = { kind = "swipe", fingers = 3, direction = "horizontal" },
        action  = follow(function(dx)
            hl.dispatch(hl.dsp.layout(("move %+d"):format(dx)))
        end),
    })

    -- hyprgrass maps a monitor of travel onto the whole swipe: already 1:1.
    hg.gesture({
        pattern = { kind = "swipe", fingers = 3, direction = "vertical" },
        action  = "workspace",
    })

    hg.gesture({
        pattern = { kind = "swipe", fingers = 4, direction = "down" },
        action  = close(),
    })

    -- Two fingers reach the app, which opens its context menu first.
    hg.gesture({
        pattern = { kind = "longpress", fingers = 3, direction = "swipe" },
        action  = drag(),
    })
    hg.gesture({
        pattern = { kind = "longpress", fingers = 4, direction = "swipe" },
        action  = on_window(resize),
    })
end

return M
