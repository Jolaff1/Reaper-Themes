-- @noindex
-- @description Faders compacts pour des define_parameter du rtconfig (ReaImGui)
-- @version 2.1
-- @author Jolaff
-- Requires ReaImGui 0.10+.
local r = reaper

if not r.ImGui_CreateContext then
    r.ShowMessageBox("This window needs ReaImGui (install it with ReaPack).", "rtconfig Faders", 0)
    return
end
local maj, min = tostring(select(3, r.ImGui_GetVersion())):match("^(%d+)%.(%d+)")
maj, min = tonumber(maj), tonumber(min)
if not (maj and (maj > 0 or min >= 10)) then
    r.ShowMessageBox("This window needs ReaImGui 0.10 or newer.", "rtconfig Faders", 0)
    return
end
if r.set_action_options then r.set_action_options(3) end

local TITLE = "Jolaff - Prima - Adjust MCP height"

-- ------------------------------------------------------------ ce que tu peux modifier

-- noms exacts des define_parameter du rtconfig, un fader par nom, dans cet ordre
local PARAMS = {
    "UmixerHeight",
    "Ufaderlim",
}
-- noms affichés (optionnel ; sinon la description du rtconfig est utilisée)
local LABELS = {
    -- UmixerHeight = "Mixer height",
}

local STYLE = {
    font = "sans-serif", font_size = 13,
    slider_width = 300,      -- largeur du fader
    value_gap = 5,           -- espace entre le fader et la case de valeur
    row_gap = 4,             -- espace supplémentaire entre deux paramètres
    card_border_size = 1,
    window_rounding = 5, child_rounding = 5, frame_rounding = 3, grab_rounding = 2,
    grab_min_size = 10, window_border_size = 1, child_border_size = 1, frame_border_size = 0,
    window_padding = { 6, 6 }, item_spacing = { 6, 3 }, frame_padding = { 5, 2 },
    colours = {                 -- 0xRRGGBB (mêmes couleurs que le Theme Adjuster)
        title_text = 0xFF7C00,  -- titre de la fenêtre
        panel = 0x1B1B1B,       -- barre de titre
        base = 0x4A4A4A,        -- fond de la fenêtre
        card = 0x5C5C5C,        -- fond de la carte (et des infobulles)
        card_border = 0x1B1B1B, -- contour de la carte
        glass = 0x1E1E1E,       -- fond des faders ET de la case de valeur
        text = 0x000000,        -- texte normal
        value = 0xFF7C00,       -- chiffres dans la case de valeur
        label = 0x0F0F0F,       -- noms des paramètres
        ink = 0x575757,         -- poignée des faders
        grab_active = 0x8A8A8A, -- poignée pendant le drag
        dim = 0x0F0F0F,         -- texte discret
        missing = 0x8A2A2A,     -- paramètre introuvable
        border = 0x2F343C,
    },
}

-- ------------------------------------------------------------ constantes ImGui (en cache)

local COL_TEXT     = r.ImGui_Col_Text()
local COL_CHILDBG  = r.ImGui_Col_ChildBg()
local COL_BORDER   = r.ImGui_Col_Border()
local VAR_CHILD_BORDER = r.ImGui_StyleVar_ChildBorderSize()
local MOD_CTRL     = r.ImGui_Mod_Ctrl()
local KEY_ESCAPE   = r.ImGui_Key_Escape()
local WIN_FLAGS    = r.ImGui_WindowFlags_NoCollapse() | r.ImGui_WindowFlags_NoDocking()
                   | r.ImGui_WindowFlags_AlwaysAutoResize() | r.ImGui_WindowFlags_NoScrollbar()
                   | r.ImGui_WindowFlags_NoScrollWithMouse()

local CARD_FLAGS = r.ImGui_ChildFlags_AutoResizeY and r.ImGui_ChildFlags_AutoResizeY() or 0
do
    local border = r.ImGui_ChildFlags_Borders or r.ImGui_ChildFlags_Border
    if border then CARD_FLAGS = CARD_FLAGS | border() end
end

-- ------------------------------------------------------------ paramètres

local function trim(s) return (s or ""):match("^%s*(.-)%s*$") end
local params, theme_file = {}, nil

local function load_params()
    params = {}
    theme_file = r.GetLastColorThemeFile()
    for _, name in ipairs(PARAMS) do
        local p = { name = name, found = false, label = LABELS[name] or name }
        local i = 0
        while true do
            local n, desc, v, def, mn, mx = r.ThemeLayout_GetParameter(i)
            if not n then break end
            if n == name then
                local d = trim(desc)
                p.found = true
                p.idx   = i
                p.label = LABELS[name] or (d ~= "" and d or name)
                p.value = math.floor(v or 0)
                p.def   = math.floor(def or 0)
                p.min   = math.floor(mn or 0)
                p.max   = math.floor(mx or 1)
                if p.max <= p.min then p.max = p.min + 1 end  -- sécurité
                break
            end
            i = i + 1
        end
        params[#params + 1] = p
    end
end

-- relit seulement les valeurs (les boutons du thème peuvent les changer)
local function refresh_values()
    for _, p in ipairs(params) do
        if p.found then
            local _, _, v = r.ThemeLayout_GetParameter(p.idx)
            if v then p.value = math.floor(v) end
        end
    end
end

-- persist = false : temporaire (pendant le drag) / true : sauvegardé
local function set(p, v, persist)
    if v < p.min then v = p.min elseif v > p.max then v = p.max end
    local changed = v ~= p.value
    if not changed and not persist then return end
    p.value = v
    r.ThemeLayout_SetParameter(p.idx, v, persist)
    if changed then r.ThemeLayout_RefreshAll() end
end

-- ------------------------------------------------------------ couleurs et style

local ctx  = r.ImGui_CreateContext(TITLE)
local font = r.ImGui_CreateFont(STYLE.font, r.ImGui_FontFlags_Bold and r.ImGui_FontFlags_Bold() or 0)
r.ImGui_Attach(ctx, font)

local function blend(a, b, t)
    local function mix(sh)
        local x, y = (a >> sh) & 255, (b >> sh) & 255
        return math.floor(x + (y - x) * t + 0.5) << sh
    end
    return mix(16) | mix(8) | mix(0)
end
local function col(rgb) return (rgb << 8) | 0xFF end

local UI = STYLE.colours
local C = {}
for k, v in pairs(UI) do C[k] = col(v) end

local COLOUR_MAP = {
    { "WindowBg", "base" }, { "PopupBg", "card" }, { "Border", "border" },
    { "FrameBg", "glass" }, { "FrameBgHovered", "glass", "ink", 0.08 }, { "FrameBgActive", "glass", "ink", 0.14 },
    { "TitleBg", "panel" }, { "TitleBgActive", "panel" }, { "TitleBgCollapsed", "panel" },
    { "Text", "text" }, { "TextDisabled", "dim" },
    { "SliderGrab", "ink" }, { "SliderGrabActive", "grab_active" },
}
local VAR_MAP = {
    { "WindowRounding", "window_rounding" }, { "ChildRounding", "child_rounding" },
    { "FrameRounding", "frame_rounding" }, { "GrabRounding", "grab_rounding" },
    { "GrabMinSize", "grab_min_size" }, { "WindowBorderSize", "window_border_size" },
    { "ChildBorderSize", "child_border_size" }, { "FrameBorderSize", "frame_border_size" },
    { "WindowPadding", "window_padding" }, { "ItemSpacing", "item_spacing" },
    { "FramePadding", "frame_padding" },
}

local STYLE_COLS, STYLE_VARS = {}, {}
for _, e in ipairs(COLOUR_MAP) do
    local fn = r["ImGui_Col_" .. e[1]]
    if fn then
        local rgb = UI[e[2]]
        if e[3] then rgb = blend(rgb, UI[e[3]], e[4]) end
        STYLE_COLS[#STYLE_COLS + 1] = { fn(), col(rgb) }
    end
end
for _, e in ipairs(VAR_MAP) do
    local fn, v = r["ImGui_StyleVar_" .. e[1]], STYLE[e[2]]
    if fn and v then
        if type(v) == "table" then STYLE_VARS[#STYLE_VARS + 1] = { fn(), v[1], v[2] }
        else STYLE_VARS[#STYLE_VARS + 1] = { fn(), v } end
    end
end
local N_COLS, N_VARS = #STYLE_COLS, #STYLE_VARS

local function push_style()
    for i = 1, N_COLS do
        local e = STYLE_COLS[i]
        r.ImGui_PushStyleColor(ctx, e[1], e[2])
    end
    for i = 1, N_VARS do
        local e = STYLE_VARS[i]
        if e[3] then r.ImGui_PushStyleVar(ctx, e[1], e[2], e[3])
        else r.ImGui_PushStyleVar(ctx, e[1], e[2]) end
    end
end

-- ------------------------------------------------------------ widgets

local function coloured_text(colour, text)
    r.ImGui_PushStyleColor(ctx, COL_TEXT, colour)
    r.ImGui_Text(ctx, text)
    r.ImGui_PopStyleColor(ctx)
end

-- case de valeur : même fond que le fader, chiffre centré
local function value_box(p, w)
    local h = r.ImGui_GetFrameHeight(ctx)
    local x, y = r.ImGui_GetCursorScreenPos(ctx)
    local s = tostring(p.value)
    local tw, th = r.ImGui_CalcTextSize(ctx, s)
    local dl = r.ImGui_GetWindowDrawList(ctx)
    r.ImGui_DrawList_AddRectFilled(dl, x, y, x + w, y + h, C.glass, STYLE.frame_rounding)
    r.ImGui_DrawList_AddText(dl, x + (w - tw) / 2, y + (h - th) / 2, C.value, s)
    r.ImGui_InvisibleButton(ctx, "##box", w, h)   -- zone cliquable / survolable
end

local wheel_acc = 0  -- accumule la molette (trackpad = petites valeurs)

local function draw_param(p, box_w, first)
    r.ImGui_PushID(ctx, p.name)
    if not first then r.ImGui_Dummy(ctx, 0, STYLE.row_gap) end

    -- nom
    if not p.found then
        coloured_text(C.missing, p.label)
        coloured_text(C.missing, "not found in the active theme")
        r.ImGui_PopID(ctx)
        return
    end
    coloured_text(C.label, p.label)
    if r.ImGui_IsItemHovered(ctx) then
        r.ImGui_SetTooltip(ctx, string.format(
            "%s\nmin %d / max %d / default %d\n\nRight-click: default\nWheel: +/-1  (Ctrl/Cmd: +/-5)",
            p.name, p.min, p.max, p.def))
    end

    -- fader (sans chiffre dedans)
    r.ImGui_SetNextItemWidth(ctx, STYLE.slider_width)
    local changed, v = r.ImGui_SliderInt(ctx, "##v", p.value, p.min, p.max, "")
    local released = r.ImGui_IsItemDeactivatedAfterEdit(ctx)
    local hovered  = r.ImGui_IsItemHovered(ctx) and not r.ImGui_IsItemActive(ctx)
    local rclick   = r.ImGui_IsItemClicked(ctx, 1)

    -- case de valeur à droite
    r.ImGui_SameLine(ctx, 0, STYLE.value_gap)
    value_box(p, box_w)
    hovered = hovered or r.ImGui_IsItemHovered(ctx)
    rclick  = rclick or r.ImGui_IsItemClicked(ctx, 1)

    -- clic droit (fader ou case) = valeur par défaut
    if rclick then changed, released, v = true, true, p.def end

    -- molette (fader ou case)
    if hovered then
        local wheel = r.ImGui_GetMouseWheel(ctx)
        if wheel ~= 0 then
            wheel_acc = wheel_acc + wheel
            local steps = wheel_acc > 0 and math.floor(wheel_acc) or math.ceil(wheel_acc)
            if steps ~= 0 then
                wheel_acc = wheel_acc - steps
                if (r.ImGui_GetKeyMods(ctx) & MOD_CTRL) ~= 0 then steps = steps * 5 end
                changed, released, v = true, true, p.value + steps
            end
        end
    end

    if changed or released then set(p, v, released) end
    r.ImGui_PopID(ctx)
end

-- ------------------------------------------------------------ fenêtre

local next_poll = 0
local function loop()
    -- une fois par seconde : relit les valeurs (ou tout, si le thème a changé)
    local now = r.time_precise()
    if now >= next_poll and not r.ImGui_IsAnyItemActive(ctx) then
        next_poll = now + 1
        if r.GetLastColorThemeFile() ~= theme_file then load_params() else refresh_values() end
    end

    push_style()
    r.ImGui_PushFont(ctx, font, STYLE.font_size)
    r.ImGui_PushStyleColor(ctx, COL_TEXT, C.title_text)
    local visible, open = r.ImGui_Begin(ctx, TITLE, true, WIN_FLAGS)
    r.ImGui_PopStyleColor(ctx)
    if visible then
        -- largeur de la case de valeur = le nombre le plus large possible
        local fp = STYLE.frame_padding[1]
        local box_w, label_w = 0, 0
        for _, p in ipairs(params) do
            local lw = r.ImGui_CalcTextSize(ctx, p.label)
            if lw > label_w then label_w = lw end
            if p.found then
                local a = r.ImGui_CalcTextSize(ctx, tostring(p.min))
                local b = r.ImGui_CalcTextSize(ctx, tostring(p.max))
                local w = math.max(a, b) + fp * 4
                if w > box_w then box_w = w end
            end
        end
        box_w = math.max(box_w, 34)

        local pad = STYLE.window_padding[1]
        local row_w = STYLE.slider_width + STYLE.value_gap + box_w
        local card_w = math.max(row_w, label_w) + pad * 2 + STYLE.card_border_size * 2

        r.ImGui_PushStyleColor(ctx, COL_CHILDBG, C.card)
        r.ImGui_PushStyleColor(ctx, COL_BORDER, C.card_border)
        r.ImGui_PushStyleVar(ctx, VAR_CHILD_BORDER, STYLE.card_border_size)
        if r.ImGui_BeginChild(ctx, "##card", card_w, 0, CARD_FLAGS) then
            for i, p in ipairs(params) do draw_param(p, box_w, i == 1) end
            r.ImGui_EndChild(ctx)
        end
        r.ImGui_PopStyleVar(ctx)
        r.ImGui_PopStyleColor(ctx, 2)

        -- Échap = fermer
        if r.ImGui_IsWindowFocused(ctx, r.ImGui_FocusedFlags_RootAndChildWindows())
           and r.ImGui_IsKeyPressed(ctx, KEY_ESCAPE) then
            open = false
        end
        r.ImGui_End(ctx)
    end
    r.ImGui_PopFont(ctx)
    r.ImGui_PopStyleVar(ctx, N_VARS)
    r.ImGui_PopStyleColor(ctx, N_COLS)
    if open then r.defer(loop) end
end

load_params()
local any = false
for _, p in ipairs(params) do if p.found then any = true break end end
if not any then
    r.ShowMessageBox("None of the parameters were found in the active theme.", TITLE, 0)
    return
end
r.defer(loop)