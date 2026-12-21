-- @noindex

-- Toggle du paramètre de thème Uh43preset (1 <-> 2)

local PARAM_NAME = "Utallpreset"

-- Cherche l'index du paramètre par son nom
local function find_param(name)
  local i = 0
  while true do
    local retval, desc, value, defValue, minValue, maxValue = reaper.ThemeLayout_GetParameter(i)
    if not retval or retval == "" then break end -- fin de la liste
    if retval == name or desc == name then
      return i, value
    end
    i = i + 1
  end
  return nil
end

local idx, current = find_param(PARAM_NAME)

if not idx then
  reaper.ShowMessageBox("Paramètre '" .. PARAM_NAME .. "' introuvable dans le thème actif.", "Erreur", 0)
  return
end

local new_value = (current == 1) and 2 or 1

reaper.ThemeLayout_SetParameter(idx, new_value, true) -- true = valeur sauvegardée (persistante)
reaper.ThemeLayout_RefreshAll()
