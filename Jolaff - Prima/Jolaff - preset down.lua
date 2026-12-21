-- @noindex

-- Diminue le paramètre de thème "Ubgpreset" (0 à 25)

local PARAM_NAME = "Ubgpreset"
local STEP = 1
local WRAP = false -- true : en dessous de 0 on passe à 25

local function find_param(name)
  local i = 0
  while true do
    local cfg_name, desc, value, def, min, max = reaper.ThemeLayout_GetParameter(i)
    if not cfg_name or cfg_name == "" then
      return nil
    end
    if cfg_name == name then
      return i, value, min, max
    end
    i = i + 1
  end
end

local idx, value, min, max = find_param(PARAM_NAME)

if not idx then
  reaper.ShowMessageBox("Paramètre '" .. PARAM_NAME .. "' introuvable dans le thème actuel.", "Erreur", 0)
  return
end

local new_value = value - STEP
if new_value < min then
  new_value = WRAP and max or min
end

if new_value ~= value then
  reaper.ThemeLayout_SetParameter(idx, new_value, true)
  reaper.ThemeLayout_RefreshAll()
end
