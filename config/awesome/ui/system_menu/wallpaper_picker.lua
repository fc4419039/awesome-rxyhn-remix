local gears = require("gears")
local awful = require("awful")
local beautiful = require("beautiful")
local dpi = beautiful.xresources.apply_dpi
local wibox = require("wibox")
local naughty = require("naughty")
local helpers = require("helpers")

local wallpaper_dir = os.getenv("HOME") .. "/fondos"
local download_dirs = {
    os.getenv("HOME") .. "/Descargas",
    os.getenv("HOME") .. "/Downloads",
}
local chromium_bases = {
    ".config/opera-gx",
    ".config/opera",
    ".config/google-chrome",
    ".config/chromium",
    ".config/BraveSoftware",
    ".config/microsoft-edge",
    ".config/vivaldi",
    ".var/app/com.google.Chrome/config/google-chrome",
    ".var/app/org.chromium.Chromium/config/chromium",
    ".var/app/com.brave.Browser/config/BraveSoftware",
    ".var/app/com.opera.Opera/config/opera",
}
local firefox_bases = {
    ".mozilla/firefox",
    ".librewolf",
    ".waterfox",
    ".var/app/org.mozilla.firefox/.mozilla/firefox",
}
local cache_file = os.getenv("HOME") .. "/.cache/wallpaper_fijo.txt"
local thumb_dir = os.getenv("HOME") .. "/.cache/fondos_thumb"

local supported_exts = { png = true, jpg = true, jpeg = true, bmp = true, webp = true }

local function file_exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

local function q(s)
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function thumb_for(path)
    local name = path:match("([^/]+)$") or path
    name = name:gsub("%.[^%.]+$", "")
    name = name:gsub("[^%w._%-]", "_")
    return thumb_dir .. "/" .. name .. ".jpg"
end

local function get_wallpapers()
    local files = {}
    local p = io.popen('ls -1 ' .. q(wallpaper_dir) .. ' 2>/dev/null')
    if p then
        for name in p:lines() do
            local ext = name:match("%.([^%.]+)$")
            if ext and supported_exts[ext:lower()] then
                files[#files + 1] = wallpaper_dir .. "/" .. name
            end
        end
        p:close()
    end
    table.sort(files)
    return files
end

local pinterest_chromium_query = [[
SELECT target_path || char(9) || MAX(start_time)
FROM downloads
WHERE state = 1
  AND (
    lower(tab_url) LIKE '%pinterest.%'
    OR lower(tab_referrer_url) LIKE '%pinterest.%'
    OR lower(site_url) LIKE '%pinterest.%'
    OR EXISTS (
      SELECT 1 FROM downloads_url_chains c
      WHERE c.id = downloads.id AND lower(c.url) LIKE '%pinterest.%'
    )
  )
GROUP BY target_path
]]

local pinterest_firefox_query = [[
SELECT p.url || char(9) || a.content || char(9) || MAX(a.dateAdded)
FROM moz_annos a
JOIN moz_anno_attributes n ON n.id = a.anno_attribute_id
JOIN moz_places p ON p.id = a.place_id
WHERE n.name = 'downloads/destinationFileURI'
  AND lower(p.url) LIKE '%pinterest.%'
GROUP BY a.content
]]

local function in_download_dir(path)
    for _, dir in ipairs(download_dirs) do
        if path:sub(1, #dir + 1) == dir .. "/" then return true end
    end
    return false
end

local function get_history_dbs(bases, filename, depth)
    local dbs = {}
    local home = os.getenv("HOME")
    for _, base in ipairs(bases) do
        local p = io.popen("find " .. q(home .. "/" .. base) ..
            " -maxdepth " .. depth .. " -type f -name " .. q(filename) .. " 2>/dev/null")
        if p then
            for path in p:lines() do
                dbs[#dbs + 1] = path
            end
            p:close()
        end
    end
    return dbs
end

local function query_history_db(db, query, on_line)
    local uri = "file:" .. db .. "?mode=ro&nolock=1"
    local p = io.popen("sqlite3 -readonly -noheader " .. q(uri) ..
        " " .. q(query) .. " 2>/dev/null")
    if p then
        for line in p:lines() do
            on_line(line)
        end
        p:close()
    end
end

local function url_decode(value)
    return value:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
end

local function file_uri_to_path(uri)
    if not uri:match("^file://") then return nil end
    local path = uri:gsub("^file://", "")
    path = path:gsub("^localhost/", "/")
    return url_decode(path)
end

local function add_download(found, seen, path, ts)
    local ext = path and path:match("%.([^%.]+)$")
    if not path or not in_download_dir(path) or not ext or
        not supported_exts[ext:lower()] or seen[path] then
        return
    end
    seen[path] = true
    found[#found + 1] = { path = path, ts = ts or 0 }
end

local function get_pinterest_downloads(limit)
    local found = {}
    local seen = {}
    for _, db in ipairs(get_history_dbs(chromium_bases, "History", 5)) do
        query_history_db(db, pinterest_chromium_query, function(line)
            local path, ts = line:match("^(.+)\t(%d+)$")
            if path then
                add_download(found, seen, path, tonumber(ts) / 1000000 - 11644473600)
            end
        end)
    end
    for _, db in ipairs(get_history_dbs(firefox_bases, "places.sqlite", 3)) do
        query_history_db(db, pinterest_firefox_query, function(line)
            local _, uri, ts = line:match("^(.+)\t(.+)\t(%d+)$")
            if uri then
                add_download(found, seen, file_uri_to_path(uri), tonumber(ts) / 1000000)
            end
        end)
    end
    table.sort(found, function(a, b)
        if a.ts == b.ts then return a.path < b.path end
        return a.ts > b.ts
    end)
    local files = {}
    for i = 1, math.min(#found, limit) do
        files[#files + 1] = found[i].path
    end
    return files
end

local function get_all_wallpapers()
    local files = {}
    local seen = {}
    local function add(path)
        if not seen[path] then
            seen[path] = true
            files[#files + 1] = path
        end
    end
    for _, path in ipairs(get_pinterest_downloads(20)) do add(path) end
    for _, path in ipairs(get_wallpapers()) do add(path) end
    return files
end

local function ensure_thumbs(wallpapers)
    local missing = {}
    for _, path in ipairs(wallpapers) do
        local tp = thumb_for(path)
        if not file_exists(tp) then
            missing[#missing + 1] = "convert " .. q(path) .. " -auto-orient -thumbnail 320x180 -strip -quality 82 " .. q(tp)
        end
    end
    if #missing > 0 then
        awful.spawn.with_shell("mkdir -p " .. q(thumb_dir) .. "; ( " .. table.concat(missing, " & ") .. " ) &")
    end
end

local M = {}
M.active = false
M.overlay = nil

local bg_color = "#0a1419"
local surface_color = "#162026"
local accent_color = "#06b6d4"
local fg_color = "#e2e8f0"
local muted_color = "#666c79"

local card_w = dpi(220)
local card_h = dpi(124)
local card_spacing = dpi(10)
-- Pitch real entre filas: la tarjeta (imagen + margen del container.margin 2*3)
-- mas el spacing del grid. OJO: wibox.container.background NO soporta 'margins',
-- asi que el padding del card_bg se ignora y no suma altura.
local row_h = card_h + dpi(6) + card_spacing

local function stop_thumb_timer()
    if M.thumb_timer then
        M.thumb_timer:stop()
        M.thumb_timer = nil
    end
    M.pending_thumbs = nil
end

local function hide()
    M.active = false
    M.selection_callback = nil
    pcall(awful.keygrabber.stop)
    stop_thumb_timer()
    if M.overlay then
        M.overlay.visible = false
        M.overlay = nil
    end
    M.cards = nil
    M.selected = nil
end

local function apply_wallpaper(path)
    awful.spawn.with_shell("echo " .. q(path) .. " > " .. q(cache_file) .. " && feh --bg-fill " .. q(path))
    naughty.notify({ text = "Fondo aplicado", timeout = 2 })
end

local function action_button(label, on_click)
    local text = wibox.widget {
        markup = helpers.colorize_text(label, fg_color),
        font = beautiful.font_name .. "10",
        align = "center",
        valign = "center",
        forced_width = dpi(120),
        forced_height = dpi(32),
        widget = wibox.widget.textbox,
    }
    local bg = wibox.container.background()
    bg:set_widget(text)
    bg.bg = surface_color
    bg.shape = helpers.rrect(dpi(6))
    bg:connect_signal("mouse::enter", function() bg.bg = "#252840" end)
    bg:connect_signal("mouse::leave", function() bg.bg = surface_color end)
    bg:buttons(gears.table.join(awful.button({}, 1, on_click)))
    return bg
end

local function icon_button(glyph, on_click)
    local text = wibox.widget {
        markup = "<span font='" .. beautiful.font_name .. "18' color='#e60023'>" .. glyph .. "</span>",
        align = "center",
        valign = "center",
        forced_width = dpi(30),
        forced_height = dpi(30),
        widget = wibox.widget.textbox,
    }
    local bg = wibox.container.background()
    bg:set_widget(text)
    bg.bg = "#00000000"
    bg.shape = helpers.rrect(dpi(6))
    bg:connect_signal("mouse::enter", function() bg.bg = "#252840" end)
    bg:connect_signal("mouse::leave", function() bg.bg = "#00000000" end)
    bg:buttons(gears.table.join(awful.button({}, 1, on_click)))
    return bg
end

local function show_menu()
    local wallpapers = get_all_wallpapers()
    if #wallpapers == 0 then
        M.selection_callback = nil
        naughty.notify({ text = "No hay imágenes en ~/fondos ni descargas de Pinterest", timeout = 3 })
        return
    end

    local screen = awful.screen.focused()
    if not screen then
        M.selection_callback = nil
        return
    end
    local sgeo = screen.geometry

    local select_callback = M.selection_callback
    local profile_mode = select_callback ~= nil

    M.active = true
    ensure_thumbs(wallpapers)

    local rows = #wallpapers
    local viewport_h = sgeo.height - dpi(150)

    local grid = wibox.layout.fixed.vertical()
    grid.spacing = card_spacing

    local cards = {}
    local selected = 1
    local rotate_left

    for i, path in ipairs(wallpapers) do
        local tp = thumb_for(path)
        local thumb = wibox.widget {
            forced_width = card_w,
            forced_height = card_h,
            horizontal_fit_policy = "cover",
            vertical_fit_policy = "cover",
            widget = wibox.widget.imagebox,
        }

        local card_bg = wibox.widget {
            thumb,
            margins = dpi(8),
            bg = surface_color,
            border_width = dpi(2),
            border_color = surface_color,
            shape = helpers.rrect(dpi(8)),
            widget = wibox.container.background,
        }

        card_bg.thumb_widget = thumb
        card_bg.thumb_path = tp
        card_bg.loaded = false
        cards[i] = card_bg

        local card = wibox.widget {
            card_bg,
            margins = dpi(3),
            widget = wibox.container.margin,
        }

        card:buttons(gears.table.join(
            awful.button({}, 1, function()
                if select_callback then
                    select_callback(path)
                else
                    apply_wallpaper(path)
                end
                hide()
            end),
            awful.button({}, 3, function()
                if not select_callback then rotate_left(i) end
            end)
        ))

        grid:add(card)
    end

    -- Precarga inmediata de miniaturas para que no tarden al hacer scroll
    for i, card in ipairs(cards) do
        if file_exists(card.thumb_path) then
            card.thumb_widget.image = card.thumb_path
            card.loaded = true
        end
    end

    rotate_left = function(i)
        local path = wallpapers[i]
        if not path then return end
        local tp = thumb_for(path)
        local cmd = "mogrify -auto-orient -rotate -90 -orient TopLeft " .. q(path) ..
            " && convert " .. q(path) .. " -thumbnail 320x180 -strip -quality 82 " .. q(tp)
        awful.spawn.easy_async_with_shell(cmd, function(_, stderr, _, exitcode)
            if exitcode == 0 then
                local card = cards[i]
                if card then
                    card.thumb_widget.image = nil
                    card.thumb_widget.image = tp
                    card.loaded = true
                end
                naughty.notify({ text = "Imagen rotada a la izquierda", timeout = 2 })
            else
                naughty.notify({
                    title = "No se pudo rotar",
                    text = (stderr ~= "" and stderr) or "Error de ImageMagick",
                    timeout = 4,
                })
            end
        end)
    end

    local scroll_offset = 0

    local function update_visibility()
        for i, card in ipairs(cards) do
            local y_top = (i - 1) * row_h
            local y_bot = y_top + card_h
            if y_bot >= scroll_offset and y_top <= scroll_offset + viewport_h then
                if not card.loaded and file_exists(card.thumb_path) then
                    card.thumb_widget.image = card.thumb_path
                    card.loaded = true
                end
            end
        end
    end

    local scroller = wibox.container.scroll.vertical(grid, 20, 100, 0, false, viewport_h,
        function()
            update_visibility()
            return scroll_offset
        end,
        rows * row_h + viewport_h)

    local function update_selection()
        for i, card in ipairs(cards) do
            card.border_color = (i == selected) and accent_color or surface_color
        end
        local max_off = math.max(0, (rows * row_h) - viewport_h)
        local y_top = (selected - 1) * row_h
        local y_bot = y_top + card_h
        if y_top < scroll_offset then scroll_offset = y_top end
        if y_bot > scroll_offset + viewport_h then scroll_offset = y_bot - viewport_h end
        scroll_offset = math.max(0, math.min(scroll_offset, max_off))
        scroller:emit_signal("widget::redraw_needed")
    end

    local function nav(dir)
        selected = math.max(1, math.min(#wallpapers, selected + dir))
        update_selection()
    end

    local function scroll_by(dir)
        local page = math.max(1, math.floor(viewport_h / row_h))
        nav(dir * page)
    end

    M.overlay = wibox {
        visible = true,
        ontop = true,
        type = "dialog",
        screen = screen,
        width = dpi(300),
        height = sgeo.height - dpi(30),
        x = sgeo.x + dpi(64),
        y = dpi(15),
        bg = "#0a1419b3",
        shape = helpers.rrect(dpi(14)),
    }
    local actions = nil
    local pinterest_logo = nil
    if not profile_mode then
        local random_bg = action_button("  Random", function()
            os.remove(cache_file)
            awful.spawn.with_shell(os.getenv("HOME") .. "/.config/cambiar_fondo.sh")
            hide()
            naughty.notify({ text = "Fondo aleatorio activado", timeout = 2 })
        end)

        pinterest_logo = icon_button("\u{f0d2}", function()
            hide()
            awful.spawn.with_shell("xdg-open 'https://www.pinterest.com/search/pins/?q=wallpaper'")
            naughty.notify({
                text = "Pinterest abierto: descarga una imagen y vuelve a abrir Wallpaper",
                timeout = 4,
            })
        end)

        local rotate_bg = action_button("Rotar ←", function()
            rotate_left(selected)
        end)

        actions = wibox.widget{
            {
                random_bg,
                rotate_bg,
                layout = wibox.layout.fixed.horizontal,
                spacing = dpi(10),
            },
            widget = wibox.container.place,
        }
    end

    local content = wibox.layout.fixed.vertical()
    content.spacing = dpi(10)
    content:add(wibox.widget{
        nil,
        {
            markup = "<span font='Bold 14' color='"..fg_color.."'>" ..
                (profile_mode and "Foto de perfil" or "Wallpaper") .. "</span>",
            widget = wibox.widget.textbox,
            align = "center",
        },
        pinterest_logo,
        layout = wibox.layout.align.horizontal,
    })
    content:add(scroller)
    if actions then content:add(actions) end

    M.overlay:set_widget(wibox.widget{
        content,
        margins = dpi(15),
        widget = wibox.container.margin
    })

    update_selection()
    update_visibility()

    awful.keygrabber.run(function(_, key, event)
        if event ~= "press" then return end
        if key == "Down" or key == "j" then nav(1)
        elseif key == "Up" or key == "k" then nav(-1)
        elseif key == "Page_Down" then scroll_by(1)
        elseif key == "Page_Up" then scroll_by(-1)
        elseif key == "Return" then
            if select_callback then select_callback(wallpapers[selected]) else apply_wallpaper(wallpapers[selected]) end
            hide()
        elseif key == "r" then
            if not select_callback then rotate_left(selected) end
        elseif key == "Escape" then hide()
        end
    end)
end

function M.toggle()
    if M.active then
        hide()
    else
        M.selection_callback = nil
        show_menu()
    end
end

function M.toggle_profile(callback)
    if M.active then hide() end
    M.selection_callback = callback
    show_menu()
end

return { toggle = M.toggle, toggle_profile = M.toggle_profile, hide = hide }
