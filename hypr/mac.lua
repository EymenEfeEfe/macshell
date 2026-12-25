-- macOS pencere duzeni: birlesik pencereler, sol ustte kirmizi/sari/yesil dugmeler.
-- hyprland.lua'nin sonundan cagrilir. Tamamen kapatmak icin oradaki satiri sil.
local dir = os.getenv("HOME") .. "/src/kabuk"
local bar, dock_gap, title = 40, 8, 28

hl.config({
    general = {
        gaps_in = 4, gaps_out = 8, border_size = 1,
        col = { active_border = "rgba(ffffff38)", inactive_border = "rgba(ffffff1f)" },
        resize_on_border = true, extend_border_grab_area = 10,
        snap = { enabled = true, window_gap = 10, monitor_gap = 12 },
    },
    decoration = {
        rounding = 14, rounding_power = 2.4,
        shadow = { enabled = true, range = 44, render_power = 3, color = "rgba(00000088)", color_inactive = "rgba(00000048)", offset = "0 14" },
    },
})

-- Mac gibi: pencere, uzerine gelince degil tiklayinca one gelir
hl.config({ input = { follow_mouse = 2, float_switch_override_focus = 0 } })

-- Animasyonlar: Tahoe'nun yayli, hafif tasan hareketi
hl.curve("mac", { type = "spring", mass = 1, stiffness = 260, damping = 27 })
hl.curve("macOut", { type = "bezier", points = { {0.3, 0}, {0.6, 1} } })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 3,   spring = "mac",    style = "popin 82%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 1.6, bezier = "macOut", style = "popin 88%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3,   spring = "mac" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 4, spring = "mac", style = "slide" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 4, spring = "mac", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4, spring = "mac", style = "slide" })

-- Pencereler birlesik duzende (Hyprland'in kendi hali): tek pencere ekrani doldurur, yenisi yanina
-- bolusur. Kullanici boyle istedi; serbest birakmak icin hyprland.lua'daki float tusu.
-- Ayni yere ust uste acilmasin: her yeni pencere biraz asagi ve saga
hl.on("window.open", function(w)
    if not w or not w.floating or w.fullscreen == 2 or not w.workspace or w.workspace.special then return end
    local n = 0
    for _, o in ipairs(hl.get_workspace_windows(w.workspace)) do
        if o.address ~= w.address and o.floating and math.abs(o.at.x - w.at.x) < 8 and math.abs(o.at.y - w.at.y) < 8 then n = n + 1 end
    end
    if n > 0 then hl.dispatch(hl.dsp.window.move({ x = 28 * n, y = 28 * n, relative = true, window = "address:" .. w.address })) end
end)

-- Seffaflik: altinda sadece duvar kagidi olan pencere seffaf kalir, baska bir pencerenin ustune
-- binen dolar; yoksa iki pencerenin yazisi birbirine karisir.
hl.window_rule({ name = "mac-dolu", match = { tag = "dolu" }, force_rgbx = true, opacity = "1.0 override 1.0 override" })
local filled = {}
local function overlaps(a, b)
    local w = math.min(a.at.x + a.size.x, b.at.x + b.size.x) - math.max(a.at.x, b.at.x)
    local h = math.min(a.at.y + a.size.y, b.at.y + b.size.y) - math.max(a.at.y, b.at.y)
    return w > 12 and h > 12
end
local function refill()
    local ws = hl.get_active_workspace()
    if not ws or ws.has_fullscreen then return end
    local list = {}
    for _, w in ipairs(hl.get_workspace_windows(ws)) do if w.mapped and not w.hidden then list[#list + 1] = w end end
    for _, w in ipairs(list) do
        local fill = false
        for _, o in ipairs(list) do
            if o.address ~= w.address and o.focus_history_id > w.focus_history_id and overlaps(w, o) then fill = true break end
        end
        if (filled[w.address] or false) ~= fill then
            filled[w.address] = fill or nil
            hl.dispatch(hl.dsp.window.tag({ tag = (fill and "+" or "-") .. "dolu", window = "address:" .. w.address }))
        end
    end
end
-- Baslik menu cubugunun altinda ya da ekranin disinda kalmasin. Surukleme bitince (yeri degismeyince) bakar.
local last = {}
local function keep_reachable()
    local ws = hl.get_active_workspace()
    if not ws or ws.special or ws.has_fullscreen then return end
    for _, w in ipairs(hl.get_workspace_windows(ws)) do
        local m, was = w.monitor, last[w.address]
        last[w.address] = { x = w.at.x, y = w.at.y }
        if m and w.floating and w.mapped and was and was.x == w.at.x and was.y == w.at.y then
            local top, bottom = m.y + bar + (hl.plugin.hyprbars and title or 0), m.y + m.height / m.scale - 24
            local left, right = m.x + 80 - w.size.x, m.x + m.width / m.scale - 80
            local x, y = math.max(left, math.min(right, w.at.x)), math.max(top, math.min(bottom, w.at.y))
            if x ~= w.at.x or y ~= w.at.y then hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y), window = "address:" .. w.address })) end
        end
    end
end
hl.timer(function() refill() keep_reachable() end, { timeout = 250, type = "repeat" })
hl.on("window.destroy", function(w) if w then filled[w.address], last[w.address] = nil, nil end end)

-- Dugmeler (hyprbars). Hyprland guncellenince eklenti yuklenmez: hypr/build.sh yeniden derler.
pcall(function() hl.plugin.load(dir .. "/hypr/hyprbars.so") end)
if hl.plugin.hyprbars then
    local call = function(what) return "hyprctl dispatch '" .. what .. "'" end
    hl.config({ plugin = { hyprbars = {
        bar_height = title, bar_color = "rgb(29292b)", ["col.text"] = "rgba(ffffffd0)",
        bar_text_size = 10, bar_text_font = "Inter", bar_text_weight = "semibold", bar_text_align = "center",
        bar_buttons_alignment = "left", bar_padding = 11, bar_button_padding = 8,
        icon_on_hover = true, inactive_button_color = "rgb(515153)",
        bar_part_of_window = true, bar_precedence_over_border = true,
        on_double_click = call('hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })'),
    } } })
    local add = hl.plugin.hyprbars.add_button
    add({ bg_color = "rgb(ff5f57)", fg_color = "rgba(000000a0)", size = 13, icon = "×", action = call("hl.dsp.window.close()") })
    add({ bg_color = "rgb(febc2e)", fg_color = "rgba(000000a0)", size = 13, icon = "−", action = call('hl.dsp.global("kabuk:minimize")') })
    add({ bg_color = "rgb(28c840)", fg_color = "rgba(000000a0)", size = 13, icon = "+", action = call('hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })') })
    -- Kendi basligini cizenler
    hl.window_rule({ name = "mac-kendi-basligi", match = { class = "^(firefox|org\\.gnome\\..*|hyprland-run|kabuk-claude)$" }, ["hyprbars:no_bar"] = true })
end
-- Claude uygulamasinin kendi tablosu var: arkasi gorunmesin
hl.window_rule({ name = "claude-dolu", match = { class = "^kabuk-claude$" }, opacity = "1.0 override 1.0 override" })
-- Kendi basligindaki kucult dugmesi (Firefox gibi)
hl.on("window.minimize", function(w) if w and w.active then hl.dispatch(hl.dsp.global("kabuk:minimize")) end end)

-- Yarim ekran: Super+Ctrl+oklar (macOS'taki gibi)
local function place(fx, fy, fw, fh)
    return function()
        local w = hl.get_active_window()
        if not w then return end
        local m, extra = w.monitor, hl.plugin.hyprbars and title or 0
        local gw, gh = m.width / m.scale - dock_gap * 2, m.height / m.scale - bar - dock_gap
        local x, y = m.x + dock_gap + gw * fx, m.y + bar + gh * fy
        local target = "address:" .. w.address
        if w.fullscreen and w.fullscreen > 0 then hl.dispatch(hl.dsp.window.fullscreen({ action = "unset", window = target })) end
        hl.dispatch(hl.dsp.window.float({ action = "on", window = target }))
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(gw * fw - (fw < 1 and 4 or 0)), y = math.floor(gh * fh - extra - (fh < 1 and 4 or 0)), window = target }))
        hl.dispatch(hl.dsp.window.move({ x = math.floor(x + (fx > 0 and 4 or 0)), y = math.floor(y + extra + (fy > 0 and 4 or 0)), window = target }))
    end
end
hl.bind("SUPER + CTRL + left",  place(0,   0, 0.5, 1))
hl.bind("SUPER + CTRL + right", place(0.5, 0, 0.5, 1))
hl.bind("SUPER + CTRL + up",    place(0,   0, 1,   1))
hl.bind("SUPER + CTRL + down",  hl.dsp.window.center())

-- Mac kisayollari
local key = function(name) return hl.dsp.global("kabuk:" .. name) end
hl.bind("SUPER + SPACE", key("launcher"))
hl.bind("SUPER + TAB", key("switch-next"), { repeating = true })
hl.bind("SUPER + SHIFT + TAB", key("switch-previous"), { repeating = true })
hl.bind("SUPER + SUPER_L", key("switch-commit"), { release = true, transparent = true, non_consuming = true })
hl.bind("CTRL + up", key("mission"))
hl.bind("SUPER + H", key("minimize"))
hl.bind("SUPER + N", key("notices"))
