-- @noindex

-- Toggle layout MCP par piste : 200x_thin_fix <-> 200x_thin
-- Agit uniquement sur la ou les pistes sélectionnées
-- Après le changement de layout, la piste est désélectionnée (dans les deux sens)
-- Enregistrer par exemple sous : toggle_mcp_layout_selected_track.lua
-- Puis : Actions > Show action list > New action > Load ReaScript...

local LAYOUT_A = "200 B : Sidebar Large"
local LAYOUT_B = "200 B : Sidebar Slim"

-- Retourne le layout MCP réellement affiché pour la piste
-- (une chaîne vide signifie "layout par défaut du thème")
local function get_effective_mcp_layout(track)
  local _, current = reaper.GetSetMediaTrackInfo_String(track, "P_MCP_LAYOUT", "", false)
  if current == "" then
    local _, default = reaper.ThemeLayout_GetLayout("mcp", -1)
    current = default or ""
  end
  return current
end

local function main()
  local count = reaper.CountSelectedTracks(0)
  if count == 0 then return end

  -- Collecter d'abord les pistes sélectionnées (la sélection va changer en cours de route)
  local tracks = {}
  for i = 0, count - 1 do
    tracks[#tracks + 1] = reaper.GetSelectedTrack(0, i)
  end

  reaper.Undo_BeginBlock()
  reaper.PreventUIRefresh(1)

  for _, track in ipairs(tracks) do
    local current = get_effective_mcp_layout(track)
    local target = (current == LAYOUT_A) and LAYOUT_B or LAYOUT_A
    reaper.GetSetMediaTrackInfo_String(track, "P_MCP_LAYOUT", target, true)

    -- On désélectionne la piste après le changement, quel que soit le layout
    reaper.SetTrackSelected(track, false)
  end

  reaper.PreventUIRefresh(-1)
  reaper.TrackList_AdjustWindows(false)
  reaper.UpdateArrange()
  reaper.Undo_EndBlock("Toggle MCP layout (piste sélectionnée)", -1)
end

main()