-- Standard awesome library
local gears = require("gears")
local gfs = require("gears.filesystem")
local awful = require("awful")

-- Theme handling library
local beautiful = require("beautiful")
local dpi = beautiful.xresources.apply_dpi

-- Widget library
local wibox = require("wibox")

-- Helpers
local helpers = require("helpers")


-- Pop Up Notification
------------

local pop_icon = wibox.widget{
	{
        id = "icon",
		resize = true,
		widget = wibox.widget.imagebox
	},
	forced_height = dpi(72),
	top = dpi(18),
	widget = wibox.container.margin
}

local pop_bar = wibox.widget {
    max_value = 100,
    value = 0,
    background_color = beautiful.pop_bar_bg,
    color = beautiful.bg_accent,
    shape = gears.shape.rounded_bar,
    bar_shape = gears.shape.rounded_bar,
    forced_height = dpi(32),
    forced_width = dpi(120),
    widget = wibox.widget.progressbar
}

local pop_label = wibox.widget{
    markup = "",
    font = beautiful.font_name .. "bold 9",
    align = "center",
    widget = wibox.widget.textbox
}

local ICON_DIR = gfs.get_configuration_dir() .. "theme/assets/icons/"
local icon_dirs = {
    ICON_DIR,
    "/usr/share/icons/hicolor/128x128/apps",
    "/usr/share/icons/hicolor/96x96/apps",
    "/usr/share/icons/hicolor/64x64/apps",
    "/usr/share/icons/hicolor/48x48/apps",
    "/usr/share/icons/hicolor/32x32/apps",
    "/usr/share/icons/Papirus/64x64/apps",
    "/usr/share/icons/Papirus/48x48/apps",
    "/usr/share/icons/Papirus/32x32/apps",
    "/usr/share/pixmaps"
}
local desktop_dirs = {
    (os.getenv("HOME") or "/tmp") .. "/.local/share/applications",
    "/usr/share/applications"
}
local app_icons = {
    ["music player daemon"] = {"mpd", "no_music"},
    mpd = {"mpd", "no_music"},
    firefox = {"firefox"},
    ["firefox-esr"] = {"firefox-esr", "firefox"},
    spotify = {"spotify-client", "spotify"},
    ["vlc media player"] = {"vlc"},
    vlc = {"vlc"},
    chromium = {"chromium"},
    ["google-chrome"] = {"google-chrome"},
    opera = {"opera", "opera-gx"},
    ["opera-beta"] = {"opera-beta", "opera"},
    ["opera-developer"] = {"opera-developer", "opera"},
    kitty = {"kitty"},
    opencode = {"opencode"},
    ollama = {"ollama"},
    aider = {"aider"}
}
local icon_cache = {}
local icon_path_cache = {}

local function app_key(name)
    return (name or ""):lower()
end

local function file_exists(path)
    local f = io.open(path, "rb")
    if not f then return false end
    f:close()
    return true
end

local function find_icon_file(base)
    if not base or base == "" then return nil end
    if base:sub(1, 1) == "/" and file_exists(base) then return base end
    for _, dir in ipairs(icon_dirs) do
        for _, ext in ipairs({".png", ".svg", ".xpm"}) do
            local path = dir:gsub("/$", "") .. "/" .. base .. ext
            if file_exists(path) then return path end
        end
    end
    return nil
end

local function desktop_icon(key)
    for _, dir in ipairs(desktop_dirs) do
        local list = io.popen("find '" .. dir .. "' -maxdepth 1 -name '*.desktop' 2>/dev/null")
        if list then
            for file in list:lines() do
                local h = io.open(file, "r")
                if h then
                    local name, exec, icon
                    for line in h:lines() do
                        local v = line:match("^Name=(.*)$")
                        if v then name = v:lower() end
                        v = line:match("^Exec=(.*)$")
                        if v then
                            local base = v:match("([^/]+)$")
                            if base then exec = base:lower():gsub("%s.*$", "") end
                        end
                        v = line:match("^Icon=(.*)$")
                        if v then icon = v end
                    end
                    h:close()
                    if icon and (name == key or exec == key or (name and name:find(key, 1, true)) or (exec and exec:find(key, 1, true))) then
                        list:close()
                        return icon
                    end
                end
            end
            list:close()
        end
    end
    return nil
end

local function app_icon_path(name)
    local key = app_key(name)
    if icon_path_cache[key] ~= nil then return icon_path_cache[key] or nil end
    local candidates = {}
    for _, base in ipairs(app_icons[key] or {}) do
        candidates[#candidates + 1] = base
    end
    local from_desktop = desktop_icon(key)
    if from_desktop then candidates[#candidates + 1] = from_desktop end
    candidates[#candidates + 1] = key:gsub("%s+", "")
    candidates[#candidates + 1] = key:gsub("[^%w]", "")
    for _, base in ipairs(candidates) do
        local path = find_icon_file(base)
        if path then
            icon_path_cache[key] = path
            return path
        end
    end
    icon_path_cache[key] = false
    return nil
end

local function app_icon(name)
    local key = app_key(name)
    if icon_cache[key] ~= nil then return icon_cache[key] end
    local path = app_icon_path(name) or (ICON_DIR .. "volume.png")
    local ok, surface = pcall(gears.surface.load_uncached, path)
    if not ok or not surface or surface.width == 0 or surface.height == 0 then
        ok, surface = pcall(gears.surface.load_uncached, ICON_DIR .. "volume.png")
    end
    icon_cache[key] = (ok and surface and surface.width > 0 and surface.height > 0)
        and surface or gears.surface.load_uncached(ICON_DIR .. "volume.png")
    return icon_cache[key]
end

local pop = wibox({
    type = "utility",
    screen = awful.screen.focused(),
    height = beautiful.pop_size,
    width = beautiful.pop_size,
    shape = helpers.rrect(beautiful.pop_border_radius - 1),
    bg = "#0d0d1a99",
    ontop = true,
    visible = false
})

local pop_content = wibox.widget{
    {
        {
            layout = wibox.layout.align.horizontal,
            expand = 'none',
            nil,
            pop_icon,
            nil
        },
        pop_label,
        layout = wibox.layout.fixed.vertical
    },
    {
        pop_bar,
        left = dpi(20),
        right = dpi(20),
        widget = wibox.container.margin
    },
    spacing = dpi(24),
    layout = wibox.layout.fixed.vertical
}

local pop_stack = pop_content

pop:setup {
    pop_stack,
    bg = "#0d0d1a99",
    shape = helpers.rrect(beautiful.pop_border_radius),
    widget = wibox.container.background
}
awful.placement.bottom(pop, {margins = {bottom = dpi(100)}})

local pop_timeout = gears.timer {
    timeout = 1.4,
    autostart = false,
    callback = function()
        pop.visible = false
    end
}

local function toggle_pop()
    if pop.visible then
        pop_timeout:again()
    else
        pop.screen = awful.screen.focused()
        awful.placement.bottom(pop, {margins = {bottom = dpi(100)}})
        pop.visible = true
        pop_timeout:start()
    end
end

local vol_first_time = true
local osd_owner = ""
local osd_owner_at = 0

local function claim_osd(owner)
    osd_owner = owner
    osd_owner_at = os.time()
end

awesome.connect_signal("signal::volume", function(value, muted)
    if vol_first_time then
        vol_first_time = false
        return
    end

    claim_osd("volume")

    local color = muted and beautiful.xcolor8 or beautiful.pop_vol_color
    local icon

    if muted then
        icon = gears.color.recolor_image(beautiful.volume_muted_icon, beautiful.xcolor8)
    else
        icon = gears.color.recolor_image(beautiful.volume_icon, color)
    end

    pop_bar.color = color
    pop_label.markup = helpers.colorize_text("Sistema", color)
    pop_bar.value = value
    pop_icon.icon.image = icon
    toggle_pop()
end)

awesome.connect_signal("signal::notifications_volume", function(value, muted)
    if osd_owner ~= "notifications" and (os.time() - osd_owner_at) <= 2 then return end
    claim_osd("notifications")
    local icon = beautiful.notification_bell_icon
    pop_label.markup = helpers.colorize_text("Notificaciones", beautiful.pop_brightness_color)
    if muted then
        icon = gears.color.recolor_image(icon, beautiful.xcolor8)
        pop_bar.color = beautiful.xcolor8
    else
        icon = gears.color.recolor_image(icon, beautiful.pop_brightness_color)
        pop_bar.color = beautiful.pop_brightness_color
    end
    pop_bar.value = value
    pop_icon.icon.image = icon
    toggle_pop()
end)

awesome.connect_signal("signal::app_volume", function(value, muted, name)
    claim_osd("app")
    local icon = app_icon(name)
    local ui_color = muted and beautiful.xcolor8 or beautiful.xcolor5
    pop_bar.color = beautiful.xcolor5
    pop_bar.value = value or 0
    pop_icon.icon.image = icon
    pop_label.markup = helpers.colorize_text(name or "Aplicación", ui_color)
    toggle_pop()
end)

awesome.connect_signal("signal::brightness", function(value)
    if osd_owner ~= "brightness" and (os.time() - osd_owner_at) <= 2 then return end
    claim_osd("brightness")
    local icon = beautiful.brightness_icon
    local color = beautiful.xcolor5
    pop_label.markup = helpers.colorize_text("Brillo", color)

    if value ~= 0 then
        icon = gears.color.recolor_image(icon, color)
        pop_bar.color = color
    else
        local bri_icon = gears.color.recolor_image(icon, beautiful.xcolor8)
        icon = bri_icon
    end

    pop_bar.value = value
    pop_icon.icon.image = icon
    toggle_pop()
end)


-- Layout list
-----------------

local layout_list = awful.widget.layoutlist {
    source = awful.widget.layoutlist.source.default_layouts, -- DOC_HIDE
    spacing = dpi(24),
    base_layout = wibox.widget {
        spacing = dpi(24),
        forced_num_cols = 4,
        layout = wibox.layout.grid.vertical
    },
    widget_template = {
        {
            {
                id = "icon_role",
                forced_height = dpi(68),
                forced_width = dpi(68),
                widget = wibox.widget.imagebox
            },
            margins = dpi(24),
            widget = wibox.container.margin
        },
        id = "background_role",
        forced_width = dpi(68),
        forced_height = dpi(68),
        widget = wibox.container.background
    }
}

local lp_list = wibox.widget{
    {layout_list, margins = dpi(24), widget = wibox.container.margin},
    bg = "#0d0d1ab3",
    shape = helpers.rrect(beautiful.border_radius),
    border_color = beautiful.widget_border_color,
    border_width = beautiful.widget_border_width,
    widget = wibox.container.background
}
local lp_widget = lp_list

local layout_popup = awful.popup {
    widget = lp_widget,
    placement = awful.placement.centered,
    ontop = true,
    visible = false,
    bg = "#0a141999"
}

function gears.table.iterate_value(t, value, step_size, filter, start_at)
    local k = gears.table.hasitem(t, value, true, start_at)
    if not k then return end

    step_size = step_size or 1
    local new_key = gears.math.cycle(#t, k + step_size)

    if filter and not filter(t[new_key]) then
        for i = 1, #t do
            local k2 = gears.math.cycle(#t, new_key + i)
            if filter(t[k2]) then return t[k2], k2 end
        end
        return
    end

    return t[new_key], new_key
end

awful.keygrabber {
    start_callback = function() layout_popup.visible = true end,
    stop_callback = function() layout_popup.visible = false end,
    stop_event = "release",
    stop_key = {"Escape", "Super_L", "Super_R", "Mod4"},
    keybindings = {
        {
            {modkey, "Shift"}, " ", function()
                awful.layout.set(gears.table.iterate_value(layout_list.layouts,
                                                           layout_list.current_layout, -1),
                                 nil)
            end
        }, {
            {modkey}, " ", function()
                awful.layout.set(gears.table.iterate_value(layout_list.layouts,
                                                           layout_list.current_layout, 1),
                                 nil)
            end
        }
    }
}
