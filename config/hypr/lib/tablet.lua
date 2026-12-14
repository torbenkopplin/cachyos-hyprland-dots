-- lib/tablet.lua -- the on-screen keyboard, and the fold switch that puts it away.
--
-- Squeekboard comes when summoned: a swipe up from the bottom edge shows it, a
-- swipe in from either side edge hides it, and unfolding hides it too.
-- docs/decisions/030-touch-gestures-use-hyprgrass.md has the why.

local M = {}

local SERVICE = "mobi.phosh.OSK.service"

-- It never shows itself on text focus; decision 030 says why.
local NO_AUTO_SHOW = "gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled false"

---@param visible boolean
local function set_visible(visible)
    hl.exec_cmd("busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b "
        .. tostring(visible))
end

--- KB_LAYOUT and KB_VARIANT as GNOME input sources, which is where squeekboard
--- reads its layout from.
---@return string
local function input_sources()
    local variants = {}
    for v in ((KB_VARIANT or "") .. ","):gmatch("([^,]*),") do variants[#variants + 1] = v end

    local out = {}
    for layout in (KB_LAYOUT or "us"):gmatch("[^,]+") do
        local v = variants[#out + 1]
        out[#out + 1] = ("('xkb', '%s')"):format((v and v ~= "") and (layout .. "+" .. v) or layout)
    end
    return "[" .. table.concat(out, ", ") .. "]"
end

--- `spec.switch` is the switch that reports the fold, by its name in
--- `hyprctl devices`.
---@param spec table
function M.setup(spec)
    if type(spec) ~= "table" or type(spec.switch) ~= "string" then return end

    hl.bind("switch:off:" .. spec.switch, function() set_visible(false) end,
        { locked = true, description = "Hide the on-screen keyboard on unfold" })

    -- The import is here as well as in conf/autostart.lua because the two
    -- commands run in parallel, and squeekboard needs WAYLAND_DISPLAY.
    hl.on("hyprland.start", function()
        hl.exec_cmd(("gsettings set org.gnome.desktop.input-sources sources \"%s\"; %s; "
            .. "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP; "
            .. "systemctl --user start %s"):format(input_sources(), NO_AUTO_SHOW, SERVICE))
    end)

    local hg = hl.plugin and hl.plugin.hyprgrass
    if not hg then return end

    -- Hiding starts at a side edge: a touch that starts on the keyboard types.
    hg.bind({
        pattern = { kind = "edge", origin = "down", direction = "up" },
        action  = function() set_visible(true) end,
    })
    hg.bind({
        pattern = { kind = "edge", origin = "left", direction = "right" },
        action  = function() set_visible(false) end,
    })
    hg.bind({
        pattern = { kind = "edge", origin = "right", direction = "left" },
        action  = function() set_visible(false) end,
    })
end

return M
