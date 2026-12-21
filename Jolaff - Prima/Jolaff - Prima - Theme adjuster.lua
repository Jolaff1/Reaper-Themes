-- @noindex
-- @description My Theme: settings window (top tabs)
-- Pages/cards come from the "fake" headers of rtconfig.txt; other define_parameter
-- entries become toggles, arrows or sliders. Requires ReaImGui 0.10+.
local r = reaper

if not r.ImGui_CreateContext then
    r.ShowMessageBox("This window needs ReaImGui (install it with ReaPack).", "Theme Settings", 0)
    return
end
local maj, min = tostring(select(3, r.ImGui_GetVersion())):match("^(%d+)%.(%d+)")
maj, min = tonumber(maj), tonumber(min)
if not (maj and (maj > 0 or min >= 10)) then
    r.ShowMessageBox("This window needs ReaImGui 0.10 or newer.", "Theme Settings", 0)
    return
end
if r.set_action_options then r.set_action_options(3) end

local TITLE = "Jolaff - Prima - Theme Adjuster"

-- ------------------------------------------------------------ what you can edit

-- rtconfig.txt header -> page (unlisted headers get their own page)
local PAGE_OF = {
    ["TCP & MCP appearance presets"]                       = "Colour",
    ["Manual mode to set TCP, MCP and MASTER panels, fx lists, etc."] = "Colour",
    ["TCP & MCP (others)"]                                 = "Colour",
    ["TCP"]                                                = "Colour",
    ["MCP"]                                                = "Colour",
    ["TCP Options"]                                        = "TCP",
    ["Show/hide elements"]                                 = "TCP",
    ["Fx list, send list and fx parameters"]               = "TCP",
    ["Meter"]                                              = "TCP",
    ["MCP Options"]                                        = "MCP",
    ["Hide elements"]                                      = "MCP",
    ["Mixer color stuff and appearance"]                   = "MCP",
    ["Master mixer"]                                       = "MCP",
}
-- rtconfig.txt headers to hide, with all their parameters (exact header text)
local HIDE_HEADERS = { ["Only for scripts"] = true }
local LABELS = {
    UmaxSlotW = "Slot maximum width", UminSlotW = "Slot minimum width", Ulistwid = "List width",
    UoneCol = "Stick to one column", Ugentextcol = "Text brightness", Uscalecol = "Mixer scale colour",
}
local HINTS = {

}
local HIDE = { Uindentpat = true }
local STEPPERS = { Ubgpreset = true }
-- switch -> greys out the following parameters of the same card
-- off_when: switch value that greys them out; count: how many (omit = all)
local GATES = {
    UshowList = { off_when = 0 },
    UoneCol   = { off_when = 1, count = 2 },
}
-- parameter -> greys out a whole card (key = the card's header in rtconfig.txt)
-- param: the parameter to watch (it can be in another card)
-- off_when: value that greys the card out; on_when: the only value that keeps it active
local CARD_GATES = {
    ["Manual mode to set TCP, MCP and MASTER panels, fx lists, etc."] = { param = "Ubgpreset", on_when = 0 },
}

local STYLE = {
    font = "sans-serif", font_size = 15, tab_font_size = 15, title_font_size = 16,
    search_width = 280, card_gap = 10, card_margin_x = 7, card_border_size = 1,
    window_size = { 700, 560 },
    window_rounding = 5, child_rounding = 5, frame_rounding = 3, grab_rounding = 2,
    grab_min_size = 11, scrollbar_size = 9, tab_rounding = 3,
    window_border_size = 1, child_border_size = 1, frame_border_size = 0,
    item_spacing = { 7, 5 }, frame_padding = { 6, 3 },
    colours = {                 -- 0xRRGGBB  <-- ALL THE COLOURS ARE HERE
        title_text = 0xFF7C00,  -- window title ("My Theme Settings")
        panel = 0x1B1B1B,       -- window frame / title bar
        base = 0x4A4A4A,        -- content area (window background)
        card = 0x5C5C5C,        -- section background
        card_border = 0x1B1B1B, -- section outline
        raised = 0x1E1E1E,      -- buttons
        button_text = 0x848484, -- text and arrows on the buttons
        glass = 0x1E1E1E,       -- text fields, sliders
        search = 0x3C3C3C,      -- search field background
        search_text = 0xDADADA, -- search field text
        text = 0x000000,        -- normal text
        value = 0xFF7C00,       -- slider / stepper numbers
        label = 0x0F0F0F,       -- setting names
        tab_bg = 0x333333,      -- unselected tab background
        tab = 0x969696,         -- unselected tab text
        tab_hover = 0xFFFFFF,   -- tab text under the mouse
        tab_hover_bg = 0x454545,-- tab background under the mouse
        tab_selected = 0xFF7C00,-- selected tab text
        ink = 0x575757,         -- slider grab, highlights
        grab_active = 0x8A8A8A, -- slider grab while dragging
        dim = 0x0F0F0F,         -- quiet text (hints, disabled text)
        accent = 0xFF7C00,      -- checkmarks, active things
        border = 0x2F343C,
    },
}

-- ------------------------------------------------------------ cached ImGui constants
-- (these are functions in ReaImGui: call them once, not every frame)

local COL_TEXT     = r.ImGui_Col_Text()
local COL_CHILDBG  = r.ImGui_Col_ChildBg()
local COL_BORDER   = r.ImGui_Col_Border()
local COL_FRAMEBG  = r.ImGui_Col_FrameBg()
local COL_FRAMEBG_HOVERED = r.ImGui_Col_FrameBgHovered()
local COL_FRAMEBG_ACTIVE  = r.ImGui_Col_FrameBgActive()
local VAR_CHILD_BORDER = r.ImGui_StyleVar_ChildBorderSize()
local DIR_LEFT, DIR_RIGHT = r.ImGui_Dir_Left(), r.ImGui_Dir_Right()
local COND_FIRST   = r.ImGui_Cond_FirstUseEver()
local WIN_FLAGS    = r.ImGui_WindowFlags_NoCollapse() | r.ImGui_WindowFlags_NoDocking()
local TAB_BAR_FLAGS = r.ImGui_TabBarFlags_FittingPolicyScroll()

local CARD_FLAGS = r.ImGui_ChildFlags_AutoResizeY and r.ImGui_ChildFlags_AutoResizeY() or 0
do
    local border = r.ImGui_ChildFlags_Borders or r.ImGui_ChildFlags_Border
    if border then CARD_FLAGS = CARD_FLAGS | border() end
end

-- ------------------------------------------------------------ parameters

local function trim(s) return (s or ""):match("^%s*(.-)%s*$") end
local pages, params = {}, {}
local state = {
    page = 1, filter = "", filter_l = "", msg = nil,
    titles = {}, found = nil, theme = nil,
}

local function rebuild_titles()
    local titles = {}
    for _, pg in ipairs(pages) do titles[#titles + 1] = pg.title end
    titles[#titles + 1] = "Reset"
    state.titles = titles
    state.page = math.max(1, math.min(state.page, #titles))
    state.found = nil
end

-- full rebuild of the structure (first load, or when the theme changes)
local function load_params()
    pages, params = {}, {}
    state.theme = r.GetLastColorThemeFile()
    local pindex, seen, page, card, active = {}, {}, nil, nil, {}
    local function page_named(title)
        if not pindex[title] then
            pindex[title] = { title = title, cards = {}, cindex = {} }
            pages[#pages + 1] = pindex[title]
        end
        return pindex[title]
    end
    local function card_named(pg, title)
        if not pg.cindex[title] then
            pg.cindex[title] = { title = title, items = {} }
            pg.cards[#pg.cards + 1] = pg.cindex[title]
        end
        return pg.cindex[title]
    end
    page = page_named("Other")

    local skipping = false -- true while inside a header listed in HIDE_HEADERS
    local i = 0
    while true do
        local name, desc, value, def, mn, mx = r.ThemeLayout_GetParameter(i)
        if not name then break end
        if name:match("^fa") then
            local title = trim(desc)
            if not title:match("^%-%-%-") then
                skipping = HIDE_HEADERS[title] == true
                page = page_named(PAGE_OF[title] or title)
                card, active = card_named(page, title), {}
            end
        elseif not skipping and not seen[name] and not HIDE[name] and mn ~= mx then
            seen[name] = true
            card = card or card_named(page, "Settings")
            local label = LABELS[name] or trim(desc)
            local p = {
                idx = i, name = name, label = label,
                value = math.floor(value or 0), def = math.floor(def or 0),
                min = math.floor(mn or 0), max = math.floor(mx or 1), gates = {},
                hay = (label .. " " .. name):lower(),   -- pre-lowered text for the search
            }
            local still = {}
            for _, g in ipairs(active) do
                p.gates[#p.gates + 1] = g
                g.remaining = g.remaining - 1
                if g.remaining > 0 then still[#still + 1] = g end
            end
            active = still
            local rule = GATES[name]
            if rule then
                active[#active + 1] = { param = p, off_when = rule.off_when, remaining = rule.count or math.huge }
            end
            params[#params + 1] = p
            card.items[#card.items + 1] = p
        end
        i = i + 1
    end

    -- whole-card gates: resolved once everything is read, because the
    -- switch can be declared before or after the card it controls
    local by_name = {}
    for _, p in ipairs(params) do by_name[p.name] = p end
    for _, pg in ipairs(pages) do
        for _, c in ipairs(pg.cards) do
            local rule = CARD_GATES[c.title]
            local switch = rule and by_name[rule.param]
            if switch then
                c.gate = { param = switch, off_when = rule.off_when, on_when = rule.on_when }
                for _, p in ipairs(c.items) do
                    -- also greys the items in the search results
                    if p ~= switch then p.gates[#p.gates + 1] = c.gate end
                end
            end
        end
    end

    -- empty pages (e.g. hidden headers) get no tab
    local kept = {}
    for _, pg in ipairs(pages) do
        for _, c in ipairs(pg.cards) do
            if #c.items > 0 then kept[#kept + 1] = pg break end
        end
    end
    pages = kept
    rebuild_titles()
end

-- cheap update: only re-read the values (the theme's own buttons can change them)
local function refresh_values()
    for _, p in ipairs(params) do
        local _, _, v = r.ThemeLayout_GetParameter(p.idx)
        if v then p.value = math.floor(v) end
    end
end

-- defer_refresh: skip RefreshAll so callers can batch many changes into one refresh
local function set(p, v, persist, defer_refresh)
    local changed = v ~= p.value
    if not changed and not persist then return end
    p.value = v
    r.ThemeLayout_SetParameter(p.idx, v, persist)
    if changed and not defer_refresh then r.ThemeLayout_RefreshAll() end
end

local function reset_params(list)
    for _, p in ipairs(list) do set(p, p.def, true, true) end
end

-- ------------------------------------------------------------ colours and style

local ctx = r.ImGui_CreateContext(TITLE)
local font = r.ImGui_CreateFont(STYLE.font, r.ImGui_FontFlags_Bold and r.ImGui_FontFlags_Bold() or 0)
local font_bold = r.ImGui_CreateFont(STYLE.font, r.ImGui_FontFlags_Bold and r.ImGui_FontFlags_Bold() or 0)
r.ImGui_Attach(ctx, font)
r.ImGui_Attach(ctx, font_bold)
local LABEL_W, CONTROL_W = 255, 205

local function blend(a, b, t)
    local function mix(sh)
        local x, y = (a >> sh) & 255, (b >> sh) & 255
        return math.floor(x + (y - x) * t + 0.5) << sh
    end
    return mix(16) | mix(8) | mix(0)
end
local function col(rgb) return (rgb << 8) | 0xFF end

local UI = {}
for k, v in pairs(STYLE.colours) do UI[k] = v end
UI.soft = UI.dim   -- hints / disabled text use the "dim" colour as is

-- ready-to-use 0xRRGGBBAA colours
local C = {}
for k, v in pairs(UI) do C[k] = col(v) end
C.search_hovered = col(blend(UI.search, 0xFFFFFF, 0.06))
C.search_active  = col(blend(UI.search, 0xFFFFFF, 0.10))

-- ImGui colour, palette slot, optional blend slot + amount
local COLOUR_MAP = {
    { "WindowBg", "panel" }, { "ChildBg", "base" }, { "PopupBg", "base" }, { "Border", "border" },
    { "FrameBg", "glass" }, { "FrameBgHovered", "glass", "ink", 0.08 }, { "FrameBgActive", "glass", "ink", 0.14 },
    { "TitleBg", "panel" }, { "TitleBgActive", "panel" }, { "TitleBgCollapsed", "panel" },
    { "Text", "text" }, { "TextDisabled", "soft" },
    { "Button", "raised" }, { "ButtonHovered", "raised", "ink", 0.15 }, { "ButtonActive", "raised", "accent", 0.4 },
    { "SliderGrab", "ink" }, { "SliderGrabActive", "grab_active" }, { "CheckMark", "accent" },
    { "Header", "raised" }, { "HeaderHovered", "raised", "ink", 0.1 }, { "HeaderActive", "raised", "accent", 0.3 },
    { "ScrollbarBg", "base" }, { "ScrollbarGrab", "raised" }, { "ScrollbarGrabHovered", "raised", "ink", 0.15 },
    { "ScrollbarGrabActive", "accent" }, { "Separator", "border" },
    { "Tab", "tab_bg" }, { "TabHovered", "tab_hover_bg" },
    { "TabSelected", "base" }, { "TabActive", "base" },
}
local VAR_MAP = {
    { "WindowRounding", "window_rounding" }, { "ChildRounding", "child_rounding" },
    { "FrameRounding", "frame_rounding" }, { "GrabRounding", "grab_rounding" },
    { "TabRounding", "tab_rounding" }, { "GrabMinSize", "grab_min_size" },
    { "ScrollbarSize", "scrollbar_size" }, { "WindowBorderSize", "window_border_size" },
    { "ChildBorderSize", "child_border_size" }, { "FrameBorderSize", "frame_border_size" },
    { "ItemSpacing", "item_spacing" }, { "FramePadding", "frame_padding" },
}

-- resolve everything once: the per-frame push is then just a loop over numbers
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

local function coloured_text(colour, fn, text)
    r.ImGui_PushStyleColor(ctx, COL_TEXT, colour)
    fn(ctx, text)
    r.ImGui_PopStyleColor(ctx)
end
local function hint(text) coloured_text(C.soft, r.ImGui_TextWrapped, text) end

-- dark button with light text, so it stays readable
local function button(label)
    r.ImGui_PushStyleColor(ctx, COL_TEXT, C.button_text)
    local pressed = r.ImGui_Button(ctx, label)
    r.ImGui_PopStyleColor(ctx)
    return pressed
end

local function arrow_button(id, dir)
    r.ImGui_PushStyleColor(ctx, COL_TEXT, C.button_text)
    local pressed = r.ImGui_ArrowButton(ctx, id, dir)
    r.ImGui_PopStyleColor(ctx)
    return pressed
end

-- button that asks before acting; true on the frame "Yes" is clicked
local function ask_first(id, label, question, yes)
    local fired = false
    r.ImGui_PushID(ctx, id) -- scopes the ids: no string concatenation every frame
    if button(label) then r.ImGui_OpenPopup(ctx, "ask") end
    if r.ImGui_BeginPopup(ctx, "ask") then
        r.ImGui_Text(ctx, question)
        if button(yes or "Yes") then fired = true r.ImGui_CloseCurrentPopup(ctx) end
        r.ImGui_SameLine(ctx)
        if button("Cancel") then r.ImGui_CloseCurrentPopup(ctx) end
        r.ImGui_EndPopup(ctx)
    end
    r.ImGui_PopID(ctx)
    return fired
end

local function draw_stepper(p)
    local v = p.value
    if arrow_button("##l", DIR_LEFT) and v > p.min then set(p, v - 1, true) end
    r.ImGui_SameLine(ctx, 0, 5)
    local w, h = 45, r.ImGui_GetFrameHeight(ctx)
    local x, y = r.ImGui_GetCursorScreenPos(ctx)
    local s = tostring(v)
    local tw, th = r.ImGui_CalcTextSize(ctx, s)
    local dl = r.ImGui_GetWindowDrawList(ctx)
    r.ImGui_DrawList_AddRectFilled(dl, x, y, x + w, y + h, C.glass, STYLE.frame_rounding)
    r.ImGui_DrawList_AddText(dl, x + (w - tw) / 2, y + (h - th) / 2, C.value, s)
    r.ImGui_Dummy(ctx, w, h)
    r.ImGui_SameLine(ctx, 0, 5)
    if arrow_button("##r", DIR_RIGHT) and v < p.max then set(p, v + 1, true) end
end

local function draw_slider(p)
    r.ImGui_SetNextItemWidth(ctx, CONTROL_W)
    r.ImGui_PushStyleColor(ctx, COL_TEXT, C.value)
    local changed, v = r.ImGui_SliderInt(ctx, "##v", p.value, p.min, p.max)
    r.ImGui_PopStyleColor(ctx)
    local released = r.ImGui_IsItemDeactivatedAfterEdit(ctx)
    if r.ImGui_IsItemClicked(ctx, 1) then changed, released, v = true, true, p.def end -- right-click = default
    if changed or released then set(p, v, released) end
end

-- off_when: greyed when the switch equals it; on_when: greyed when the switch differs from it
local function gate_off(g)
    local v = g.param.value
    if g.on_when ~= nil then return v ~= g.on_when end
    return v == g.off_when
end

local function is_disabled(p)
    local gates = p.gates
    for i = 1, #gates do
        if gate_off(gates[i]) then return true end
    end
    return false
end

local function draw_param(p)
    local off = #p.gates > 0 and is_disabled(p)
    if off then r.ImGui_BeginDisabled(ctx) end
    r.ImGui_PushID(ctx, p.idx)
    r.ImGui_AlignTextToFramePadding(ctx)
    -- controls are anchored to the right edge of the card;
    -- checkboxes / steppers start at the same x as the sliders
    local line_x = r.ImGui_GetCursorPosX(ctx)
    local avail = r.ImGui_GetContentRegionAvail(ctx)
    local ctrl_x = math.max(LABEL_W, line_x + avail - CONTROL_W)
    coloured_text(C.label, r.ImGui_Text, p.label)
    r.ImGui_SameLine(ctx, ctrl_x)
    if p.min == 0 and p.max == 1 then
        local changed, on = r.ImGui_Checkbox(ctx, "##on", p.value ~= 0)
        if changed then set(p, on and 1 or 0, true) end
    elseif STEPPERS[p.name] then draw_stepper(p)
    else draw_slider(p) end
    r.ImGui_PopID(ctx)
    local h = HINTS[p.name]
    if h then
        r.ImGui_SetCursorPosX(ctx, ctrl_x)
        hint(h)
    end
    if off then r.ImGui_EndDisabled(ctx) end
end

local function matches(p)
    local f = state.filter_l
    return f == "" or p.hay:find(f, 1, true) ~= nil
end

-- gate (optional): the card's gate, greys out the card's title too
local function draw_card(title, items, id, gate)
    local any = false
    for _, p in ipairs(items) do if matches(p) then any = true break end end
    if not any then return end

    local m = STYLE.card_margin_x
    r.ImGui_PushID(ctx, id)
    r.ImGui_Indent(ctx, m)
    local w = math.max(50, r.ImGui_GetContentRegionAvail(ctx) - m)
    r.ImGui_PushStyleColor(ctx, COL_CHILDBG, C.card)
    r.ImGui_PushStyleColor(ctx, COL_BORDER, C.card_border)
    r.ImGui_PushStyleVar(ctx, VAR_CHILD_BORDER, STYLE.card_border_size)
    if r.ImGui_BeginChild(ctx, "##card", w, 0, CARD_FLAGS) then
        local card_off = gate ~= nil and gate_off(gate)
        if card_off then r.ImGui_BeginDisabled(ctx) end
        r.ImGui_PushFont(ctx, font_bold, STYLE.title_font_size)
        r.ImGui_Text(ctx, title)
        r.ImGui_PopFont(ctx)
        r.ImGui_Separator(ctx)
        if card_off then r.ImGui_EndDisabled(ctx) end
        -- the items grey themselves out (their gates include the card's gate)
        for _, p in ipairs(items) do if matches(p) then draw_param(p) end end
        r.ImGui_EndChild(ctx)
    end
    r.ImGui_PopStyleVar(ctx)
    r.ImGui_PopStyleColor(ctx, 2)
    r.ImGui_Unindent(ctx, m)
    r.ImGui_Dummy(ctx, 0, STYLE.card_gap)
    r.ImGui_PopID(ctx)
end

-- ------------------------------------------------------------ tab contents

local function draw_page(page)
    for ci, c in ipairs(page.cards) do draw_card(c.title, c.items, ci, c.gate) end
    r.ImGui_Indent(ctx, STYLE.card_margin_x)
    if ask_first("rp", "Reset this page", "Reset every setting on this page?", "Reset") then
        for _, c in ipairs(page.cards) do reset_params(c.items) end
        r.ThemeLayout_RefreshAll()
    end
    r.ImGui_SameLine(ctx)
    hint("Right-click a slider for its default.")
    r.ImGui_Unindent(ctx, STYLE.card_margin_x)
end

local function draw_search()
    if not state.found then -- rebuilt only when the filter or the structure changes
        local found = {}
        for _, p in ipairs(params) do if matches(p) then found[#found + 1] = p end end
        state.found = found
    end
    if #state.found == 0 then hint("Nothing matches.") else draw_card("Search results", state.found, "s") end
end

local function draw_reset()
    hint("Puts every parameter back to the default declared in rtconfig.txt.")
    if ask_first("ra", "Reset everything", "Reset every setting of the theme?", "Reset everything") then
        reset_params(params)
        r.ThemeLayout_RefreshAll()
        state.msg = "Everything is back to its default."
    end
end

-- ------------------------------------------------------------ window

local function draw_tabs()
    local titles = state.titles
    local n_pages = #pages

    r.ImGui_PushFont(ctx, font_bold, STYLE.tab_font_size)
    local open_bar = r.ImGui_BeginTabBar(ctx, "##tabs", TAB_BAR_FLAGS)
    r.ImGui_PopFont(ctx)
    if not open_bar then return end

    for i = 1, #titles do
        local is_sel = state.page == i
        r.ImGui_PushFont(ctx, font_bold, STYLE.tab_font_size)
        r.ImGui_PushStyleColor(ctx, COL_TEXT, is_sel and C.tab_selected or C.tab)
        local visible = r.ImGui_BeginTabItem(ctx, titles[i])
        r.ImGui_PopStyleColor(ctx)
        r.ImGui_PopFont(ctx)
        if visible then
            if state.page ~= i then state.page, state.msg = i, nil end
            if r.ImGui_BeginChild(ctx, "##content" .. i, 0, 0) then
                r.ImGui_Dummy(ctx, 0, 3)
                if state.msg then r.ImGui_Text(ctx, state.msg) end
                if i <= n_pages then
                    if state.filter ~= "" then draw_search() else draw_page(pages[i]) end
                else draw_reset() end
                r.ImGui_EndChild(ctx)
            end
            r.ImGui_EndTabItem(ctx)
        end
    end
    r.ImGui_EndTabBar(ctx)
end

local next_poll = 0
local function loop()
    -- once a second: the theme's own buttons can change parameters.
    -- Only the values are re-read; the structure is rebuilt only if the theme changed.
    local now = r.time_precise()
    if now >= next_poll and not r.ImGui_IsAnyItemActive(ctx) then
        next_poll = now + 1
        if r.GetLastColorThemeFile() ~= state.theme then load_params() else refresh_values() end
    end

    push_style()
    r.ImGui_PushFont(ctx, font, STYLE.font_size)
    r.ImGui_SetNextWindowSize(ctx, STYLE.window_size[1], STYLE.window_size[2], COND_FIRST)
    r.ImGui_PushStyleColor(ctx, COL_TEXT, C.title_text)
    local visible, open = r.ImGui_Begin(ctx, TITLE, true, WIN_FLAGS)
    r.ImGui_PopStyleColor(ctx)
    if visible then
        -- search field, centred above the tabs (lighter than the other fields)
        local avail = r.ImGui_GetContentRegionAvail(ctx)
        local sw = math.min(STYLE.search_width, avail)
        r.ImGui_SetCursorPosX(ctx, r.ImGui_GetCursorPosX(ctx) + (avail - sw) / 2)
        r.ImGui_SetNextItemWidth(ctx, sw)
        r.ImGui_PushStyleColor(ctx, COL_FRAMEBG, C.search)
        r.ImGui_PushStyleColor(ctx, COL_FRAMEBG_HOVERED, C.search_hovered)
        r.ImGui_PushStyleColor(ctx, COL_FRAMEBG_ACTIVE, C.search_active)
        r.ImGui_PushStyleColor(ctx, COL_TEXT, C.search_text)
        local typed, text = r.ImGui_InputTextWithHint(ctx, "##filter", "Search all settings...", state.filter)
        r.ImGui_PopStyleColor(ctx, 4)
        if typed then
            state.filter, state.filter_l, state.found = text, text:lower(), nil
        end
        draw_tabs()
        r.ImGui_End(ctx)
    end
    r.ImGui_PopFont(ctx)
    r.ImGui_PopStyleVar(ctx, N_VARS)
    r.ImGui_PopStyleColor(ctx, N_COLS)
    if open then r.defer(loop) end
end

load_params()
if #params == 0 then
    r.ShowMessageBox("The loaded theme declares no parameters (define_parameter in rtconfig.txt).", TITLE, 0)
    return
end
r.defer(loop)