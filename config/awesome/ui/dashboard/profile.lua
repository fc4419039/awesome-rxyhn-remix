-- Standard awesome library
local awful = require("awful")
local gears = require("gears")

-- Theme handling library
local beautiful = require("beautiful")
local dpi = beautiful.xresources.apply_dpi

-- Widget library
local wibox = require("wibox")
local naughty = require("naughty")

-- Helpers
local helpers = require("helpers")


-- Profile
-----------

local function q(s)
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

local pfp_file = gears.filesystem.get_cache_dir() .. "profile_picture.png"

local function load_pfp()
    local f = io.open(pfp_file, "r")
    if f then
        f:close()
        local ok, surface = pcall(gears.surface.load_uncached, pfp_file)
        if ok and surface then
            return surface
        end
    end
    return beautiful.pfp
end

local profile_pic_img = wibox.widget{
    image = load_pfp(),
    halign = "center",
    valign = "center",
    widget = wibox.widget.imagebox
}

local profile_pic_container = wibox.widget{
    shape = helpers.rrect(5),
    forced_height = dpi(115),
    forced_width = dpi(115),
    widget = wibox.container.background
}

local function set_pfp(path)
    local convert_cmd = "convert " .. q(path) ..
        " -auto-orient -resize 230x164^ -gravity center -extent 230x164 -strip " .. q(pfp_file)
    awful.spawn.easy_async_with_shell(convert_cmd, function(_, stderr, _, code)
        if code == 0 then
            profile_pic_img.image = gears.surface.load_uncached(pfp_file)
            naughty.notify({ text = "Foto de perfil actualizada", timeout = 2 })
        else
            naughty.notify({
                title = "No se pudo actualizar la foto",
                text = (stderr ~= "" and stderr) or "Error de ImageMagick",
                timeout = 4,
            })
        end
    end)
end

local function choose_pfp()
    require("ui.system_menu.wallpaper_picker").toggle_profile(set_pfp)
end

profile_pic_img:buttons(gears.table.join(awful.button({}, 3, choose_pfp)))
profile_pic_container:buttons(gears.table.join(awful.button({}, 3, choose_pfp)))

local profile = wibox.widget{
    {
        profile_pic_img,
        widget = profile_pic_container
    },
    margins = dpi(0),
    widget = wibox.container.margin
}

return profile
