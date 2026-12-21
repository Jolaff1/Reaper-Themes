-- @noindex
-- Umcpthinpreset : 2 -> 3, 3 -> 1, 1 -> 3
local VAR_NAME = "Umcpthinpreset"

local TRANSITIONS = {
  [2] = 3,
  [3] = 1,
  [1] = 3,
}

local function find_param_index(name)
  local i = 0
  while true do
    local cfg_name, desc, value, def, min, max = reaper.ThemeLayout_GetParameter(i)
    if not cfg_name or cfg_name == "" then return nil end
    if cfg_name == name then
      return i, value
    end
    i = i + 1
  end
end

local function main()
  local idx, value = find_param_index(VAR_NAME)
  if not idx then
    reaper.ShowMessageBox(
      "Paramètre " .. VAR_NAME .. " introuvable.\n" ..
      "Vérifie qu'il est déclaré avec define_parameter dans le rtconfig.txt du thème actif.",
      "Erreur", 0)
    return
  end

  local current = math.floor(value + 0.5)
  local new_value = TRANSITIONS[current]

  if not new_value then
    reaper.ShowMessageBox(
      "Valeur inattendue pour " .. VAR_NAME .. " : " .. tostring(value) ..
      "\n(attendu : 1, 2 ou 3)",
      "Erreur", 0)
    return
  end

  reaper.ThemeLayout_SetParameter(idx, new_value, true)  -- true = sauvegarde dans reaper.ini
  reaper.ThemeLayout_RefreshAll()
end

main()