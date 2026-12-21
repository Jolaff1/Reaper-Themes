-- @noindex

-- Toggle layout MCP par piste : "Layout A - Large - 200%" <-> "Layout A - Slim - 200%"
-- Agit uniquement sur la ou les pistes sélectionnées
-- Après le changement de layout, la piste est désélectionnée (dans les deux sens)
-- Si une piste suit le layout par défaut, on détermine le layout réellement affiché
-- (défaut MCP choisi dans Options > Layouts) pour basculer correctement dès la 1re exécution
-- Enregistrer par exemple sous : toggle_mcp_layout_selected_track.lua
-- Puis : Actions > Show action list > New action > Load ReaScript...

local LAYOUT_LARGE = "200 A : Standard Large"
local LAYOUT_SLIM  = "200 A : Standard Slim"

-- Layout considéré comme affiché quand ni la piste ni REAPER n'indiquent de layout
-- (cas où le thème utilise simplement son premier layout MCP). Ajuster au besoin.
local FALLBACK_DEFAULT_LAYOUT = LAYOUT_SLIM

-- Retourne le layout MCP réellement utilisé par la piste
local function get_effective_mcp_layout(track)
  local _, current = reaper.GetSetMediaTrackInfo_String(track, "P_MCP_LAYOUT", "", false)
  if current ~= "" then
    return current
  end

  -- La piste suit le défaut : on interroge le layout MCP par défaut actuel
  local ok, default_layout = reaper.ThemeLayout_GetLayout("mcp", -1)
  if ok and default_layout ~= "" then
    return default_layout
  end

  return FALLBACK_DEFAULT_LAYOUT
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
    local effective = get_effective_mcp_layout(track)

    -- Si la piste affiche Slim -> Large ; sinon (Large ou autre) -> Slim
    local target = (effective == LAYOUT_SLIM) and LAYOUT_LARGE or LAYOUT_SLIM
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