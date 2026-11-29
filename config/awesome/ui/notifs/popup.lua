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
    forced_height = dpi(8),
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
local app_icons = {
    mpd = "no_music.png",
    music = "no_music.png",
    opencode = "opencode.png",
    ollama = "ollama.png",
    aider = "aider.png",
    pacman = "pacman.png",
    awesome = "awesome.png"
}
local app_colors = {
    beautiful.xcolor9, beautiful.xcolor10, beautiful.xcolor11,
    beautiful.xcolor12, beautiful.xcolor13, beautiful.xcolor14
}

local function app_key(name)
    return (name or ""):lower()
end

local function app_icon(name)
    local key = app_key(name)
    for pattern, file in pairs(app_icons) do
        if key:find(pattern, 1, true) then
            return gears.surface.load_uncached(ICON_DIR .. file)
        end
    end
    return beautiful.volume_icon
end

local function app_color(name)
    local key = app_key(name)
    if key:find("mpd", 1, true) or key:find("music", 1, true) then
        return beautiful.xcolor9
    end
    local sum = 0
    for i = 1, #key do
        sum = (sum + key:byte(i)) % #app_colors
    end
    return app_colors[sum + 1]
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
        margins = dpi(20),
        widget = wibox.container.margin
    },
    layout = wibox.layout.align.vertical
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
awesome.connect_signal("signal::volume", function(value, muted)
    local icon = beautiful.volume_icon
    pop_label.markup = helpers.colorize_text("Sistema", beautiful.pop_vol_color)

    if vol_first_time then
        vol_first_time = false
    else

        if muted then
            local muted_icon = gears.color.recolor_image(beautiful.volume_muted_icon, beautiful.xcolor8)
            icon = muted_icon
            pop_bar.color = beautiful.xcolor8
        else
            local vol_icon =  gears.color.recolor_image(icon, beautiful.pop_vol_color)
            icon = vol_icon
            pop_bar.color = beautiful.pop_vol_color
        end

        pop_bar.value = value
        pop_icon.icon.image = icon
        toggle_pop()
    end
end)

awesome.connect_signal("signal::notifications_volume", function(value, muted)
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
    local icon = app_icon(name)
    local color = app_color(name)
    if muted then
        icon = gears.color.recolor_image(icon, beautiful.xcolor8)
        color = beautiful.xcolor8
    else
        icon = gears.color.recolor_image(icon, color)
    end
    pop_bar.color = color
    pop_bar.value = value or 0
    pop_icon.icon.image = icon
    pop_label.markup = helpers.colorize_text(name or "Aplicación", color)
    toggle_pop()
end)

awesome.connect_signal("signal::brightness", function(value)
    local icon = beautiful.brightness_icon
    local color = beautiful.xcolor11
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
